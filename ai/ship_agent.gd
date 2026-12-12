class_name ShipAgent
extends Node
## Patrol, engage shore targets on a broadside track, abandon when broken.

enum State { PATROL, COMBAT, ABANDON }

@export var ship: ShipRoot
@export var patrol_path: Path3D
@export var patrol_points: PackedVector3Array
@export var exit_marker: Node3D
@export var combat_range: float = 220.0
@export var patrol_arrival_distance: float = 14.0
@export var abandon_close_distance: float = 10.0
## Desired water distance from shore batteries while engaging.
@export var broadside_standoff: float = 55.0
@export var aim_scatter: float = 14.0
@export var short_fall_bias: float = 18.0
@export var fire_check_interval: float = 0.2

var _state: State = State.PATROL
var _patrol_world_points: PackedVector3Array = PackedVector3Array()
var _patrol_index: int = 0
var _combat_target: Node3D
var _boat_motion: BoatMotion
var _weapon_stations: Array[Node] = []
var _despawn_pending: bool = false
var _cruise_sign: float = 1.0
var _broadside_anchor_z: float = 160.0
var _fire_check_cooldown: float = 0.0


func _ready() -> void:
	if ship == null and get_parent() is ShipRoot:
		ship = get_parent() as ShipRoot
	if ship == null:
		push_warning("ShipAgent requires a ShipRoot parent or export.")
		set_process(false)
		return

	_boat_motion = ship.get_boat_motion()
	_collect_weapon_stations(ship)
	_resolve_patrol_points()
	_cruise_sign = 1.0 if randf() > 0.5 else -1.0

	ship.abandon_started.connect(_on_ship_abandon_started)
	if ship.is_abandoned():
		_enter_abandon()


func refresh_weapons() -> void:
	_weapon_stations.clear()
	_collect_weapon_stations(ship)


func _physics_process(delta: float) -> void:
	if ship == null or not is_instance_valid(ship):
		return
	if _boat_motion == null:
		return

	if ship.is_abandoned() and _state != State.ABANDON:
		_enter_abandon()

	match _state:
		State.PATROL:
			_process_patrol(delta)
		State.COMBAT:
			_process_combat(delta)
		State.ABANDON:
			_process_abandon(delta)


func _process_patrol(delta: float) -> void:
	var target := _find_best_combat_target()
	if target:
		_combat_target = target
		_broadside_anchor_z = _estimate_battery_line_z() + broadside_standoff
		_state = State.COMBAT
		return

	if _patrol_world_points.is_empty():
		return

	var next_point := _patrol_world_points[_patrol_index]
	_boat_motion.steer_toward(delta, next_point)

	if ship.global_position.distance_to(next_point) <= patrol_arrival_distance:
		_patrol_index = (_patrol_index + 1) % _patrol_world_points.size()


func _process_combat(delta: float) -> void:
	if _combat_target == null or not is_instance_valid(_combat_target):
		_combat_target = _find_best_combat_target()
		if _combat_target == null:
			_state = State.PATROL
			return

	if ship.global_position.distance_to(_combat_target.global_position) > combat_range:
		_combat_target = _find_best_combat_target()
		if _combat_target == null:
			_state = State.PATROL
			return

	# Sail lengthwise while keeping port broadside toward the bluff.
	# Face mostly east so port (-X) aims south (-Z) at the batteries.
	var x_min := 70.0
	var x_max := 160.0
	if ship.global_position.x > x_max - 8.0:
		_cruise_sign = -1.0
	elif ship.global_position.x < x_min + 8.0:
		_cruise_sign = 1.0

	var z_err := _broadside_anchor_z - ship.global_position.z
	var desired_dir := Vector3(_cruise_sign, 0.0, clampf(z_err * 0.08, -0.45, 0.45)).normalized()
	# Boat forward is -basis.z.
	var desired_yaw := atan2(desired_dir.x, -desired_dir.z)
	var yaw_error := wrapf(desired_yaw - ship.rotation.y, -PI, PI)
	var yaw_rate := clampf(yaw_error * 1.8, -1.0, 1.0)
	var throttle := _cruise_sign * (0.85 if absf(yaw_error) < 0.5 else 0.3)
	# Reverse when sliding west while still nearly east-facing.
	if _cruise_sign < 0.0 and absf(wrapf(ship.rotation.y - PI * 0.5, -PI, PI)) < 0.6:
		throttle = -0.75
	_boat_motion.apply_ai_steer(delta, throttle, yaw_rate)
	_fire_check_cooldown -= delta
	if _fire_check_cooldown <= 0.0:
		_fire_check_cooldown = fire_check_interval
		_try_fire_weapons(_combat_target)


