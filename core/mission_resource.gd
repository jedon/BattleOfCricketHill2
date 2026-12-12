class_name MissionResource
extends Resource
## Mission configuration for victory and defeat conditions.

@export var mission_id: StringName = &""
@export var display_name: String = ""
@export var ships_to_abandon_for_win: int = 1
@export var defeat_when_all_batteries_destroyed: bool = true
