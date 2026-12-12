class_name CannonVisualRig
extends RefCounted
## Rebuilds the imported 12-pdr GLB into carriage / wheels / barrel pivots.
## Wheel meshes in the source contain both left and right rims; they are split by X.

var carriage: Node3D
var barrel_pivot: Node3D
var wheel_left: Node3D
var wheel_right: Node3D
var wheel_radius: float = 0.4
var track_half_width: float = 0.7
var built: bool = false

var _wheel_roll_left: float = 0.0
var _wheel_roll_right: float = 0.0
var _last_yaw_rad: float = 0.0
var _recoil_z: float = 0.0
var _carriage_base_z: float = 0.0


func try_build(station: Node3D, model: Node3D) -> bool:
	if built or model == null:
		return built

	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return false

	var barrel_mis: Array[MeshInstance3D] = []
	var wheel_mis: Array[MeshInstance3D] = []
	var chassis_mis: Array[MeshInstance3D] = []

	for node in meshes:
		var mi := node as MeshInstance3D
		var kind := _classify_mesh(mi)
		match kind:
			"barrel":
				barrel_mis.append(mi)
			"wheel":
				wheel_mis.append(mi)
			_:
				chassis_mis.append(mi)

	if barrel_mis.is_empty() or wheel_mis.is_empty():
		return false

	carriage = Node3D.new()
	carriage.name = "Carriage"
	model.add_child(carriage)

	var chassis := Node3D.new()
	chassis.name = "Chassis"
	carriage.add_child(chassis)
	for mi in chassis_mis:
		_reparent_keep_global(mi, chassis)

	wheel_left = Node3D.new()
	wheel_left.name = "WheelLeft"
	wheel_right = Node3D.new()
	wheel_right.name = "WheelRight"
	carriage.add_child(wheel_left)
	carriage.add_child(wheel_right)

	var left_pieces: Array[MeshInstance3D] = []
	var right_pieces: Array[MeshInstance3D] = []

	for mi in wheel_mis:
		var src_xf := mi.global_transform
		var split := _split_mesh_instance_by_x(mi)
		if split["left"] != null:
			var left_mi := split["left"] as MeshInstance3D
			wheel_left.add_child(left_mi)
			left_mi.global_transform = src_xf
			left_pieces.append(left_mi)
		if split["right"] != null:
			var right_mi := split["right"] as MeshInstance3D
			wheel_right.add_child(right_mi)
			right_mi.global_transform = src_xf
			right_pieces.append(right_mi)
		mi.visible = false
		mi.queue_free()

	var left_center := _average_mesh_centers(left_pieces)
	var right_center := _average_mesh_centers(right_pieces)
	_set_pivot_preserving_children(wheel_left, left_center)
	_set_pivot_preserving_children(wheel_right, right_center)

	var radius_accum := 0.0
	var radius_samples := 0
	for mi in left_pieces:
		radius_accum += _wheel_radius_from_mi(mi)
		radius_samples += 1
	for mi in right_pieces:
		radius_accum += _wheel_radius_from_mi(mi)
		radius_samples += 1
	if radius_samples > 0:
		wheel_radius = maxf(radius_accum / float(radius_samples), 0.15)

	if left_pieces.size() > 0 and right_pieces.size() > 0:
		track_half_width = absf(right_center.x - left_center.x) * 0.5
		if track_half_width < 0.2:
			track_half_width = 0.7

	barrel_pivot = Node3D.new()
	barrel_pivot.name = "BarrelPivot"
	carriage.add_child(barrel_pivot)

	var barrel_center := _average_mesh_centers(barrel_mis)
	# Trunnion sits near the barrel's vertical center, slightly aft of geometric center.
	var trunnion := barrel_center
	trunnion.z -= 0.12
	for mi in barrel_mis:
		_reparent_keep_global(mi, barrel_pivot)
	_set_pivot_preserving_children(barrel_pivot, trunnion)

	var muzzle := station.get_node_or_null("Muzzle") as Marker3D
	if muzzle:
		_reparent_keep_global(muzzle, barrel_pivot)

	var seat := station.get_node_or_null("Seat") as Marker3D
	if seat:
		_reparent_keep_global(seat, carriage)

	_carriage_base_z = carriage.position.z
	_last_yaw_rad = 0.0
	built = true
	return true


