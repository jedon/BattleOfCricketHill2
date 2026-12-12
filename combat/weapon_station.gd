class_name WeaponStation
extends Node3D
## Emplaced musket or cannon. Aim, fire projectiles, and track reload progress.

enum Kind { MUSKET, CANNON }

const PROJECTILE_SCENE := preload("res://combat/projectile.tscn")
const _CANNON_VISUAL_RIG := preload("res://combat/cannon_visual_rig.gd")

@export var kind: Kind = Kind.MUSKET
## Shore guns the player can man. Ship guns should leave this false.
@export var player_usable: bool = false
## 12 or 18 for shore battery calibers.
@export var pound_rating: int = 12
@export var reload_time: float = 0.0
@export var muzzle: Marker3D
@export var seat: Marker3D
@export var yaw_limit: float = 45.0
@export var pitch_limit: float = 15.0
@export var muzzle_speed: float = 0.0
## How quickly the barrel eases toward the requested aim (deg/sec feel via lerp).
@export var aim_lerp_speed: float = 4.0
@export var recoil_distance: float = 0.45

var occupied: bool = false
var occupant: Node

var _is_reloading: bool = false
var _reload_elapsed: float = 0.0
var _base_yaw_deg: float = 0.0
var _aim_yaw_deg: float = 0.0
var _aim_pitch_deg: float = 0.0
var _display_yaw_deg: float = 0.0
var _display_pitch_deg: float = 0.0
var _visual_rig = _CANNON_VISUAL_RIG.new()
var _rig_ready: bool = false


func _ready() -> void:
	add_to_group("weapon_stations")
	if player_usable:
		add_to_group("shore_cannons")
	if muzzle == null:
		muzzle = get_node_or_null("Muzzle") as Marker3D
	if seat == null:
		seat = get_node_or_null("Seat") as Marker3D
	capture_base_yaw()
	if reload_time <= 0.0:
		reload_time = _default_reload_time()
	if muzzle_speed <= 0.0:
		muzzle_speed = _default_muzzle_speed()
	# main.gd seats the Model then calls setup_carriage_rig(); deferred covers
	# scenes that skip that path.
	call_deferred("_ensure_carriage_rig")


func setup_carriage_rig() -> void:
	if _rig_ready or kind != Kind.CANNON:
		return
	var model := get_node_or_null("Model") as Node3D
	if model == null:
		return
	if _visual_rig.try_build(self, model):
		_rig_ready = true
		# Muzzle / seat may have been reparented under the rig.
		muzzle = get_node_or_null("Muzzle") as Marker3D
		if muzzle == null:
			muzzle = find_child("Muzzle", true, false) as Marker3D
		seat = get_node_or_null("Seat") as Marker3D
		if seat == null:
			seat = find_child("Seat", true, false) as Marker3D
		_apply_display_aim()


func _ensure_carriage_rig() -> void:
	setup_carriage_rig()


func capture_base_yaw() -> void:
	_base_yaw_deg = rotation_degrees.y
	_aim_yaw_deg = 0.0
	_aim_pitch_deg = 0.0
	_display_yaw_deg = 0.0
	_display_pitch_deg = 0.0
	_apply_display_aim()


func _process(delta: float) -> void:
	if _is_reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= reload_time:
			_is_reloading = false
			_reload_elapsed = reload_time

	# Smooth barrel motion — heavy gun, not twitch FPS.
	_display_yaw_deg = lerpf(_display_yaw_deg, _aim_yaw_deg, clampf(aim_lerp_speed * delta, 0.0, 1.0))
	_display_pitch_deg = lerpf(_display_pitch_deg, _aim_pitch_deg, clampf(aim_lerp_speed * delta, 0.0, 1.0))
	_apply_display_aim()


var reload_progress: float:
	get:
		if not _is_reloading or reload_time <= 0.0:
			return 1.0
		return clampf(_reload_elapsed / reload_time, 0.0, 1.0)


func enter(player: Node) -> bool:
	if occupied and occupant != player:
		return false

	occupied = true
	occupant = player
	_aim_yaw_deg = 0.0
	_aim_pitch_deg = 0.0
	return true


func exit(player: Node) -> void:
	if occupant != player:
		return

	occupied = false
	occupant = null
	_aim_yaw_deg = 0.0
	_aim_pitch_deg = 0.0


func get_seat_transform() -> Transform3D:
	# Seat behind the breech, oriented to look down-range (muzzle fire axis).
	# Do not use Seat.basis — its default faces inland while muzzle fires seaward.
	var origin := global_position + Vector3(0.0, 1.25, -1.8)
	if seat:
		origin = seat.global_position

	var forward := get_fire_forward()
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0, 0, 1)
	else:
		forward = forward.normalized()

	return Transform3D(Basis.looking_at(forward, Vector3.UP), origin)


func get_fire_forward() -> Vector3:
	if muzzle:
		return -muzzle.global_transform.basis.z
	# Shore guns: muzzle sits at +local Z, fire toward bay along +Z.
	if player_usable:
		return global_transform.basis.z
	return -global_transform.basis.z


## Slow traverse from mouse deltas (degrees). Used while manning the piece.
func apply_aim_delta(yaw_delta_deg: float, pitch_delta_deg: float) -> void:
	_aim_yaw_deg = clampf(_aim_yaw_deg + yaw_delta_deg, -yaw_limit, yaw_limit)
	_aim_pitch_deg = clampf(_aim_pitch_deg + pitch_delta_deg, -pitch_limit, pitch_limit)


