class_name ShoreDecor
extends Node3D
## Scatter Tidewater trees, rocks, short grass, and marsh on the DEM heightfield.
## Heavy work is spread across frames so the Godot splash can dismiss.


const TRUNK_MAT := preload("res://theaters/cricket_hill_1776/trees/trunk_mat.tres")
const TWIG_MAT := preload("res://theaters/cricket_hill_1776/trees/twig_mat.tres")

enum Species {
	LOBLOLLY_PINE,
	EASTERN_RED_CEDAR,
	TULIP_POPLAR,
	RED_MAPLE,
	WHITE_OAK,
	SWEET_GUM,
}

@export var tree_count: int = 35
@export var far_tree_count: int = 8
@export var rock_count: int = 30
@export var marsh_count: int = 60
@export var grass_count: int = 2200
@export var trees_per_frame: int = 4
@export var grass_per_frame: int = 600
@export var seed_value: int = 1776
@export var tree_collision: bool = false

var _foliage_mats: Dictionary = {}
var _trunk_mats: Dictionary = {}
var _tree_root: Node3D
var _tree_jobs: Array = [] # {species, x, z, h, index}
var _grass_node: MultiMeshInstance3D
var _grass_pending: Array = []
var _phase: String = "idle"
var _next_tree_index: int = 0
var _rocks_node: MultiMeshInstance3D
var _marsh_node: MultiMeshInstance3D
var _grass_instance_count: int = 0


func _ready() -> void:
	add_to_group("shore_decor")
	# Let the first rendered frame (and splash dismiss) happen first.
	set_process(false)
	call_deferred("_begin_async_spawn")


func _begin_async_spawn() -> void:
	_build_species_materials()
	_spawn_rocks()
	_spawn_marsh()
	_queue_tree_jobs()
	_phase = "trees"
	set_process(true)
	print("ShoreDecor: async spawn started (trees=%d)" % _tree_jobs.size())


func _process(_delta: float) -> void:
	match _phase:
		"trees":
			_process_tree_batch()
		"grass_prep":
			_prepare_grass()
			_phase = "grass" if not _grass_pending.is_empty() else "done"
			if _phase == "done":
				set_process(false)
		"grass":
			_process_grass_batch()
		_:
			set_process(false)


func _build_species_materials() -> void:
	_foliage_mats = {
		Species.LOBLOLLY_PINE: _tint_twig(Color(0.32, 0.48, 0.24)),
		Species.EASTERN_RED_CEDAR: _tint_twig(Color(0.22, 0.38, 0.26)),
		Species.TULIP_POPLAR: _tint_twig(Color(0.40, 0.58, 0.26)),
		Species.RED_MAPLE: _tint_twig(Color(0.36, 0.52, 0.22)),
		Species.WHITE_OAK: _tint_twig(Color(0.34, 0.50, 0.24)),
		Species.SWEET_GUM: _tint_twig(Color(0.38, 0.54, 0.20)),
	}
	_trunk_mats = {
		Species.LOBLOLLY_PINE: _tint_trunk(Color(0.62, 0.52, 0.40)),
		Species.EASTERN_RED_CEDAR: _tint_trunk(Color(0.48, 0.36, 0.28)),
		Species.TULIP_POPLAR: _tint_trunk(Color(0.70, 0.62, 0.48)),
		Species.RED_MAPLE: _tint_trunk(Color(0.58, 0.42, 0.34)),
		Species.WHITE_OAK: _tint_trunk(Color(0.55, 0.45, 0.34)),
		Species.SWEET_GUM: _tint_trunk(Color(0.60, 0.48, 0.36)),
	}


func _tint_twig(color: Color) -> StandardMaterial3D:
	var mat := TWIG_MAT.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	return mat


func _tint_trunk(color: Color) -> StandardMaterial3D:
	var mat := TRUNK_MAT.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	return mat