func _process_abandon(delta: float) -> void:
	if exit_marker and is_instance_valid(exit_marker):
		_boat_motion.steer_toward(delta, exit_marker.global_position)
		if ship.global_position.distance_to(exit_marker.global_position) <= abandon_close_distance:
			_despawn_ship()
	else:
		var away := -ship.global_transform.basis.z * 80.0
		_boat_motion.steer_toward(delta, ship.global_position + away)
		if _despawn_pending:
			return
		_despawn_pending = true
		get_tree().create_timer(8.0).timeout.connect(_despawn_ship)


func _enter_abandon() -> void:
	_state = State.ABANDON
	_combat_target = null


func _on_ship_abandon_started() -> void:
	_enter_abandon()


func _despawn_ship() -> void:
	if ship == null or not is_instance_valid(ship):
		return
	ship.visible = false
	ship.set_physics_process(false)
	ship.set_process(false)
	ship.queue_free()


func _resolve_patrol_points() -> void:
	_patrol_world_points = PackedVector3Array()

	if patrol_points.size() > 0:
		for point in patrol_points:
			_patrol_world_points.append(point)
		return

	if patrol_path == null or patrol_path.curve == null:
		return

	var curve := patrol_path.curve
	for i in curve.point_count:
		var local_point := curve.get_point_position(i)
		_patrol_world_points.append(patrol_path.to_global(local_point))


func _estimate_battery_line_z() -> float:
	var z_sum := 0.0
	var count := 0
	for node in get_tree().get_nodes_in_group("batteries"):
		if node is Node3D:
			z_sum += (node as Node3D).global_position.z
			count += 1
	if count == 0:
		return 115.0
	return z_sum / float(count)


func _find_best_combat_target() -> Node3D:
	var best: Node3D = null
	var best_distance := combat_range

	for group_name in [&"batteries", &"player"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not node is Node3D or not is_instance_valid(node):
				continue
			var node3d := node as Node3D
			var distance := ship.global_position.distance_to(node3d.global_position)
			if distance <= best_distance:
				best_distance = distance
				best = node3d

	return best


func _try_fire_weapons(target: Node3D) -> void:
	# Bias aim short of the bluff so the bay fills with near-miss splashes,
	# with enough scatter that some rounds still land among the guns.
	var aim_point := target.global_position
	aim_point.x += randf_range(-aim_scatter, aim_scatter)
	aim_point.y += randf_range(0.5, 4.0)
	aim_point.z += randf_range(-short_fall_bias * 0.35, short_fall_bias)

	for weapon in _weapon_stations:
		if not is_instance_valid(weapon):
			continue
		# Skip aim work while the piece is still loading.
		if weapon.get("reload_progress") != null and float(weapon.get("reload_progress")) < 1.0:
			continue
		var gun_aim := aim_point + Vector3(randf_range(-6.0, 6.0), randf_range(-1.0, 2.5), randf_range(-8.0, 10.0))
		if weapon.has_method("try_fire_at"):
			weapon.call("try_fire_at", gun_aim)
		elif weapon.has_method("aim_from_direction") and weapon.has_method("try_fire"):
			var dir := (gun_aim - (weapon as Node3D).global_position).normalized()
			weapon.call("aim_from_direction", dir)
			weapon.call("try_fire")


func _collect_weapon_stations(node: Node) -> void:
	if node is WeaponStation:
		_weapon_stations.append(node)
	for child in node.get_children():
		_collect_weapon_stations(child)