func aim_from_camera(camera: Camera3D) -> void:
	# Kept for AI; player manning uses apply_aim_delta instead.
	if camera == null:
		return
	aim_from_direction(-camera.global_transform.basis.z)


func aim_from_direction(world_direction: Vector3) -> void:
	if world_direction.length_squared() < 0.0001:
		return

	var base_yaw := deg_to_rad(_base_yaw_deg)
	var flat_forward := Vector3(-sin(base_yaw), 0.0, -cos(base_yaw))
	var flat_right := Vector3(cos(base_yaw), 0.0, -sin(base_yaw))

	# Shore batteries face +Z (bay). Godot forward for looking_at is -Z, so
	# map the mount facing explicitly for player-usable pieces.
	if player_usable:
		flat_forward = Vector3(sin(base_yaw), 0.0, cos(base_yaw))
		flat_right = Vector3(cos(base_yaw), 0.0, -sin(base_yaw))

	var direction := world_direction.normalized()
	var yaw := rad_to_deg(atan2(direction.dot(flat_right), direction.dot(flat_forward)))
	var horizontal := Vector3(direction.x, 0.0, direction.z)
	var pitch := 0.0
	if horizontal.length_squared() > 0.0001:
		pitch = rad_to_deg(atan2(direction.y, horizontal.length()))

	_aim_yaw_deg = clampf(yaw, -yaw_limit, yaw_limit)
	_aim_pitch_deg = clampf(pitch, -pitch_limit, pitch_limit)


func aim_local(yaw_deg: float, pitch_deg: float) -> void:
	_aim_yaw_deg = clampf(yaw_deg, -yaw_limit, yaw_limit)
	_aim_pitch_deg = clampf(pitch_deg, -pitch_limit, pitch_limit)


func _apply_display_aim() -> void:
	# Keep the pad / station facing fixed; the carriage and barrel do the aiming.
	rotation_degrees = Vector3(0.0, _base_yaw_deg, 0.0)
	if _rig_ready:
		_visual_rig.apply_aim(_display_yaw_deg, _display_pitch_deg)
	else:
		# Fallback for non-rigged placeholders: rotate whole station.
		rotation_degrees = Vector3(-_display_pitch_deg, _base_yaw_deg + _display_yaw_deg, 0.0)


func try_fire() -> bool:
	if _is_reloading or muzzle == null:
		return false

	var projectile := PROJECTILE_SCENE.instantiate() as Projectile
	if projectile == null:
		return false

	var stats := _projectile_stats()
	var parent_node := get_tree().current_scene
	if parent_node == null:
		parent_node = get_tree().root

	projectile.configure(
		-muzzle.global_transform.basis.z * muzzle_speed,
		stats.damage,
		stats.morale_damage,
		occupant if occupant != null else self,
		stats.lifetime,
		kind == Kind.CANNON
	)

	parent_node.add_child(projectile)
	projectile.global_transform = muzzle.global_transform

	CombatFx.spawn_muzzle_blast(parent_node, muzzle, kind == Kind.CANNON)
	if _rig_ready:
		_visual_rig.play_recoil(self, recoil_distance)
	_start_reload()
	return true


func try_fire_at(world_point: Vector3) -> bool:
	var direction := world_point - global_position
	if direction.length_squared() < 0.0001:
		return false
	aim_from_direction(direction.normalized())
	# Snap display for AI so shots match aim immediately.
	_display_yaw_deg = _aim_yaw_deg
	_display_pitch_deg = _aim_pitch_deg
	_apply_display_aim()
	return try_fire()


func set_enabled(enabled: bool) -> void:
	set_process(enabled)
	visible = enabled
	if not enabled:
		occupied = false
		occupant = null


func _start_reload() -> void:
	_is_reloading = true
	_reload_elapsed = 0.0


func _default_reload_time() -> float:
	if kind == Kind.CANNON:
		if pound_rating <= 6:
			return 4.5
		if pound_rating >= 18:
			return 10.0
		return 7.0
	return 3.0


func _default_muzzle_speed() -> float:
	if kind == Kind.CANNON:
		if pound_rating <= 6:
			return 78.0
		if pound_rating >= 18:
			return 110.0
		return 95.0
	return 180.0


func _projectile_stats() -> Dictionary:
	if kind == Kind.CANNON:
		if pound_rating >= 18:
			return {"damage": 70.0, "morale_damage": 8.0, "lifetime": 7.0}
		if pound_rating <= 6:
			return {"damage": 18.0, "morale_damage": 3.0, "lifetime": 5.0}
		return {"damage": 45.0, "morale_damage": 5.0, "lifetime": 6.0}
	return {"damage": 8.0, "morale_damage": 18.0, "lifetime": 3.0}


## Desync AI broadsides so they ripple instead of firing in lockstep.
func begin_staggered_reload(progress_01: float = -1.0) -> void:
	if reload_time <= 0.0:
		reload_time = _default_reload_time()
	_is_reloading = true
	var p := progress_01 if progress_01 >= 0.0 else randf()
	_reload_elapsed = clampf(p, 0.0, 0.95) * reload_time