func _queue_tree_jobs() -> void:
	if not ClassDB.class_exists("Tree3D"):
		push_warning("ShoreDecor: Tree3D addon missing — skip trees")
		_tree_jobs.clear()
		return

	_tree_root = Node3D.new()
	_tree_root.name = "TidewaterTrees"
	add_child(_tree_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var placed := 0
	var attempts := 0
	while placed < tree_count and attempts < tree_count * 40:
		attempts += 1
		var x := rng.randf_range(20.0, 220.0)
		var z := rng.randf_range(-40.0, 108.0)
		if CricketHillLandscape.is_battery_keepout(x, z):
			continue
		var h := CricketHillLandscape.height_at(x, z)
		if h < 1.3:
			continue
		if absf(x - 110.0) < 38.0 and z > 88.0 and z < 110.0 and rng.randf() > 0.35:
			continue
		_tree_jobs.append({
			"species": _pick_species(rng, false),
			"x": x, "z": z, "h": h, "index": placed,
		})
		placed += 1

	rng.seed = seed_value + 41
	var far_placed := 0
	var far_attempts := 0
	while far_placed < far_tree_count and far_attempts < far_tree_count * 30:
		far_attempts += 1
		var fx := rng.randf_range(1050.0, 1650.0)
		var fz := rng.randf_range(900.0, 1550.0)
		var fh := CricketHillLandscape.height_at(fx, fz)
		if fh < 1.2:
			continue
		_tree_jobs.append({
			"species": _pick_species(rng, true),
			"x": fx, "z": fz, "h": fh, "index": placed + far_placed,
		})
		far_placed += 1
	_next_tree_index = placed + far_placed


## Halt async spawn and strip heavy children before quit.
func shutdown() -> void:
	_phase = "done"
	_tree_jobs.clear()
	_grass_pending.clear()
	set_process(false)
	if _grass_node and is_instance_valid(_grass_node):
		if _grass_node.has_method("clear_all"):
			_grass_node.call("clear_all")
		_grass_node.visible = false
	if _rocks_node and is_instance_valid(_rocks_node) and _rocks_node.multimesh:
		_rocks_node.multimesh.instance_count = 0
	if _marsh_node and is_instance_valid(_marsh_node) and _marsh_node.multimesh:
		_marsh_node.multimesh.instance_count = 0
	if _tree_root and is_instance_valid(_tree_root):
		# Recursive Tree3D.free() is very slow; detach and let process exit reclaim.
		_tree_root.visible = false
		_tree_root.process_mode = Node.PROCESS_MODE_DISABLED
		remove_child(_tree_root)
		_tree_root = null


func get_debug_stats() -> Dictionary:
	var tree_n := 0
	if _tree_root:
		tree_n = _tree_root.get_child_count()
	return {
		"trees": tree_n,
		"grass": _grass_instance_count,
		"rocks": _rocks_node.multimesh.instance_count if _rocks_node and _rocks_node.multimesh else 0,
		"marsh": _marsh_node.multimesh.instance_count if _marsh_node and _marsh_node.multimesh else 0,
		"trees_visible": _tree_root.visible if _tree_root else false,
		"grass_visible": _grass_node.visible if _grass_node else false,
		"rocks_visible": _rocks_node.visible if _rocks_node else false,
		"marsh_visible": _marsh_node.visible if _marsh_node else false,
		"busy": _phase != "done" and _phase != "idle",
	}


func set_trees_visible(on: bool) -> void:
	if _tree_root:
		_tree_root.visible = on


func set_grass_visible(on: bool) -> void:
	if _grass_node:
		_grass_node.visible = on


func set_rocks_visible(on: bool) -> void:
	if _rocks_node:
		_rocks_node.visible = on


func set_marsh_visible(on: bool) -> void:
	if _marsh_node:
		_marsh_node.visible = on


## Queue more near-shelf trees (spawned a few per frame).
func add_trees(count: int) -> void:
	if count <= 0:
		return
	if not ClassDB.class_exists("Tree3D"):
		return
	if _tree_root == null:
		_tree_root = Node3D.new()
		_tree_root.name = "TidewaterTrees"
		add_child(_tree_root)
	if _foliage_mats.is_empty():
		_build_species_materials()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var added := 0
	var attempts := 0
	while added < count and attempts < count * 40:
		attempts += 1
		var x := rng.randf_range(20.0, 220.0)
		var z := rng.randf_range(-40.0, 108.0)
		if CricketHillLandscape.is_battery_keepout(x, z):
			continue
		var h := CricketHillLandscape.height_at(x, z)
		if h < 1.3:
			continue
		_tree_jobs.append({
			"species": _pick_species(rng, false),
			"x": x, "z": z, "h": h, "index": _next_tree_index,
		})
		_next_tree_index += 1
		added += 1
	if not _tree_jobs.is_empty():
		_phase = "trees"
		set_process(true)


## Queue more short grass blades.
func add_grass(count: int) -> void:
	if count <= 0:
		return
	if _grass_node == null:
		_prepare_grass_node_only()
	if _grass_node == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var added := 0
	var attempts := 0
	while added < count and attempts < count * 16:
		attempts += 1
		var x := rng.randf_range(15.0, 230.0)
		var z := rng.randf_range(-30.0, 125.0)
		if CricketHillLandscape.is_battery_keepout(x, z):
			continue
		var h := CricketHillLandscape.height_at(x, z)
		if h < 0.55 or h > 12.0:
			continue
		_grass_pending.append({
			"x": x, "z": z, "h": h, "s": rng.randf_range(0.7, 1.15), "yaw": rng.randf() * TAU,
		})
		added += 1
	if not _grass_pending.is_empty():
		# Don't interrupt tree spawn; trees batch will hand off to grass when done.
		if _phase != "trees" and _tree_jobs.is_empty():
			_phase = "grass"
			set_process(true)


func _prepare_grass_node_only() -> void:
	var grass_script := load("res://addons/simplegrasstextured/grass.gd") as Script
	if grass_script == null:
		return
	_grass_node = MultiMeshInstance3D.new()
	_grass_node.name = "SimpleGrassTextured"
	_grass_node.set_script(grass_script)
	_grass_node.set("albedo", Color(0.48, 0.62, 0.32))
	_grass_node.set("scale_h", 0.42)
	_grass_node.set("scale_w", 0.95)
	_grass_node.set("scale_var", -0.45)
	_grass_node.set("grass_strength", 0.28)
	_grass_node.set("interactive", false)
	_grass_node.set("optimization_by_distance", true)
	_grass_node.set("optimization_dist_min", 20.0)
	_grass_node.set("optimization_dist_max", 70.0)
	_grass_node.set("sgt_dist_min", 0.35)
	add_child(_grass_node)
	if _grass_node.has_method("update_all_material"):
		_grass_node.call("update_all_material")


func _process_tree_batch() -> void:
	var n := mini(trees_per_frame, _tree_jobs.size())
	for _i in n:
		var job: Dictionary = _tree_jobs.pop_front()
		_add_tree(
			_tree_root,
			job["species"],
			float(job["x"]),
			float(job["z"]),
			float(job["h"]),
			int(job["index"])
		)
	if _tree_jobs.is_empty():
		print("ShoreDecor: trees done")
		if _grass_node == null:
			_phase = "grass_prep"
		elif not _grass_pending.is_empty():
			_phase = "grass"
		else:
			_phase = "done"
			set_process(false)


func _prepare_grass() -> void:
	if _grass_node == null:
		_prepare_grass_node_only()
	if _grass_node == null:
		push_warning("ShoreDecor: SimpleGrassTextured missing — skip grass")
		_phase = "done"
		set_process(false)
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 77
	var attempts := 0
	while _grass_pending.size() < grass_count and attempts < grass_count * 16:
		attempts += 1
		var x := rng.randf_range(15.0, 230.0)
		var z := rng.randf_range(-30.0, 125.0)
		if CricketHillLandscape.is_battery_keepout(x, z):
			continue
		var h := CricketHillLandscape.height_at(x, z)
		if h < 0.55 or h > 12.0:
			continue
		if h < 1.4 and rng.randf() > 0.55:
			continue
		var s := rng.randf_range(0.7, 1.15)
		_grass_pending.append({
			"x": x, "z": z, "h": h, "s": s, "yaw": rng.randf() * TAU,
		})
	_phase = "grass"


func _process_grass_batch() -> void:
	if _grass_node == null:
		_phase = "done"
		set_process(false)
		return

	var batch: Array = []
	var n := mini(grass_per_frame, _grass_pending.size())
	for _i in n:
		var g: Dictionary = _grass_pending.pop_front()
		var xf: Transform3D = _grass_node.call(
			"eval_grass_transform",
			Vector3(float(g["x"]), float(g["h"]), float(g["z"])),
			Vector3.UP,
			Vector3(float(g["s"]), float(g["s"]), float(g["s"])),
			float(g["yaw"])
		)
		batch.append(xf)

	if not batch.is_empty():
		_grass_node.call("add_grass_batch", batch)
		_grass_node.call("_update_multimesh")
		_grass_instance_count += batch.size()

	if _grass_pending.is_empty():
		print("ShoreDecor: grass done")
		_phase = "done"
		set_process(false)


func _pick_species(rng: RandomNumberGenerator, island: bool) -> Species:
	var roll := rng.randf()
	if island:
		if roll < 0.40:
			return Species.LOBLOLLY_PINE
		if roll < 0.55:
			return Species.EASTERN_RED_CEDAR
		if roll < 0.70:
			return Species.SWEET_GUM
		if roll < 0.82:
			return Species.RED_MAPLE
		if roll < 0.92:
			return Species.WHITE_OAK
		return Species.TULIP_POPLAR
	if roll < 0.34:
		return Species.LOBLOLLY_PINE
	if roll < 0.48:
		return Species.EASTERN_RED_CEDAR
	if roll < 0.62:
		return Species.TULIP_POPLAR
	if roll < 0.74:
		return Species.RED_MAPLE
	if roll < 0.88:
		return Species.WHITE_OAK
	return Species.SWEET_GUM


func _add_tree(root: Node3D, species: Species, x: float, z: float, h: float, index: int) -> void:
	var tree: Node3D = ClassDB.instantiate("Tree3D") as Node3D
	tree.name = "Tree_%s_%d" % [_species_name(species), index]
	# Configure BEFORE add_child so Tree3D builds the mesh once.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 10007 + index * 17
	_apply_species_shape(tree, rng, species)
	tree.set("material_trunk", _trunk_mats[species])
	tree.set("material_twig", _foliage_mats[species])
	if tree_collision:
		tree.set("collision_enabled", true)
		tree.set("collision_type", 0)
	var s := _species_scale(rng, species)
	tree.scale = Vector3(s, s, s)
	tree.rotation.y = rng.randf() * TAU
	tree.position = Vector3(x, h, z)
	root.add_child(tree)


func _species_name(species: Species) -> String:
	match species:
		Species.LOBLOLLY_PINE:
			return "Loblolly"
		Species.EASTERN_RED_CEDAR:
			return "RedCedar"
		Species.TULIP_POPLAR:
			return "TulipPoplar"
		Species.RED_MAPLE:
			return "RedMaple"
		Species.WHITE_OAK:
			return "WhiteOak"
		Species.SWEET_GUM:
			return "SweetGum"
	return "Tree"


func _species_scale(rng: RandomNumberGenerator, species: Species) -> float:
	match species:
		Species.LOBLOLLY_PINE:
			return rng.randf_range(1.05, 1.55)
		Species.EASTERN_RED_CEDAR:
			return rng.randf_range(0.65, 1.05)
		Species.TULIP_POPLAR:
			return rng.randf_range(1.15, 1.7)
		Species.RED_MAPLE:
			return rng.randf_range(0.85, 1.25)
		Species.WHITE_OAK:
			return rng.randf_range(0.95, 1.4)
		Species.SWEET_GUM:
			return rng.randf_range(0.9, 1.35)
	return 1.0


func _apply_species_shape(tree: Node3D, rng: RandomNumberGenerator, species: Species) -> void:
	tree.set("seed", rng.randi_range(1, 99999))
	tree.set("twig_enable", true)
	match species:
		Species.LOBLOLLY_PINE:
			tree.set("trunk_branches_count", rng.randi_range(6, 9))
			tree.set("trunk_height", rng.randi_range(10, 16))
			tree.set("trunk_branch_length", rng.randf_range(0.45, 0.75))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.65, 0.85))
			tree.set("trunk_drop_amount", rng.randf_range(0.15, 0.4))
			tree.set("trunk_grow_amount", rng.randf_range(0.05, 0.2))
			tree.set("trunk_max_radius", rng.randf_range(0.16, 0.26))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.6, 0.78))
			tree.set("trunk_climb_rate", rng.randf_range(0.35, 0.6))
			tree.set("trunk_kink", rng.randf_range(-0.08, 0.08))
			tree.set("trunk_twist", rng.randf_range(-1.5, 1.5))
			tree.set("trunk_length", rng.randf_range(3.2, 5.8))
			tree.set("twig_scale", rng.randf_range(0.4, 0.7))
		Species.EASTERN_RED_CEDAR:
			tree.set("trunk_branches_count", rng.randi_range(7, 11))
			tree.set("trunk_height", rng.randi_range(7, 12))
			tree.set("trunk_branch_length", rng.randf_range(0.25, 0.45))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.7, 0.9))
			tree.set("trunk_drop_amount", rng.randf_range(0.0, 0.15))
			tree.set("trunk_grow_amount", rng.randf_range(-0.05, 0.08))
			tree.set("trunk_max_radius", rng.randf_range(0.1, 0.18))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.55, 0.7))
			tree.set("trunk_climb_rate", rng.randf_range(0.4, 0.7))
			tree.set("trunk_kink", rng.randf_range(-0.05, 0.05))
			tree.set("trunk_twist", rng.randf_range(-1.0, 1.0))
			tree.set("trunk_length", rng.randf_range(2.0, 3.8))
			tree.set("twig_scale", rng.randf_range(0.35, 0.6))
		Species.TULIP_POPLAR:
			tree.set("trunk_branches_count", rng.randi_range(4, 6))
			tree.set("trunk_height", rng.randi_range(11, 17))
			tree.set("trunk_branch_length", rng.randf_range(0.7, 1.15))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.5, 0.7))
			tree.set("trunk_drop_amount", rng.randf_range(0.05, 0.25))
			tree.set("trunk_grow_amount", rng.randf_range(0.0, 0.15))
			tree.set("trunk_max_radius", rng.randf_range(0.18, 0.3))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.5, 0.68))
			tree.set("trunk_climb_rate", rng.randf_range(0.2, 0.45))
			tree.set("trunk_kink", rng.randf_range(-0.12, 0.12))
			tree.set("trunk_twist", rng.randf_range(-2.0, 2.0))
			tree.set("trunk_length", rng.randf_range(3.5, 6.2))
			tree.set("twig_scale", rng.randf_range(0.55, 0.95))
		Species.RED_MAPLE:
			tree.set("trunk_branches_count", rng.randi_range(5, 8))
			tree.set("trunk_height", rng.randi_range(7, 12))
			tree.set("trunk_branch_length", rng.randf_range(0.6, 1.0))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.55, 0.75))
			tree.set("trunk_drop_amount", rng.randf_range(0.1, 0.35))
			tree.set("trunk_grow_amount", rng.randf_range(-0.05, 0.12))
			tree.set("trunk_max_radius", rng.randf_range(0.12, 0.22))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.55, 0.72))
			tree.set("trunk_climb_rate", rng.randf_range(0.25, 0.5))
			tree.set("trunk_kink", rng.randf_range(-0.18, 0.18))
			tree.set("trunk_twist", rng.randf_range(-2.5, 2.5))
			tree.set("trunk_length", rng.randf_range(2.4, 4.5))
			tree.set("twig_scale", rng.randf_range(0.5, 0.9))
		Species.WHITE_OAK:
			tree.set("trunk_branches_count", rng.randi_range(5, 8))
			tree.set("trunk_height", rng.randi_range(6, 11))
			tree.set("trunk_branch_length", rng.randf_range(0.85, 1.35))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.45, 0.65))
			tree.set("trunk_drop_amount", rng.randf_range(0.2, 0.45))
			tree.set("trunk_grow_amount", rng.randf_range(-0.1, 0.08))
			tree.set("trunk_max_radius", rng.randf_range(0.22, 0.36))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.45, 0.65))
			tree.set("trunk_climb_rate", rng.randf_range(0.15, 0.4))
			tree.set("trunk_kink", rng.randf_range(-0.2, 0.2))
			tree.set("trunk_twist", rng.randf_range(-3.0, 3.0))
			tree.set("trunk_length", rng.randf_range(2.2, 4.2))
			tree.set("twig_scale", rng.randf_range(0.6, 1.05))
		Species.SWEET_GUM:
			tree.set("trunk_branches_count", rng.randi_range(5, 8))
			tree.set("trunk_height", rng.randi_range(8, 13))
			tree.set("trunk_branch_length", rng.randf_range(0.55, 0.95))
			tree.set("trunk_branch_length_falloff", rng.randf_range(0.55, 0.8))
			tree.set("trunk_drop_amount", rng.randf_range(0.08, 0.3))
			tree.set("trunk_grow_amount", rng.randf_range(-0.05, 0.1))
			tree.set("trunk_max_radius", rng.randf_range(0.14, 0.24))
			tree.set("trunk_radius_falloff_rate", rng.randf_range(0.55, 0.75))
			tree.set("trunk_climb_rate", rng.randf_range(0.25, 0.55))
			tree.set("trunk_kink", rng.randf_range(-0.15, 0.15))
			tree.set("trunk_twist", rng.randf_range(-2.2, 2.2))
			tree.set("trunk_length", rng.randf_range(2.6, 4.8))
			tree.set("twig_scale", rng.randf_range(0.45, 0.85))


