extends Node
## Global signals for mission-wide events (autoload: MissionBus).

signal ship_registered(ship: Node)
signal ship_abandoned(ship: Node)
signal battery_destroyed(battery: Node)
signal victory()
signal defeat()
signal order_issued(order_type: StringName, target: Node, position: Vector3)
