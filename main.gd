class_name Main
extends Node3D
## Assembles Cricket Hill theater, player, AI ships, batteries, militia, and HUD.

const THEATER_SCENE := preload("res://theaters/cricket_hill_1776/theater_root.tscn")
const PLAYER_SCENE := preload("res://actors/player_pawn.tscn")
const SHIP_VICTORY_SCENE := preload("res://actors/ship.tscn")
const SHIP_ENTERPRISE_SCENE := preload("res://actors/ship_enterprise.tscn")
const SHIP_FRIGATE_SIMPLE_SCENE := preload("res://actors/ship_frigate_simple.tscn")
const BOAT_MEDIUM_SCENE := preload("res://actors/boat_medium.tscn")
const BOAT_SMALL_SCENE := preload("res://actors/boat_small.tscn")
const WEAPON_STATION_SCENE := preload("res://combat/shore_cannon.tscn")
const MILITIA_SCENE := preload("res://actors/militia_npc.tscn")
const HUD_SCENE := preload("res://ui/hud.tscn")
const SHIP_BROADSIDE_SCRIPT := preload("res://combat/ship_broadside.gd")
const DEBUG_PERF_PANEL_SCRIPT := preload("res://ui/debug_perf_panel.gd")

var _theater: Node3D
var _player: PlayerPawn
var _hud: HUD
var _mission_controller: MissionController
var _quitting: bool = false
var _quit_overlay: CanvasLayer


