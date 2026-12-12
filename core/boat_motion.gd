class_name BoatMotion
extends Node
## Arcade boat locomotion for CharacterBody3D (player helm or AI patrol).
## Forward is -transform.basis.z; attach as a child of the boat body or set `body`.

@export var body: CharacterBody3D
@export var visual: Node3D

@export var max_speed: float = 15.0
@export var acceleration: float = 2.0
@export var deceleration: float = 1.5
@export var max_turn_speed: float = 2.0
@export var min_turn_speed: float = 0.3
@export var bob_amount: float = 0.2
@export var bob_speed: float = 1.2

var current_speed: float = 0.0

var _bob_time: float = 0.0


func _ready() -> void:
	if body == null:
		body = get_parent() as CharacterBody3D


func apply_player_input(delta: float, move_axis: float, turn_axis: float) -> void:
	_update_speed(delta, move_axis)
	_apply_yaw(delta, turn_axis)
	_apply_motion(delta)


func apply_ai_steer(delta: float, desired_forward: float, desired_yaw_rate: float) -> void:
	_update_speed(delta, desired_forward)
	_apply_yaw(delta, desired_yaw_rate)
	_apply_motion(delta)


## Steer toward a world-space point (used by ShipAgent patrol / combat / abandon).
func steer_toward(delta: float, world_point: Vector3) -> void:
	if body == null:
		return

	var to_target := world_point - body.global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance < 0.01:
		apply_ai_steer(delta, 0.0, 0.0)
		return

	var desired_dir := to_target / distance
	var forward := -body.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	else:
		forward = forward.normalized()

	var cross_y := forward.x * desired_dir.z - forward.z * desired_dir.x
	var dot := clampf(forward.dot(desired_dir), -1.0, 1.0)
	var yaw_error := atan2(cross_y, dot)
	var yaw_rate := clampf(yaw_error / maxf(delta, 0.0001) / maxf(_get_turn_speed(), 0.001), -1.0, 1.0)
	var throttle := 1.0 if absf(yaw_error) < 1.2 else 0.35
	if distance < 8.0:
		throttle *= distance / 8.0
	apply_ai_steer(delta, throttle, yaw_rate)


func get_speed_ratio() -> float:
	if max_speed <= 0.0:
		return 0.0
	return absf(current_speed) / max_speed


func _get_turn_speed() -> float:
	return lerpf(min_turn_speed, max_turn_speed, get_speed_ratio())


func _update_speed(delta: float, throttle_axis: float) -> void:
	if throttle_axis != 0.0:
		current_speed = move_toward(
			current_speed,
			throttle_axis * max_speed,
			acceleration * delta
		)
	else:
		current_speed = move_toward(current_speed, 0.0, deceleration * delta)


func _apply_yaw(delta: float, turn_axis: float) -> void:
	if body == null:
		return
	body.rotate_y(turn_axis * _get_turn_speed() * delta)


func _apply_motion(delta: float) -> void:
	if body == null:
		return
	body.velocity = -body.transform.basis.z * current_speed
	_apply_bob(delta)
	body.move_and_slide()


func _apply_bob(delta: float) -> void:
	if visual == null:
		return
	_bob_time += delta * bob_speed
	var bob_intensity := lerpf(bob_amount, bob_amount * 0.3, get_speed_ratio())
	visual.rotation.z = sin(_bob_time) * bob_intensity
