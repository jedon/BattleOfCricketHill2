class_name HitZone
extends Area3D
## Volumetric hit region on a ship. Routes projectile damage and morale to parent components.

enum ZoneType { HULL, RIGGING, CREW }

@export var zone_type: ZoneType = ZoneType.HULL:
	set(value):
		zone_type = value
		_apply_zone_defaults()

@export var damage_multiplier: float = 1.0
@export var morale_on_hit: float = 0.0

var _damageable: Damageable
var _morale: MoraleComponent


func _ready() -> void:
	collision_layer = 16
	collision_mask = 8
	monitorable = true
	_apply_zone_defaults()
	_cache_ancestors()
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _apply_zone_defaults() -> void:
	match zone_type:
		ZoneType.HULL:
			damage_multiplier = 1.0
			morale_on_hit = 0.0
		ZoneType.RIGGING:
			damage_multiplier = 0.5
			morale_on_hit = 8.0
		ZoneType.CREW:
			damage_multiplier = 0.25
			morale_on_hit = 15.0


func _cache_ancestors() -> void:
	_damageable = _find_damageable()
	_morale = _find_morale()


func _find_damageable() -> Damageable:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor is Damageable:
			return ancestor as Damageable
		for child in ancestor.get_children():
			if child is Damageable:
				return child as Damageable
		ancestor = ancestor.get_parent()
	return null


func _find_morale() -> MoraleComponent:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor is MoraleComponent:
			return ancestor as MoraleComponent
		for child in ancestor.get_children():
			if child is MoraleComponent:
				return child as MoraleComponent
		ancestor = ancestor.get_parent()
	return null


func apply_hit(damage: float, morale: float, source: Node = null) -> void:
	if _damageable == null and _morale == null:
		_cache_ancestors()

	var effective_damage := damage * damage_multiplier
	var effective_morale := morale + morale_on_hit

	if _damageable != null and effective_damage > 0.0:
		_damageable.apply_damage(effective_damage, source)

	if _morale != null and effective_morale > 0.0:
		_morale.apply_delta(-effective_morale)


func _on_area_entered(area: Area3D) -> void:
	_try_apply_projectile_hit(area)


func _on_body_entered(body: Node3D) -> void:
	_try_apply_projectile_hit(body)


func _try_apply_projectile_hit(collider: Node) -> void:
	if collider is Projectile:
		var projectile := collider as Projectile
		projectile.resolve_hit(self)
