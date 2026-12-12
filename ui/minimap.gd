class_name Minimap
extends Control
## Bottom-right tactical minimap: land/water + player, cannons, ships.

@export var view_meters: float = 420.0 ## Half-extent around the player (readable tactical scale)
@export var map_resolution: int = 96
@export var land_threshold: float = 0.4
@export var border_color := Color(0.12, 0.1, 0.07, 0.95)
@export var water_color := Color(0.16, 0.30, 0.40, 0.92)
@export var land_color := Color(0.30, 0.40, 0.20, 0.92)
@export var player_color := Color(0.95, 0.92, 0.55, 1.0)
@export var battery_color := Color(1.0, 0.55, 0.12, 1.0)
@export var battery_outline := Color(0.05, 0.03, 0.0, 1.0)
@export var ship_color := Color(0.9, 0.2, 0.18, 1.0)

var _bg: ImageTexture
var _cache_built: bool = false
var _center := Vector2(110.0, 100.0) ## world XZ; updated from player
var _rebuild_cooldown: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true
	custom_minimum_size = Vector2(220, 220)
	# Anchors alone can leave size at 0 until the next layout pass; force it.
	size = Vector2(220, 220)
	call_deferred("_ensure_layout")


func _ensure_layout() -> void:
	if size.x < 32.0 or size.y < 32.0:
		size = Vector2(220, 220)
	_rebuild_background()


func _process(delta: float) -> void:
	_rebuild_cooldown = maxf(_rebuild_cooldown - delta, 0.0)
	var player := _find_player()
	if player:
		var nx := player.global_position.x
		var nz := player.global_position.z
		if absf(nx - _center.x) > 35.0 or absf(nz - _center.y) > 35.0:
			_center = Vector2(nx, nz)
			if _rebuild_cooldown <= 0.0:
				_rebuild_cooldown = 0.35
				_rebuild_background()
	queue_redraw()


func _rebuild_background() -> void:
	var half := view_meters
	var img := Image.create(map_resolution, map_resolution, false, Image.FORMAT_RGBA8)
	for iy in map_resolution:
		var v := (float(iy) + 0.5) / float(map_resolution)
		var wz := _center.y + (1.0 - v) * half * 2.0 - half # top = north (+Z)
		for ix in map_resolution:
			var u := (float(ix) + 0.5) / float(map_resolution)
			var wx := _center.x + u * half * 2.0 - half
			var h := CricketHillLandscape.height_at(wx, wz)
			img.set_pixel(ix, iy, land_color if h > land_threshold else water_color)
	_bg = ImageTexture.create_from_image(img)
	_cache_built = true
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if _cache_built and _bg != null:
		draw_texture_rect(_bg, r, false)
	else:
		draw_rect(r, water_color)

	draw_rect(r, border_color, false, 2.5)

	draw_string(
		ThemeDB.fallback_font,
		Vector2(size.x * 0.5 - 5.0, 14.0),
		"N",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		12,
		Color(0.92, 0.9, 0.82, 0.9)
	)

	var tree := get_tree()
	if tree == null:
		return

	# Cannons first (large, high-contrast) so they read above ships.
	for node in tree.get_nodes_in_group("batteries"):
		if node is Node3D:
			_draw_cannon_marker(node as Node3D)
	for node in tree.get_nodes_in_group("shore_cannons"):
		if node is Node3D and not (node as Node3D).is_in_group("batteries"):
			_draw_cannon_marker(node as Node3D)

	for node in tree.get_nodes_in_group("ships"):
		if node is Node3D:
			_draw_marker_circle(node as Node3D, ship_color, 4.0)

	for node in tree.get_nodes_in_group("player"):
		if node is Node3D:
			_draw_player(node as Node3D)

	_draw_legend()


func _world_to_map(wx: float, wz: float) -> Vector2:
	var half := view_meters
	var u := (wx - (_center.x - half)) / (half * 2.0)
	var v := 1.0 - (wz - (_center.y - half)) / (half * 2.0)
	return Vector2(u * size.x, v * size.y)


func _clamp_to_edge(p: Vector2) -> Vector2:
	var m := 8.0
	return Vector2(clampf(p.x, m, size.x - m), clampf(p.y, m, size.y - m))


func _draw_marker_circle(node: Node3D, color: Color, radius: float) -> void:
	var p := _clamp_to_edge(_world_to_map(node.global_position.x, node.global_position.z))
	draw_circle(p, radius + 1.2, Color(0, 0, 0, 0.85))
	draw_circle(p, radius, color)


func _draw_cannon_marker(node: Node3D) -> void:
	var p := _clamp_to_edge(_world_to_map(node.global_position.x, node.global_position.z))
	# Diamond with dark outline — distinct from player wedge / ship dots.
	var s := 7.0
	var diamond := PackedVector2Array([
		p + Vector2(0.0, -s),
		p + Vector2(s, 0.0),
		p + Vector2(0.0, s),
		p + Vector2(-s, 0.0),
	])
	var outline := PackedVector2Array([
		p + Vector2(0.0, -s - 2.0),
		p + Vector2(s + 2.0, 0.0),
		p + Vector2(0.0, s + 2.0),
		p + Vector2(-s - 2.0, 0.0),
	])
	draw_colored_polygon(outline, battery_outline)
	draw_colored_polygon(diamond, battery_color)
	# Barrel tick pointing north-ish (gun facing +Z).
	draw_line(p, p + Vector2(0.0, -10.0), battery_outline, 2.0)


func _draw_player(node: Node3D) -> void:
	var p := _clamp_to_edge(_world_to_map(node.global_position.x, node.global_position.z))
	var yaw := node.global_rotation.y
	var basis_fwd := -node.global_transform.basis.z
	var forward := Vector2(basis_fwd.x, -basis_fwd.z)
	if forward.length_squared() < 0.0001:
		forward = Vector2(-sin(yaw), cos(yaw))
	else:
		forward = forward.normalized()
	var tip := p + forward * 9.0
	var left := p + forward.rotated(2.4) * 6.0
	var right := p + forward.rotated(-2.4) * 6.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(0, 0, 0, 0.75))
	draw_colored_polygon(
		PackedVector2Array([
			p + forward * 7.5,
			p + forward.rotated(2.4) * 4.5,
			p + forward.rotated(-2.4) * 4.5,
		]),
		player_color
	)


func _draw_legend() -> void:
	var font := ThemeDB.fallback_font
	var y := size.y - 34.0
	draw_rect(Rect2(6.0, y - 4.0, 108.0, 32.0), Color(0, 0, 0, 0.45))
	# Cannon diamond
	var c := Vector2(16.0, y + 6.0)
	draw_colored_polygon(
		PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]),
		battery_color
	)
	draw_string(font, Vector2(26.0, y + 10.0), "Guns", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.95, 0.85))
	draw_circle(Vector2(16.0, y + 22.0), 3.5, ship_color)
	draw_string(font, Vector2(26.0, y + 26.0), "Ships", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.95, 0.85))


func _find_player() -> Node3D:
	var tree := get_tree()
	if tree == null:
		return null
	var nodes := tree.get_nodes_in_group("player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node3D
