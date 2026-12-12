class_name DebugPerfPanel
extends CanvasLayer
## F3 performance metrics + runtime toggles (trees, grass, ships, etc.).

const PANEL_WIDTH := 360.0

var _open: bool = false
var _was_mouse_captured: bool = true

var _root: Control
var _metrics: Label
var _chk_trees: CheckButton
var _chk_grass: CheckButton
var _chk_rocks: CheckButton
var _chk_marsh: CheckButton
var _chk_ships: CheckButton
var _chk_minimap: CheckButton
var _chk_shadows: CheckButton
var _viewer_spin: SpinBox

var _fps_acc: float = 0.0
var _fps_frames: int = 0
var _fps_avg: float = 0.0
var _frame_ms_acc: float = 0.0


func _ready() -> void:
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false
	set_process(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug_perf"):
		_set_open(not _open)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_fps_frames += 1
	_fps_acc += delta
	_frame_ms_acc += delta * 1000.0
	if _fps_acc >= 0.5:
		_fps_avg = float(_fps_frames) / _fps_acc
		var avg_ms := _frame_ms_acc / float(_fps_frames)
		_fps_frames = 0
		_fps_acc = 0.0
		_frame_ms_acc = 0.0
		if _open:
			_refresh_metrics(avg_ms)


func _set_open(on: bool) -> void:
	_open = on
	_root.visible = on
	if on:
		_was_mouse_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_sync_checks_from_world()
		_refresh_metrics(1000.0 / maxf(_fps_avg, 1.0))
	else:
		if _was_mouse_captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_set_open(false)
	)
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(24, 72)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 580)
	_root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "Performance / Debug  (F3)"
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	_metrics = Label.new()
	_metrics.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_metrics.add_theme_font_size_override("font_size", 13)
	_metrics.text = "…"
	vbox.add_child(_metrics)

	vbox.add_child(HSeparator.new())

	var opt_label := Label.new()
	opt_label.text = "Visibility"
	opt_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(opt_label)

	_chk_trees = _add_check(vbox, "Trees", true, _on_trees_toggled)
	_chk_grass = _add_check(vbox, "Grass", true, _on_grass_toggled)
	_chk_rocks = _add_check(vbox, "Rocks", true, _on_rocks_toggled)
	_chk_marsh = _add_check(vbox, "Marsh", true, _on_marsh_toggled)
	_chk_ships = _add_check(vbox, "Ships", true, _on_ships_toggled)
	_chk_minimap = _add_check(vbox, "Minimap", true, _on_minimap_toggled)
	_chk_shadows = _add_check(vbox, "Sun shadows", true, _on_shadows_toggled)

	vbox.add_child(HSeparator.new())

	var dens := Label.new()
	dens.text = "Add density"
	dens.add_theme_font_size_override("font_size", 15)
	vbox.add_child(dens)

	var row_trees := HBoxContainer.new()
	vbox.add_child(row_trees)
	_add_button(row_trees, "+25 trees", func() -> void: _decor_call("add_trees", 25))
	_add_button(row_trees, "+50 trees", func() -> void: _decor_call("add_trees", 50))

	var row_grass := HBoxContainer.new()
	vbox.add_child(row_grass)
	_add_button(row_grass, "+1k grass", func() -> void: _decor_call("add_grass", 1000))
	_add_button(row_grass, "+3k grass", func() -> void: _decor_call("add_grass", 3000))

	vbox.add_child(HSeparator.new())

	var view_row := HBoxContainer.new()
	vbox.add_child(view_row)
	var view_lbl := Label.new()
	view_lbl.text = "Voxel view dist"
	view_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_row.add_child(view_lbl)
	_viewer_spin = SpinBox.new()
	_viewer_spin.min_value = 64
	_viewer_spin.max_value = 512
	_viewer_spin.step = 32
	_viewer_spin.value = 256
	_viewer_spin.value_changed.connect(_on_viewer_distance)
	view_row.add_child(_viewer_spin)

	var hint := Label.new()
	hint.text = "F3 close · Esc quit · click dim to close"
	hint.modulate = Color(0.75, 0.75, 0.7)
	hint.add_theme_font_size_override("font_size", 11)
	vbox.add_child(hint)

	vbox.add_child(HSeparator.new())

	var quit_btn := Button.new()
	quit_btn.text = "Quit game"
	quit_btn.custom_minimum_size = Vector2(0, 36)
	quit_btn.pressed.connect(_on_quit_pressed)
	vbox.add_child(quit_btn)


func _on_quit_pressed() -> void:
	var main := get_tree().current_scene
	if main and main.has_method("request_clean_quit"):
		main.call("request_clean_quit")
	else:
		get_tree().quit()


