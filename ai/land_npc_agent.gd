class_name LandNpcAgent
extends Node
## Militia AI: engage ships with musket fire; obey focus_fire orders from MissionBus.

@export var fire_interval: float = 3.5
@export var combat_range: float = 120.0
@export var aim_height_offset: float = 2.0
@export var fake_hull_damage: float = 2.0
@export var fake_morale_damage: float = 4.0

var _militia: CharacterBody3D
var _focus_target: Node3D
var _fire_timer: float = 0.0
var _weapon_station: Node


func _ready() -> void:
	_militia = get_parent() as CharacterBody3D
	if _militia == null:
		push_warning("LandNpcAgent expects a CharacterBody3D parent.")
		set_process(false)
		return

	MissionBus.order_issued.connect(_on_order_issued)
	_weapon_station = _find_weapon_station(_militia)
	_fire_timer = randf_range(0.0, fire_interval)


func _physics_process(delta: float) -> void:
	var target := _pick_target()
	if target == null:
		return

	_aim_at(target, delta)

	_fire_timer -= delta
	if _fire_timer > 0.0:
		return

	_fire_timer = fire_interval
	_fire_at(target)


func _on_order_issued(order_type: StringName, target: Node, _position: Vector3) -> void:
	if order_type != &"focus_fire":
		return
	if target is Node3D and is_instance_valid(target):
		_focus_target = target as Node3D


func _pick_target() -> Node3D:
	if _focus_target and is_instance_valid(_focus_target) and _in_range(_focus_target):
		return _focus_target

	var best: Node3D = null
	var best_distance := combat_range
	for node in get_tree().get_nodes_in_group("ships"):
		if not node is Node3D or not is_instance_valid(node):
			continue
		if node is ShipRoot and (node as ShipRoot).is_abandoned():
			continue
		var ship := node as Node3D
		var distance := _militia.global_position.distance_to(ship.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = ship

	return best


func _in_range(target: Node3D) -> bool:
	return _militia.global_position.distance_to(target.global_position) <= combat_range


func _aim_at(target: Node3D, delta: float) -> void:
	var aim_point := target.global_position
	aim_point.y += aim_height_offset
	var origin := _militia.global_position
	origin.y += aim_height_offset
	var direction := (aim_point - origin).normalized()
	if direction.is_zero_approx():
		return

	var target_basis := Basis.looking_at(direction, Vector3.UP)
	_militia.global_basis = _militia.global_basis.slerp(target_basis, minf(1.0, delta * 4.0))


func _fire_at(target: Node3D) -> void:
	if _weapon_station and is_instance_valid(_weapon_station):
		if _weapon_station.has_method("try_fire_at"):
			_weapon_station.call("try_fire_at", target.global_position)
			return
		if _weapon_station.has_method("aim_from_direction") and _weapon_station.has_method("try_fire"):
			var dir := (target.global_position - (_weapon_station as Node3D).global_position).normalized()
			_weapon_station.call("aim_from_direction", dir)
			_weapon_station.call("try_fire")
			return

	_fire_fake_musket_shot(target)


func _fire_fake_musket_shot(target: Node3D) -> void:
	var ship := _resolve_ship_root(target)
	if ship == null:
		return

	var damageable := ship.get_node_or_null("Damageable")
	var morale := ship.get_node_or_null("MoraleComponent")

	if damageable and damageable.has_method("apply_damage"):
		damageable.apply_damage(fake_hull_damage)
	if morale and morale.has_method("apply_delta"):
		morale.apply_delta(-fake_morale_damage)


func _resolve_ship_root(target: Node3D) -> ShipRoot:
	if target is ShipRoot:
		return target as ShipRoot
	var current: Node = target
	while current:
		if current is ShipRoot:
			return current as ShipRoot
		current = current.get_parent()
	return null


func _find_weapon_station(node: Node) -> Node:
	if node is WeaponStation:
		return node
	for child in node.get_children():
		var found := _find_weapon_station(child)
		if found:
			return found
	return null
