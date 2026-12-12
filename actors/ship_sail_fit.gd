class_name ShipSailFit
extends RefCounted
## Aligns / scales a SailsMesh to its sibling HullMesh (shared Victory sails asset).


func fit(visuals: Node3D) -> void:
	if visuals == null:
		return
	var hull := visuals.get_node_or_null("HullMesh") as MeshInstance3D
	var sails := visuals.get_node_or_null("SailsMesh") as MeshInstance3D
	if hull == null or sails == null or hull.mesh == null or sails.mesh == null:
		return

	# Reset any prior pose so reimports + fit stay deterministic.
	sails.rotation = Vector3.ZERO
	sails.scale = Vector3.ONE
	sails.position = Vector3.ZERO

	var h_aabb := hull.mesh.get_aabb()
	var s_aabb := sails.mesh.get_aabb()
	if h_aabb.size.length() < 0.01 or s_aabb.size.length() < 0.01:
		return

	# Match hull length, but never let masts exceed ~2.8× hull height.
	var scale_len := h_aabb.size.z / maxf(s_aabb.size.z, 0.01)
	var scale_h := (h_aabb.size.y * 2.8) / maxf(s_aabb.size.y, 0.01)
	var scale_factor := minf(scale_len, scale_h)
	sails.scale = Vector3(scale_factor, scale_factor, scale_factor)

	var scaled := AABB(s_aabb.position * scale_factor, s_aabb.size * scale_factor)
	var hull_mid := h_aabb.get_center()
	var sails_mid := scaled.get_center()
	# Seat sail foot on the upper deck (~42% up the hull).
	var deck_y := h_aabb.position.y + h_aabb.size.y * 0.42
	sails.position = Vector3(
		hull_mid.x - sails_mid.x,
		deck_y - scaled.position.y,
		hull_mid.z - sails_mid.z
	)
