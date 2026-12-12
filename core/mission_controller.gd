class_name MissionController
extends Node
## Tracks mission progress and emits victory / defeat when conditions are met.

signal victory()
signal defeat()

@export var mission: MissionResource

var _ships: Array[Node] = []
var _batteries: Array[Node] = []
var _abandoned_ships: Array[Node] = []
var _destroyed_batteries: Array[Node] = []
var _victory_emitted: bool = false
var _defeat_emitted: bool = false


func _ready() -> void:
	MissionBus.ship_abandoned.connect(notify_ship_abandoned)
	MissionBus.battery_destroyed.connect(notify_battery_destroyed)


func register_ship(ship: Node) -> void:
	if ship == null or ship in _ships:
		return

	_ships.append(ship)
	MissionBus.emit_ship_registered(ship)


func register_battery(battery: Node) -> void:
	if battery == null or battery in _batteries:
		return

	_batteries.append(battery)


func notify_ship_abandoned(ship: Node) -> void:
	if _victory_emitted or ship == null:
		return
	if ship not in _ships or ship in _abandoned_ships:
		return

	_abandoned_ships.append(ship)
	_check_victory()


func notify_battery_destroyed(battery: Node) -> void:
	if _defeat_emitted or battery == null:
		return
	if battery not in _batteries or battery in _destroyed_batteries:
		return

	_destroyed_batteries.append(battery)
	_check_defeat()


func get_registered_ship_count() -> int:
	return _ships.size()


func get_abandoned_ship_count() -> int:
	return _abandoned_ships.size()


func get_registered_battery_count() -> int:
	return _batteries.size()


func get_destroyed_battery_count() -> int:
	return _destroyed_batteries.size()


func has_victory() -> bool:
	return _victory_emitted


func has_defeat() -> bool:
	return _defeat_emitted


func _check_victory() -> void:
	if _victory_emitted or mission == null:
		return
	if _abandoned_ships.size() < mission.ships_to_abandon_for_win:
		return

	_emit_victory()


func _check_defeat() -> void:
	if _defeat_emitted or mission == null:
		return
	if not mission.defeat_when_all_batteries_destroyed:
		return
	if _batteries.is_empty():
		return
	if _destroyed_batteries.size() < _batteries.size():
		return

	_emit_defeat()


func _emit_victory() -> void:
	if _victory_emitted:
		return

	_victory_emitted = true
	MissionBus.emit_victory()
	victory.emit()


func _emit_defeat() -> void:
	if _defeat_emitted:
		return

	_defeat_emitted = true
	MissionBus.emit_defeat()
	defeat.emit()
