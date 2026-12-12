class_name CameraDirector
extends Node
## Swaps active camera profiles and drives the order-mode orbit camera.

@export var fps_camera: Camera3D
@export var order_camera: Camera3D
@export var order_orbit_target: Node3D
@export var order_orbit_distance: float = 25.0
@export var order_orbit_height: float = 12.0
@export var order_mouse_sensitivity: float = 0.003
@export var order_pitch_min: float = -0.25
@export var order_pitch_max: float = 0.65

var _order_yaw: float = 0.0
var _order_pitch: float = 0.35
var _active_mode: RoleSwitcher.Mode = RoleSwitcher.Mode.MUSKET


func _ready() -> void:
	var role_switcher := _get_role_switcher()
	if role_switcher:
		if not role_switcher.mode_changed.is_connected(_on_mode_changed):
			role_switcher.mode_changed.connect(_on_mode_changed)
		apply_mode(role_switcher.current_mode)
	else:
		apply_mode(RoleSwitcher.Mode.MUSKET)


func _unhandled_input(event: InputEvent) -> void:
	if _active_mode != RoleSwitcher.Mode.ORDER:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_order_yaw -= motion.relative.x * order_mouse_sensitivity
		_order_pitch -= motion.relative.y * order_mouse_sensitivity
		_order_pitch = clampf(_order_pitch, order_pitch_min, order_pitch_max)
		_update_order_camera()


func apply_mode(mode: RoleSwitcher.Mode) -> void:
	_active_mode = mode
	if not fps_camera or not order_camera:
		return

	match mode:
		RoleSwitcher.Mode.MUSKET, RoleSwitcher.Mode.CANNON:
			fps_camera.current = true
			order_camera.current = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		RoleSwitcher.Mode.ORDER:
			fps_camera.current = false
			order_camera.current = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_update_order_camera()


func _on_mode_changed(mode: RoleSwitcher.Mode) -> void:
	apply_mode(mode)


func _get_role_switcher() -> RoleSwitcher:
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("RoleSwitcher") as RoleSwitcher


func _update_order_camera() -> void:
	if order_camera == null or order_orbit_target == null:
		return

	var target_pos := order_orbit_target.global_position
	var horizontal := Vector3(sin(_order_yaw), 0.0, cos(_order_yaw))
	var offset := horizontal * cos(_order_pitch) * order_orbit_distance
	offset.y = sin(_order_pitch) * order_orbit_distance + order_orbit_height

	order_camera.global_position = target_pos + offset
	order_camera.look_at(target_pos, Vector3.UP)