func _ready() -> void:
	# Handle window X / Alt+F4 ourselves so voxel/decor can shut down first.
	get_tree().set_auto_accept_quit(false)

	_theater = THEATER_SCENE.instantiate() as Node3D
	add_child(_theater)
	var shore := _theater.get_node_or_null("DiggableShore")
	if shore and shore.has_method("setup_shore"):
		shore.setup_shore()

	_mission_controller = _theater.get_node("MissionController") as MissionController

	_spawn_player()
	_spawn_batteries()
	_spawn_ships()
	_spawn_militia()
	_spawn_hud()
	_spawn_debug_perf()
	_setup_grass_interaction()

	if _hud:
		_hud.set_objective("Drive British ships from the Gwynn's Island anchorage")
		_hud.set_mode("MUSKET")
		if _player and _player.role_switcher:
			_player.role_switcher.mode_changed.connect(_on_player_mode_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_clean_quit()


func _unhandled_input(event: InputEvent) -> void:
	if _quitting:
		return
	if event.is_action_pressed("ui_cancel"):
		request_clean_quit()
		get_viewport().set_input_as_handled()


## Staged shutdown so VoxelTerrain / Tree3D teardown does not hang the process.
func request_clean_quit() -> void:
	if _quitting:
		return
	_quitting = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_show_quitting_overlay()
	_run_clean_quit.call_deferred()


func _run_clean_quit() -> void:
	# Freeze gameplay systems first (Main stays ALWAYS so awaits still run).
	get_tree().paused = true

	var grass := get_node_or_null("/root/SimpleGrass")
	if grass and grass.has_method("set_interactive"):
		grass.call("set_interactive", false)

	for ship in get_tree().get_nodes_in_group("ships"):
		if ship is Node:
			(ship as Node).set_process(false)
			(ship as Node).set_physics_process(false)
			(ship as Node).process_mode = Node.PROCESS_MODE_DISABLED

	# Disable voxel viewers so the terrain stops requesting blocks.
	if _player:
		_player.set_process(false)
		_player.set_physics_process(false)
		_player.process_mode = Node.PROCESS_MODE_DISABLED
		var viewer := _player.find_child("VoxelViewer", true, false)
		if viewer:
			if "view_distance" in viewer:
				viewer.set("view_distance", 0)
			viewer.queue_free()

	var shore := get_tree().get_first_node_in_group("diggable_shore")
	if shore and shore.has_method("prepare_shutdown"):
		shore.call("prepare_shutdown")

	var decor := get_tree().get_first_node_in_group("shore_decor")
	if decor and decor.has_method("shutdown"):
		decor.call("shutdown")

	# Let worker threads notice empty viewers / stopped loading.
	await get_tree().create_timer(0.2, true, false, true).timeout

	# Free ships in one pass (avoid AI still chasing freed nodes).
	var ships := get_tree().get_nodes_in_group("ships")
	for ship in ships:
		if is_instance_valid(ship):
			ship.free()

	if shore and is_instance_valid(shore) and shore.has_method("free_terrain"):
		shore.call("free_terrain")

	await get_tree().process_frame
	await get_tree().process_frame

	# SceneTree.quit() can stall for minutes freeing Tree3D / MultiMesh / ships.
	# Voxel workers are already joined via free_terrain(); force a fast process exit.
	OS.kill(OS.get_process_id())


func _setup_grass_interaction() -> void:
	var grass := get_node_or_null("/root/SimpleGrass")
	if grass == null:
		return
	# Interactive grass runs several SubViewports every frame — too expensive in combat.
	if grass.has_method("set_interactive"):
		grass.call("set_interactive", false)
	if grass.has_method("set_wind_strength"):
		grass.call("set_wind_strength", 0.18)


func _process(_delta: float) -> void:
	if _hud == null or _player == null:
		return

	if _player.current_station is WeaponStation:
		_hud.set_reload((_player.current_station as WeaponStation).reload_progress)
	else:
		_hud.set_reload(_player.get_musket_reload_progress())

	var grass := get_node_or_null("/root/SimpleGrass")
	if grass and grass.has_method("set_player_position"):
		grass.call("set_player_position", _player.global_position)


func _on_player_mode_changed(mode: RoleSwitcher.Mode) -> void:
	match mode:
		RoleSwitcher.Mode.MUSKET:
			_hud.set_mode("MUSKET")
		RoleSwitcher.Mode.CANNON:
			_hud.set_mode("CANNON")
		RoleSwitcher.Mode.ORDER:
			_hud.set_mode("ORDER")


func _spawn_player() -> void:
	var spawn := _theater.get_node("PlayerSpawn") as Node3D
	_player = PLAYER_SCENE.instantiate() as PlayerPawn
	add_child(_player)
	# Behind the upper battery on the inland shelf; face the bay (+Z).
	var wx := spawn.global_position.x
	var wz := spawn.global_position.z
	var ground_y := CricketHillLandscape.height_at(wx, wz)
	_player.global_position = Vector3(wx, ground_y + 0.15, wz)
	_player.rotation.y = 0.0


func _spawn_batteries() -> void:
	# Period Cricket Hill: guns on the NE bluff overlooking Milford Haven
	# (+Z = north toward Gwynn's Island). Lower battery hugs the shore;
	# upper battery sits a short step inland. 12-pdr meshes stand in for the
	# historical lighter lower-battery guns.
	var layout: Array = [
		# Upper battery — inland shelf, faces the channel.
		{"x": 100.0, "z": 98.0, "lb": 18},
		{"x": 115.0, "z": 98.0, "lb": 18},
		# Lower battery — crest ~15–25 m from water, slight crescent.
		{"x": 90.0, "z": 112.0, "lb": 12},
		{"x": 100.0, "z": 114.0, "lb": 12},
		{"x": 110.0, "z": 115.0, "lb": 12},
		{"x": 120.0, "z": 114.0, "lb": 12},
		{"x": 130.0, "z": 112.0, "lb": 12},
	]

	for entry in layout:
		var gun := WEAPON_STATION_SCENE.instantiate() as WeaponStation
		gun.pound_rating = int(entry["lb"])
		gun.player_usable = true
		gun.yaw_limit = 45.0
		gun.pitch_limit = 15.0
		gun.aim_lerp_speed = 3.0

		var wx := float(entry["x"])
		var wz := float(entry["z"])
		var ground_y := CricketHillLandscape.height_at(wx, wz)
		# Must be in the tree before setting global_position.
		gun.rotation.y = 0.0
		add_child(gun)
		gun.global_position = Vector3(wx, ground_y, wz)
		_seat_carriage_on_ground(gun, ground_y)
		gun.setup_carriage_rig()
		gun.capture_base_yaw()

		gun.add_to_group("batteries")
		if _mission_controller:
			_mission_controller.register_battery(gun)


## Place carriage wheels on the dirt using the GLB mesh AABB (no arbitrary lift).
func _seat_carriage_on_ground(gun: WeaponStation, ground_y: float) -> void:
	var model := gun.get_node_or_null("Model") as Node3D
	if model == null:
		gun.global_position.y = ground_y
		return

	var s := 1.15 if gun.pound_rating >= 18 else 1.0
	model.scale = Vector3(s, s, s)
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO

	var aabb := _combined_mesh_aabb(model)
	# Model-local AABB is pre-scale; Model.scale applies uniformly.
	model.position.y = -aabb.position.y * s
	# Tiny lift so voxel collision doesn't sink the rims.
	gun.global_position.y = ground_y + 0.04

	var height := aabb.size.y * s
	var front_z := (aabb.position.z + aabb.size.z) * s
	var back_z := aabb.position.z * s

	var muzzle := gun.get_node_or_null("Muzzle") as Marker3D
	if muzzle:
		muzzle.position = Vector3(0.0, height * 0.72, front_z * 0.9)
		muzzle.rotation.y = PI
	var seat := gun.get_node_or_null("Seat") as Marker3D
	if seat:
		seat.position = Vector3(0.0, height * 0.88, back_z - 0.4)


func _combined_mesh_aabb(model: Node3D) -> AABB:
	var result := AABB()
	var has := false
	var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _local_xform_to_ancestor(model, mi)
		var local := _xform_aabb(xf, mi.mesh.get_aabb())
		if not has:
			result = local
			has = true
		else:
			result = result.merge(local)
	if not has:
		return AABB(Vector3(-0.5, 0.0, -1.0), Vector3(1.0, 0.9, 2.0))
	return result


func _local_xform_to_ancestor(ancestor: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _xform_aabb(xf: Transform3D, aabb: AABB) -> AABB:
	var out := AABB(xf * aabb.get_endpoint(0), Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xf * aabb.get_endpoint(i))
	return out


func _spawn_ships() -> void:
	var patrol := PackedVector3Array([
		(_theater.get_node("Anchorage/PatrolA") as Marker3D).global_position,
		(_theater.get_node("Anchorage/PatrolB") as Marker3D).global_position,
		(_theater.get_node("Anchorage/PatrolC") as Marker3D).global_position,
	])
	var exit_marker := _theater.get_node("ExitNorth") as Marker3D
	var anchorage := (_theater.get_node("Anchorage") as Node3D).global_position

	# Fighting line: Victory + 1 Enterprise + a few frigates. Decorative boats stay thin.
	var roster: Array = []
	roster.append({"scene": SHIP_VICTORY_SCENE, "counts_for_win": true, "arm": "victory"})
	roster.append({"scene": SHIP_ENTERPRISE_SCENE, "counts_for_win": true, "arm": "enterprise"})
	for _i in 3:
		roster.append({"scene": SHIP_FRIGATE_SIMPLE_SCENE, "counts_for_win": true, "arm": "frigate"})
	for _i in 4:
		roster.append({"scene": BOAT_MEDIUM_SCENE, "counts_for_win": false, "arm": ""})
	for _i in 6:
		roster.append({"scene": BOAT_SMALL_SCENE, "counts_for_win": false, "arm": ""})

	var rng := RandomNumberGenerator.new()
	rng.seed = 1776
	var positions := _fleet_water_positions(roster.size(), anchorage, patrol, rng)

	for i in roster.size():
		var entry: Dictionary = roster[i]
		var ship := (entry["scene"] as PackedScene).instantiate() as ShipRoot
		add_child(ship)
		var pos: Vector3 = positions[i]
		ship.global_position = pos
		ship.global_position.y = -0.35
		# Lengthwise to shore: face east so port battery bears on the bluff.
		ship.rotation.y = PI * 0.5 + rng.randf_range(-0.08, 0.08)

		var arm: String = str(entry.get("arm", ""))
		if arm != "":
			_arm_ship_broadside(ship, arm)

		var agent := ship.get_node_or_null("ShipAgent") as ShipAgent
		if agent:
			agent.patrol_points = _jitter_patrol(patrol, rng)
			agent.exit_marker = exit_marker
			agent.combat_range = 240.0 if arm != "" else 90.0
			agent.broadside_standoff = 48.0 + rng.randf_range(-6.0, 10.0)
			agent.refresh_weapons()

		var motion := ship.get_node_or_null("BoatMotion") as BoatMotion
		if motion:
			motion.visual = ship.get_node_or_null("Visuals") as Node3D
			# Keep ships sliding along the line instead of racing in.
			if arm != "":
				motion.max_speed = 7.5 if arm == "victory" else 9.0

		if entry["counts_for_win"] and _mission_controller:
			_mission_controller.register_ship(ship)


func _arm_ship_broadside(ship: ShipRoot, profile: String) -> void:
	match profile:
		"victory":
			SHIP_BROADSIDE_SCRIPT.install(ship, 6, 30.0, 16.0, 6.0, 6)
		"enterprise":
			SHIP_BROADSIDE_SCRIPT.install(ship, 4, 16.0, 8.0, 4.5, 6)
		"frigate":
			SHIP_BROADSIDE_SCRIPT.install(ship, 2, 12.0, 7.0, 3.2, 6)
		_:
			pass


func _fleet_water_positions(
	count: int,
	anchorage: Vector3,
	patrol: PackedVector3Array,
	rng: RandomNumberGenerator
) -> Array[Vector3]:
	var out: Array[Vector3] = []
	# Fighting line just north of the batteries (~z 115), then denser rows behind.
	var cols := 10
	var spacing_x := 14.0
	var spacing_z := 18.0
	var origin_x := anchorage.x - spacing_x * float(cols - 1) * 0.5
	var origin_z := maxf(anchorage.z - 12.0, 145.0)
	var i := 0
	var attempts := 0
	while out.size() < count and attempts < count * 50:
		attempts += 1
		var col := i % cols
		var row := int(i / cols)
		i += 1
		var x := origin_x + float(col) * spacing_x + rng.randf_range(-4.0, 4.0)
		var z := origin_z + float(row) * spacing_z + rng.randf_range(-4.0, 4.0)
		if CricketHillLandscape.height_at(x, z) > 0.35:
			x = patrol[1].x + rng.randf_range(-50.0, 50.0)
			z = patrol[1].z + rng.randf_range(0.0, 80.0)
			if CricketHillLandscape.height_at(x, z) > 0.35:
				continue
		out.append(Vector3(x, 0.15, z))
	while out.size() < count:
		out.append(patrol[1] + Vector3(rng.randf_range(-40.0, 40.0), 0.0, rng.randf_range(0.0, 40.0)))
	return out


func _jitter_patrol(patrol: PackedVector3Array, rng: RandomNumberGenerator) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for p in patrol:
		pts.append(p + Vector3(rng.randf_range(-12.0, 12.0), 0.0, rng.randf_range(-6.0, 6.0)))
	return pts


func _spawn_militia() -> void:
	var spawn := _theater.get_node("PlayerSpawn") as Node3D
	var offsets := [Vector3(-6, 0, 2), Vector3(6, 0, 2)]
	for offset in offsets:
		var npc := MILITIA_SCENE.instantiate() as CharacterBody3D
		add_child(npc)
		var pos: Vector3 = spawn.global_position + offset
		pos.y = CricketHillLandscape.height_at(pos.x, pos.z) + 0.15
		npc.global_position = pos


func _spawn_hud() -> void:
	_hud = HUD_SCENE.instantiate() as HUD
	_hud.add_to_group("hud")
	add_child(_hud)


func _spawn_debug_perf() -> void:
	var panel: CanvasLayer = DEBUG_PERF_PANEL_SCRIPT.new()
	panel.name = "DebugPerfPanel"
	add_child(panel)


func _show_quitting_overlay() -> void:
	if _quit_overlay and is_instance_valid(_quit_overlay):
		return
	_quit_overlay = CanvasLayer.new()
	_quit_overlay.layer = 100
	_quit_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_quit_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quit_overlay.add_child(dim)
	var label := Label.new()
	label.text = "Quitting…"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 28)
	_quit_overlay.add_child(label)
