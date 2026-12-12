class_name Damageable
extends Node
## Hull integrity component. Emits when damaged or destroyed.

signal damaged(amount: float, remaining: float)
signal destroyed()

@export var max_hull: float = 100.0:
	set(value):
		max_hull = maxf(value, 0.0)
		current_hull = minf(current_hull, max_hull)

@export var current_hull: float = 100.0:
	set(value):
		current_hull = clampf(value, 0.0, max_hull)

var _is_destroyed: bool = false


func _ready() -> void:
	current_hull = clampf(current_hull, 0.0, max_hull)
	if current_hull <= 0.0:
		_mark_destroyed()


func apply_damage(amount: float, _source: Node = null) -> void:
	if _is_destroyed or amount <= 0.0:
		return

	var applied := minf(amount, current_hull)
	current_hull -= applied
	damaged.emit(applied, current_hull)

	if current_hull <= 0.0:
		_mark_destroyed()


func is_destroyed() -> bool:
	return _is_destroyed


func _mark_destroyed() -> void:
	if _is_destroyed:
		return

	current_hull = 0.0
	_is_destroyed = true
	destroyed.emit()