func _add_check(parent: Node, text: String, on: bool, cb: Callable) -> CheckButton:
	var chk := CheckButton.new()
	chk.text = text
	chk.button_pressed = on
	chk.toggled.connect(cb)
	parent.add_child(chk)
	return chk


func _add_button(parent: Node, text: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(cb)
	parent.add_child(btn)


func _refresh_metrics(frame_ms: float) -> void:
	var mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	var ships := get_tree().get_nodes_in_group("ships").size()
	var guns := get_tree().get_nodes_in_group("batteries").size()
	var decor := _get_decor()
	var dstats := {}
	if decor and decor.has_method("get_debug_stats"):
		dstats = decor.call("get_debug_stats")

	var lines: PackedStringArray = []
	lines.append("FPS  %.1f   frame  %.1f ms" % [_fps_avg, frame_ms])
	lines.append("Time  %.1f s   mem  %.0f MB" % [Time.get_ticks_msec() * 0.001, mem_mb])
	lines.append("Ships  %d   guns  %d" % [ships, guns])
	if not dstats.is_empty():
		lines.append(
			"Trees  %d   grass  %d" % [int(dstats.get("trees", 0)), int(dstats.get("grass", 0))]
		)
		lines.append(
			"Rocks  %d   marsh  %d" % [int(dstats.get("rocks", 0)), int(dstats.get("marsh", 0))]
		)
		if bool(dstats.get("busy", false)):
			lines.append("Decor spawning…")
	var vp := get_viewport()
	if vp:
		lines.append("Draw calls ~ use profiler for GPU detail")
	_metrics.text = "\n".join(lines)


func _sync_checks_from_world() -> void:
	var decor := _get_decor()
	if decor and decor.has_method("get_debug_stats"):
		var s: Dictionary = decor.call("get_debug_stats")
		_chk_trees.set_pressed_no_signal(bool(s.get("trees_visible", true)))
		_chk_grass.set_pressed_no_signal(bool(s.get("grass_visible", true)))
		_chk_rocks.set_pressed_no_signal(bool(s.get("rocks_visible", true)))
		_chk_marsh.set_pressed_no_signal(bool(s.get("marsh_visible", true)))
	var ships := get_tree().get_nodes_in_group("ships")
	if not ships.is_empty() and ships[0] is Node3D:
		_chk_ships.set_pressed_no_signal((ships[0] as Node3D).visible)
	var mini := _find_minimap()
	if mini:
		_chk_minimap.set_pressed_no_signal(mini.visible)
	var sun := _find_sun()
	if sun:
		_chk_shadows.set_pressed_no_signal(sun.shadow_enabled)
	var viewer := _find_voxel_viewer()
	if viewer and "view_distance" in viewer:
		_viewer_spin.set_value_no_signal(float(viewer.get("view_distance")))


func _get_decor() -> Node:
	return get_tree().get_first_node_in_group("shore_decor")


func _decor_call(method: String, arg: Variant = null) -> void:
	var decor := _get_decor()
	if decor == null:
		return
	if arg == null:
		decor.call(method)
	else:
		decor.call(method, arg)


func _on_trees_toggled(on: bool) -> void:
	_decor_call("set_trees_visible", on)


func _on_grass_toggled(on: bool) -> void:
	_decor_call("set_grass_visible", on)


func _on_rocks_toggled(on: bool) -> void:
	_decor_call("set_rocks_visible", on)


func _on_marsh_toggled(on: bool) -> void:
	_decor_call("set_marsh_visible", on)


func _on_ships_toggled(on: bool) -> void:
	for n in get_tree().get_nodes_in_group("ships"):
		if n is Node3D:
			(n as Node3D).visible = on
			(n as Node3D).set_process(on)
			(n as Node3D).set_physics_process(on)


func _on_minimap_toggled(on: bool) -> void:
	var mini := _find_minimap()
	if mini:
		mini.visible = on


func _on_shadows_toggled(on: bool) -> void:
	var sun := _find_sun()
	if sun:
		sun.shadow_enabled = on


func _on_viewer_distance(value: float) -> void:
	var viewer := _find_voxel_viewer()
	if viewer and "view_distance" in viewer:
		viewer.set("view_distance", int(value))
	var shore := get_tree().get_first_node_in_group("diggable_shore")
	if shore and shore.has_method("get_terrain"):
		var terrain: Node = shore.call("get_terrain")
		if terrain and "max_view_distance" in terrain:
			terrain.set("max_view_distance", int(value))


func _find_minimap() -> Control:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		var m := hud.find_child("Minimap", true, false)
		if m is Control:
			return m as Control
	return get_tree().current_scene.find_child("Minimap", true, false) as Control


func _find_sun() -> DirectionalLight3D:
	var n := get_tree().current_scene.find_child("Sun", true, false)
	return n as DirectionalLight3D


func _find_voxel_viewer() -> Node:
	return get_tree().current_scene.find_child("VoxelViewer", true, false)
