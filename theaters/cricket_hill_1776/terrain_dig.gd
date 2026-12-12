class_name TerrainDig
extends Node
## Thin bridge from combat → Voxel Tools dig API.

@export var terrain_path: NodePath = NodePath("../VoxelShore")
@export var cannon_radius: float = 3.2
@export var musket_radius: float = 0.45
@export var min_damage_for_dig: float = 5.0

var _terrain: Node
var _tool: VoxelTool


func _ready() -> void:
	add_to_group("terrain_dig")
	call_deferred("_resolve_terrain")


func _resolve_terrain() -> void:
	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("TerrainDig: VoxelShore not found at %s" % str(terrain_path))
		return
	if _terrain.has_method("get_voxel_tool"):
		_tool = _terrain.call("get_voxel_tool") as VoxelTool
	else:
		push_warning("TerrainDig: terrain has no get_voxel_tool()")


func dig_at(world_position: Vector3, damage: float) -> void:
	if _tool == null or _terrain == null:
		_resolve_terrain()
	if _tool == null or _terrain == null:
		return
	if damage < min_damage_for_dig:
		return

	var radius := musket_radius
	if damage >= 30.0:
		radius = cannon_radius
	elif damage >= 15.0:
		radius = lerpf(musket_radius, cannon_radius, 0.45)

	var local_pos := (_terrain as Node3D).to_local(world_position)
	_tool.mode = VoxelTool.MODE_REMOVE
	_tool.do_sphere(local_pos, radius)