func apply_aim(yaw_deg: float, pitch_deg: float) -> void:
	if not built:
		return

	carriage.rotation_degrees.y = yaw_deg
	barrel_pivot.rotation_degrees.x = -pitch_deg

	var yaw_rad := deg_to_rad(yaw_deg)
	var yaw_delta := yaw_rad - _last_yaw_rad
	_last_yaw_rad = yaw_rad

	# In-place traverse: outside wheel rolls forward, inside rolls back.
	if absf(yaw_delta) > 0.00001 and wheel_radius > 0.001:
		var arc := track_half_width * yaw_delta
		var roll := arc / wheel_radius
		_wheel_roll_left -= roll
		_wheel_roll_right += roll

	_apply_wheel_rolls()
	carriage.position.z = _carriage_base_z + _recoil_z


func play_recoil(station: Node, distance: float = 0.45, duration: float = 0.55) -> void:
	if not built or station == null:
		return

	var tree := station.get_tree()
	if tree == null:
		return

	var tw := tree.create_tween()
	tw.set_parallel(false)
	tw.tween_method(_set_recoil_z, 0.0, -absf(distance), duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_recoil_z, -absf(distance), 0.0, duration * 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _set_recoil_z(z: float) -> void:
	var prev := _recoil_z
	_recoil_z = z
	var dz := z - prev
	if wheel_radius > 0.001:
		var roll := dz / wheel_radius
		# Recoil slides the piece inland (-Z); both wheels roll the same way.
		_wheel_roll_left += roll
		_wheel_roll_right += roll
	_apply_wheel_rolls()
	if carriage:
		carriage.position.z = _carriage_base_z + _recoil_z


func _apply_wheel_rolls() -> void:
	if wheel_left:
		wheel_left.rotation.x = _wheel_roll_left
	if wheel_right:
		wheel_right.rotation.x = _wheel_roll_right


func _classify_mesh(mi: MeshInstance3D) -> String:
	var mat_name := _material_name(mi).to_lower()
	if "cannon" in mat_name and "wheel" not in mat_name:
		return "barrel"
	if "wheel" in mat_name:
		return "wheel"

	if mi.mesh == null:
		return "chassis"
	var aabb := mi.mesh.get_aabb()
	# Barrel: narrow tube along Z, sits above the axle line.
	if aabb.size.x < 0.55 and aabb.size.z > 1.0 and aabb.size.y < 0.55 and aabb.position.y >= -0.05:
		return "barrel"
	# Dual-wheel slabs in the GLB: round in YZ and span both rims in X.
	if aabb.size.x > 1.2 and absf(aabb.size.y - aabb.size.z) < 0.12:
		return "wheel"
	return "chassis"


func _material_name(mi: MeshInstance3D) -> String:
	var mat := mi.get_active_material(0)
	if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mat = mi.mesh.surface_get_material(0)
	if mat == null:
		return ""
	if mat.resource_name != "":
		return mat.resource_name
	return mat.get_class()


func _split_mesh_instance_by_x(src: MeshInstance3D) -> Dictionary:
	var result := {"left": null, "right": null}
	if src.mesh == null:
		return result

	var left_mesh := _extract_half_mesh(src.mesh, true)
	var right_mesh := _extract_half_mesh(src.mesh, false)
	if left_mesh != null:
		var left_mi := MeshInstance3D.new()
		left_mi.name = src.name + "_L"
		left_mi.mesh = left_mesh
		left_mi.material_override = src.material_override
		_copy_surface_overrides(src, left_mi)
		result["left"] = left_mi
	if right_mesh != null:
		var right_mi := MeshInstance3D.new()
		right_mi.name = src.name + "_R"
		right_mi.mesh = right_mesh
		right_mi.material_override = src.material_override
		_copy_surface_overrides(src, right_mi)
		result["right"] = right_mi
	return result


func _copy_surface_overrides(src: MeshInstance3D, dst: MeshInstance3D) -> void:
	if src.mesh == null:
		return
	for s in range(src.mesh.get_surface_count()):
		var ov := src.get_surface_override_material(s)
		if ov:
			dst.set_surface_override_material(s, ov)


func _extract_half_mesh(mesh: Mesh, keep_negative_x: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	var made := false
	for s in range(mesh.get_surface_count()):
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue

		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var has_indices := indices.size() >= 3
		var new_verts := PackedVector3Array()
		var new_normals := PackedVector3Array()
		var new_uvs := PackedVector2Array()
		var new_indices := PackedInt32Array()

		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var has_n := normals.size() == verts.size()
		var has_uv := uvs.size() == verts.size()

		var remap := {}
		var tri_count := indices.size() / 3 if has_indices else verts.size() / 3

		for t in range(tri_count):
			var i0: int
			var i1: int
			var i2: int
			if has_indices:
				i0 = indices[t * 3]
				i1 = indices[t * 3 + 1]
				i2 = indices[t * 3 + 2]
			else:
				i0 = t * 3
				i1 = t * 3 + 1
				i2 = t * 3 + 2

			var c := (verts[i0] + verts[i1] + verts[i2]) / 3.0
			var keep := c.x < 0.0 if keep_negative_x else c.x >= 0.0
			if not keep:
				continue

			for idx in [i0, i1, i2]:
				if not remap.has(idx):
					remap[idx] = new_verts.size()
					new_verts.append(verts[idx])
					if has_n:
						new_normals.append(normals[idx])
					if has_uv:
						new_uvs.append(uvs[idx])
				new_indices.append(remap[idx])

		if new_verts.is_empty() or new_indices.is_empty():
			continue

		var new_arrays: Array = []
		new_arrays.resize(Mesh.ARRAY_MAX)
		new_arrays[Mesh.ARRAY_VERTEX] = new_verts
		if has_n and new_normals.size() == new_verts.size():
			new_arrays[Mesh.ARRAY_NORMAL] = new_normals
		if has_uv and new_uvs.size() == new_verts.size():
			new_arrays[Mesh.ARRAY_TEX_UV] = new_uvs
		new_arrays[Mesh.ARRAY_INDEX] = new_indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays)
		var mat := mesh.surface_get_material(s)
		if mat:
			out.surface_set_material(out.get_surface_count() - 1, mat)
		made = true

	return out if made else null


func _mesh_aabb_center_global(mi: MeshInstance3D) -> Vector3:
	if mi.mesh == null:
		return mi.global_position
	var aabb := mi.mesh.get_aabb()
	return mi.global_transform * aabb.get_center()


func _wheel_radius_from_mi(mi: MeshInstance3D) -> float:
	if mi.mesh == null:
		return 0.4
	var aabb := mi.mesh.get_aabb()
	return maxf(aabb.size.y, aabb.size.z) * 0.5


func _average_mesh_centers(pieces: Array) -> Vector3:
	var center := Vector3.ZERO
	var count := 0
	for piece in pieces:
		var mi := piece as MeshInstance3D
		if mi == null:
			continue
		center += _mesh_aabb_center_global(mi)
		count += 1
	if count == 0:
		return Vector3.ZERO
	return center / float(count)


func _set_pivot_preserving_children(pivot: Node3D, global_origin: Vector3) -> void:
	if pivot == null:
		return
	var child_xforms: Array[Transform3D] = []
	var children: Array[Node3D] = []
	for child in pivot.get_children():
		if child is Node3D:
			children.append(child as Node3D)
			child_xforms.append((child as Node3D).global_transform)
	pivot.global_position = global_origin
	for i in range(children.size()):
		children[i].global_transform = child_xforms[i]


func _reparent_keep_global(node: Node3D, new_parent: Node3D) -> void:
	if node == null or new_parent == null or node.get_parent() == new_parent:
		return
	var xf := node.global_transform
	node.get_parent().remove_child(node)
	new_parent.add_child(node)
	node.global_transform = xf
