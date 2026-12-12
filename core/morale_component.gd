class_name MoraleComponent
extends Node
## Morale tracker for abandon / rout behavior.

signal morale_changed(value: float)
signal broken()

@export var max_morale: float = 100.0:
	set(value):
		max_morale = maxf(value, 0.0)
		current_morale = minf(current_morale, max_morale)
		_check_break_threshold()

@export var current_morale: float = 100.0:
	set(value):
		current_morale = clampf(value, 0.0, max_morale)
		_check_break_threshold()

@export var break_threshold: float = 25.0

var _is_broken: bool = false


func _ready() -> void:
	current_morale = clampf(current_morale, 0.0, max_morale)
	_check_break_threshold()


func apply_delta(amount: float) -> void:
	if amount == 0.0:
		return

	current_morale = clampf(current_morale + amount, 0.0, max_morale)
	morale_changed.emit(current_morale)
	_check_break_threshold()


func is_broken() -> bool:
	return _is_broken


func reset_morale() -> void:
	_is_broken = false
	current_morale = max_morale
	morale_changed.emit(current_morale)


func reset_to_max() -> void:
	reset_morale()


func _check_break_threshold() -> void:
	if _is_broken or current_morale > break_threshold:
		return

	_is_broken = true
	broken.emit()
