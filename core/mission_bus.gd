extends Node
## Global signals for mission-wide events (autoload: MissionBus).

signal ship_registered(ship: Node)
signal ship_abandoned(ship: Node)
signal battery_destroyed(battery: Node)
signal victory()
signal defeat()
signal order_issued(order_type: StringName, target: Node, position: Vector3)


func emit_ship_registered(ship: Node) -> void:
	ship_registered.emit(ship)


func emit_ship_abandoned(ship: Node) -> void:
	ship_abandoned.emit(ship)


func emit_battery_destroyed(battery: Node) -> void:
	battery_destroyed.emit(battery)


func emit_victory() -> void:
	victory.emit()


func emit_defeat() -> void:
	defeat.emit()


func emit_order_issued(order_type: StringName, target: Node, position: Vector3) -> void:
	order_issued.emit(order_type, target, position)