func _spawn_rocks() -> void:
	var mesh := _make_rock_mesh()
	var multi := MultiMeshInstance3D.new()
	multi.name = "Rocks"
	_rocks_node = multi
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = rock_count
	multi.multimesh = mm
	add_child(multi)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 9
	var i := 0
	var attempts := 0
	while i < rock_count and attempts < rock_count * 25:
		attempts += 1
		var x := rng.randf_range(40.0, 190.0)
		var z := rng.randf_range(10.0, 110.0)
		if CricketHillLandscape.is_battery_keepout(x, z):
			continue
		var h := CricketHillLandscape.height_at(x, z)
		if h < 0.4 or h > 14.0:
			continue
		var s := rng.randf_range(0.35, 1.5)
		var xf := Transform3D.IDENTITY
		xf = xf.scaled(Vector3(s, s * rng.randf_range(0.5, 1.1), s))
		xf = xf.rotated(Vector3.UP, rng.randf() * TAU)
		xf = xf.rotated(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		xf.origin = Vector3(x, h - 0.05, z)
		mm.set_instance_transform(i, xf)
		i += 1
	mm.instance_count = i


func _spawn_marsh() -> void:
	var mesh := _make_marsh_mesh()
	var multi := MultiMeshInstance3D.new()
	multi.name = "MarshGrass"
	_marsh_node = multi
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = marsh_count
	multi.multimesh = mm
	add_child(multi)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 21
	var i := 0
	var attempts := 0
	while i < marsh_count and attempts < marsh_count * 30:
		attempts += 1
		var x := rng.randf_range(50.0, 180.0)
		var z := rng.randf_range(112.0, 175.0)
		var h := CricketHillLandscape.height_at(x, z)
		if h < 0.05 or h > 2.8:
			continue
		var s := rng.randf_range(0.55, 1.15)
		var xf := Transform3D.IDENTITY
		xf = xf.scaled(Vector3(s, s * rng.randf_range(0.7, 1.2), s))
		xf = xf.rotated(Vector3.UP, rng.randf() * TAU)
		xf.origin = Vector3(x, h, z)
		mm.set_instance_transform(i, xf)
		i += 1
	mm.instance_count = i


func _make_rock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(1.0, 0.7, 0.85), Vector3.ZERO, Color(0.38, 0.34, 0.3))
	_add_box(st, Vector3(0.55, 0.45, 0.7), Vector3(0.35, 0.15, -0.1), Color(0.32, 0.3, 0.27))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.33, 0.29)
	mat.roughness = 0.97
	mesh.surface_set_material(0, mat)
	return mesh


