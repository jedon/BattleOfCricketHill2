class_name DiggableShore
extends Node3D
## Builds editable coastal VoxelTerrain (constant LOD — no seam gaps) + dig + decor.


@export var max_view_distance: int = 128

var _terrain: VoxelTerrain
var _configured: bool = false


func _enter_tree() -> void:
	setup_shore()


func _ready() -> void:
	setup_shore()


func setup_shore() -> void:
	if _configured:
		return
	_configured = true
	add_to_group("diggable_shore")
	# Main-thread DEM load before worker threads call height_at/sdf_at.
	CricketHillLandscape.uses_dem()
	_terrain = _ensure_terrain()
	_configure_terrain(_terrain)
	# Configure BEFORE entering the tree so streaming doesn't race an empty volume.
	if _terrain.get_parent() == null:
		add_child(_terrain)
	_ensure_dig(_terrain)
	# Decor is heavy (Tree3D) — start after the splash / first frame.
	call_deferred("_ensure_decor")


func get_terrain() -> VoxelTerrain:
	if not _configured:
		setup_shore()
	return _terrain


## Stop streaming/meshing before process exit (avoids long hangs on quit).
func prepare_shutdown() -> void:
	if _terrain == null:
		return
	_terrain.automatic_loading_enabled = false
	_terrain.generate_collisions = false
	if "max_view_distance" in _terrain:
		_terrain.max_view_distance = 0
	_terrain.set_process(false)
	_terrain.set_physics_process(false)


## Drop the terrain node once viewers are gone. Call after prepare_shutdown + a frame.
func free_terrain() -> void:
	if _terrain == null:
		return
	var t := _terrain
	_terrain = null
	if is_instance_valid(t):
		if t.get_parent():
			t.get_parent().remove_child(t)
		# Immediate free so streaming threads join before SceneTree.quit().
		t.free()


func _ensure_terrain() -> VoxelTerrain:
	# Drop any legacy LOD terrain that caused seam gaps.
	var legacy := get_node_or_null("VoxelShore")
	if legacy != null and not (legacy is VoxelTerrain):
		legacy.free()
		legacy = null
	if legacy is VoxelTerrain:
		var existing := legacy as VoxelTerrain
		if not existing.is_in_group("voxel_terrain"):
			existing.add_to_group("voxel_terrain")
		return existing

	var terrain := VoxelTerrain.new()
	terrain.name = "VoxelShore"
	terrain.add_to_group("voxel_terrain")
	return terrain


func _configure_terrain(terrain: VoxelTerrain) -> void:
	terrain.generator = CricketHillGenerator.new()
	terrain.mesher = VoxelMesherTransvoxel.new()

	var shader := load("res://theaters/cricket_hill_1776/shore_terrain.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("uv_scale", 0.65)
	mat.set_shader_parameter("top_sharpness", 0.10)
	mat.set_shader_parameter("sand_height_start", -0.2)
	mat.set_shader_parameter("sand_height_end", 1.6)
	mat.set_shader_parameter("grass_color_a", Color(0.22, 0.40, 0.12))
	mat.set_shader_parameter("grass_color_b", Color(0.42, 0.58, 0.18))
	mat.set_shader_parameter("dirt_color_a", Color(0.30, 0.20, 0.12))
	mat.set_shader_parameter("dirt_color_b", Color(0.52, 0.36, 0.20))
	mat.set_shader_parameter("sand_color_a", Color(0.50, 0.44, 0.28))
	mat.set_shader_parameter("sand_color_b", Color(0.68, 0.58, 0.38))
	mat.set_shader_parameter("texture_strength", 1.0)
	terrain.material_override = mat

	# Bounds first, then view distance — both snapped to block size internally.
	terrain.bounds = _dem_or_default_bounds()
	if "mesh_block_size" in terrain:
		terrain.mesh_block_size = 32
	terrain.max_view_distance = max_view_distance
	terrain.generate_collisions = true
	terrain.collision_layer = 1
	terrain.collision_mask = 0


func _dem_or_default_bounds() -> AABB:
	# Must fully contain the player viewer sphere (view_distance + mesh neighbor
	# padding). Too-tight bounds caused process_meshing has_block asserts when
	# Transvoxel padded into unloaded edge blocks.
	if CricketHillLandscape.uses_dem():
		# Multiples of 32; covers NE bluff + channel with ~256m look distance.
		return AABB(Vector3(-384, -64, -384), Vector3(1024, 160, 1152))
	return AABB(Vector3(-192, -32, -192), Vector3(384, 96, 448))


func _ensure_dig(terrain: VoxelTerrain) -> void:
	var dig := get_node_or_null("TerrainDig") as TerrainDig
	if dig == null:
		dig = TerrainDig.new()
		dig.name = "TerrainDig"
		add_child(dig)
	dig.terrain_path = dig.get_path_to(terrain)
	if dig.has_method("_resolve_terrain"):
		dig._resolve_terrain()


func _ensure_decor() -> void:
	if get_node_or_null("ShoreDecor") != null:
		return
	var decor := ShoreDecor.new()
	decor.name = "ShoreDecor"
	add_child(decor)
