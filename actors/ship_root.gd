class_name ShipRoot
extends CharacterBody3D
## British AI ship root: motion, damage, morale, hit zones, and abandon lifecycle.

const _SAIL_FIT := preload("res://actors/ship_sail_fit.gd")

signal abandon_started

var _abandoned: bool = false

@onready var _boat_motion: BoatMotion = $BoatMotion
@onready var _damageable: Damageable = $Damageable
@onready var _morale: MoraleComponent = $MoraleComponent


func _ready() -> void:
	add_to_group("ships")
	MissionBus.emit_ship_registered(self)

	if _damageable:
		_damageable.destroyed.connect(_on_destroyed)
	if _morale:
		_morale.broken.connect(_on_morale_broken)

	var visuals := get_node_or_null("Visuals") as Node3D
	# Skip sail fitting on procedural box fleets (no paired OBJ sails).
	if visuals and visuals.get_node_or_null("SailsMesh") and visuals.get_node_or_null("HullMesh"):
		_SAIL_FIT.new().fit(visuals)


func is_abandoned() -> bool:
	return _abandoned


func abandon() -> void:
	if _abandoned:
		return
	_abandoned = true
	abandon_started.emit()
	MissionBus.emit_ship_abandoned(self)
	_disable_weapons()


func receive_hit(zone_type: int, hull_damage: float, morale_damage: float = 0.0) -> void:
	if _abandoned:
		return
	if _damageable and hull_damage > 0.0 and _damageable.has_method("apply_damage"):
		_damageable.apply_damage(hull_damage)
	if _morale and morale_damage > 0.0:
		_morale.apply_delta(-morale_damage)


func get_boat_motion() -> BoatMotion:
	return _boat_motion


func _on_destroyed() -> void:
	abandon()


func _on_morale_broken() -> void:
	abandon()


func _disable_weapons() -> void:
	_disable_weapons_recursive(self)


func _disable_weapons_recursive(node: Node) -> void:
	if node is WeaponStation:
		if node.has_method("set_enabled"):
			node.set_enabled(false)
		node.set_process(false)
	for child in node.get_children():
		_disable_weapons_recursive(child)