func _make_marsh_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.08, 0.7, 0.08), Vector3(0, 0.35, 0), Color(0.25, 0.4, 0.18))
	_add_box(st, Vector3(0.07, 0.55, 0.07), Vector3(0.12, 0.28, 0.05), Color(0.3, 0.42, 0.16))
	_add_box(st, Vector3(0.07, 0.6, 0.07), Vector3(-0.1, 0.3, -0.08), Color(0.22, 0.36, 0.14))
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.4, 0.17)
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	return mesh


func _add_box(st: SurfaceTool, size: Vector3, center: Vector3, color: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var c := center
	var verts := [
		c + Vector3(-hx, -hy, hz),
		c + Vector3(hx, -hy, hz),
		c + Vector3(hx, hy, hz),
		c + Vector3(-hx, hy, hz),
		c + Vector3(-hx, -hy, -hz),
		c + Vector3(hx, -hy, -hz),
		c + Vector3(hx, hy, -hz),
		c + Vector3(-hx, hy, -hz),
	]
	var faces := [
		[0, 1, 2, 3],
		[5, 4, 7, 6],
		[4, 0, 3, 7],
		[1, 5, 6, 2],
		[3, 2, 6, 7],
		[4, 5, 1, 0],
	]
	for face in faces:
		var v0: Vector3 = verts[face[0]]
		var v1: Vector3 = verts[face[1]]
		var v2: Vector3 = verts[face[2]]
		var v3: Vector3 = verts[face[3]]
		var n := (v1 - v0).cross(v2 - v0).normalized()
		for tri in [[v0, v1, v2], [v0, v2, v3]]:
			for v in tri:
				st.set_normal(n)
				st.set_color(color)
				st.add_vertex(v)
