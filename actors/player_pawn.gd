class_name PlayerPawn
extends CharacterBody3D
## Shore soldier: Kenney-style FPS controller + Cricket Hill role modes.

@export_subgroup("Movement")
@export var movement_speed: float = 5.5
@export var jump_strength: float = 7.5
@export_range(0, 3) var number_of_jumps: int = 1
@export var mouse_sensitivity: float = 700.0
@export var cannon_aim_sensitivity: float = 0.012
@export var interact_range: float = 4.5

@export_subgroup("Weapons")
@export var weapons: Array[FpsWeapon] = []
@export var hip_fov: float = 80.0
@export var ads_fov: float = 55.0
@export var weapon_pose_lerp: float = 14.0

var current_station: Node = null

var weapon: FpsWeapon
var weapon_index: int = 0

var mouse_captured: bool = true
var movement_velocity: Vector3 = Vector3.ZERO
var rotation_target: Vector3 = Vector3.ZERO
var gravity_force: float = 0.0
var previously_floored: bool = false
var jumps_remaining: int = 0
var _ads: bool = false
var _container_offset: Vector3 = Vector3(0.42, -0.55, -1.05)

## Voxel collisions stream in after spawn — hold on the heightfield until ready.
var _awaiting_terrain: bool = true
var _voxel_terrain: Node = null
var _terrain_wait_s: float = 0.0

@onready var head: Node3D = $Head
@onready var fps_camera: Camera3D = $Head/Camera
@onready var weapon_camera: Camera3D = $Head/Camera/SubViewportContainer/SubViewport/CameraItem
@onready var container: Node3D = $Head/Camera/SubViewportContainer/SubViewport/CameraItem/Container
@onready var muzzle_sprite: AnimatedSprite3D = $Head/Camera/SubViewportContainer/SubViewport/CameraItem/Muzzle
@onready var raycast: RayCast3D = $Head/Camera/RayCast
@onready var sound_footsteps: AudioStreamPlayer = $SoundFootsteps
@onready var blaster_cooldown: Timer = $Cooldown
@onready var role_switcher: RoleSwitcher = $RoleSwitcher
@onready var camera_director: CameraDirector = $CameraDirector
@onready var crosshair: TextureRect = get_node_or_null("HUDOverlay/Crosshair")
@onready var body_mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mouse_captured = true
	if body_mesh:
		body_mesh.visible = false

	role_switcher.mode_changed.connect(_on_mode_changed)
	camera_director.apply_mode(role_switcher.current_mode)

	if weapons.is_empty():
		var musket := load("res://weapons/kentucky_musket.tres") as FpsWeapon
		if musket:
			weapons = [musket]

	weapon = weapons[0]
	weapon_index = 0
	_change_weapon_model()
	_update_weapon_visibility()
	_sync_weapon_viewport_size()
	get_viewport().size_changed.connect(_sync_weapon_viewport_size)
	_voxel_terrain = _find_voxel_terrain()
	jumps_remaining = number_of_jumps


func _sync_weapon_viewport_size() -> void:
	var container := get_node_or_null("Head/Camera/SubViewportContainer") as SubViewportContainer
	var vp := get_node_or_null("Head/Camera/SubViewportContainer/SubViewport") as SubViewport
	if vp == null:
		return
	# With stretch enabled, the container owns the SubViewport size.
	if container != null and container.stretch:
		return
	var size := get_viewport().get_visible_rect().size
	vp.size = Vector2i(maxi(int(size.x), 640), maxi(int(size.y), 360))


func _process(delta: float) -> void:
	if _awaiting_terrain:
		_hold_for_voxel_collisions(delta)
		_update_weapon_pose(delta)
		return

	_handle_look_gamepad(delta)

	if _can_walk():
		_handle_movement_input()
		_handle_jump_input()
	else:
		movement_velocity = Vector3.ZERO

	_handle_gravity(delta)
	_apply_movement(delta)
	_update_weapon_pose(delta)
	_update_footsteps()
	_update_landing(delta)

	if position.y < -30.0:
		var ground_y := CricketHillLandscape.height_at(global_position.x, global_position.z)
		global_position.y = ground_y + 1.0
		gravity_force = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_handle_interact()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("aim") or event.is_action_released("aim"):
		_ads = Input.is_action_pressed("aim") and role_switcher.current_mode == RoleSwitcher.Mode.MUSKET
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("fire"):
		_handle_fire()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and mouse_captured:
		var mode := role_switcher.current_mode
		if mode == RoleSwitcher.Mode.MUSKET or mode == RoleSwitcher.Mode.CANNON:
			_handle_mouse_look(event as InputEventMouseMotion)


func _on_mode_changed(mode: RoleSwitcher.Mode) -> void:
	match mode:
		RoleSwitcher.Mode.MUSKET:
			_exit_station_if_needed()
		RoleSwitcher.Mode.CANNON:
			if current_station == null:
				if not try_enter_cannon_mode():
					role_switcher.set_mode(RoleSwitcher.Mode.MUSKET)
					return
			else:
				_snap_to_station_seat()
			_ads = false
		RoleSwitcher.Mode.ORDER:
			_exit_station_if_needed()
			_ads = false
	_update_weapon_visibility()


func try_enter_cannon_mode() -> bool:
	var station := _find_nearest_shore_cannon()
	if station == null:
		return false
	_enter_station(station)
	if role_switcher.current_mode != RoleSwitcher.Mode.CANNON:
		role_switcher.set_mode(RoleSwitcher.Mode.CANNON)
	_update_weapon_visibility()
	return true


func _can_walk() -> bool:
	return role_switcher.current_mode == RoleSwitcher.Mode.MUSKET and current_station == null


func _handle_movement_input() -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	movement_velocity = Vector3(input.x, 0.0, input.y).normalized() * movement_speed


func _handle_jump_input() -> void:
	if Input.is_action_just_pressed("jump") and jumps_remaining > 0:
		FpsAudio.play(
			"third_party/kenney_fps/sounds/jump_a.ogg, third_party/kenney_fps/sounds/jump_b.ogg, third_party/kenney_fps/sounds/jump_c.ogg"
		)
		gravity_force = -jump_strength
		jumps_remaining -= 1


func _handle_look_gamepad(_delta: float) -> void:
	pass


func _handle_mouse_look(motion: InputEventMouseMotion) -> void:
	if role_switcher.current_mode == RoleSwitcher.Mode.CANNON and current_station is WeaponStation:
		var gun := current_station as WeaponStation
		gun.apply_aim_delta(
			-motion.relative.x * cannon_aim_sensitivity,
			-motion.relative.y * cannon_aim_sensitivity
		)
		return

	rotation_target += Vector3(-motion.relative.y, -motion.relative.x, 0.0) / mouse_sensitivity
	rotation_target.x = clampf(rotation_target.x, deg_to_rad(-89.0), deg_to_rad(89.0))
	fps_camera.rotation.x = rotation_target.x
	rotation.y = rotation_target.y


func _handle_gravity(delta: float) -> void:
	gravity_force += 20.0 * delta
	if gravity_force < 0.0 and is_on_ceiling():
		gravity_force = 0.0
	if gravity_force > 0.0 and is_on_floor():
		jumps_remaining = number_of_jumps
		gravity_force = 0.0


func _apply_movement(delta: float) -> void:
	var local_move := movement_velocity
	if not _can_walk():
		local_move = Vector3.ZERO

	var world_move := transform.basis * local_move
	var applied := velocity.lerp(world_move, clampf(delta * 10.0, 0.0, 1.0))
	applied.y = -gravity_force
	velocity = applied
	move_and_slide()

	# Kenney weapon bob from velocity.
	if container and role_switcher.current_mode == RoleSwitcher.Mode.MUSKET:
		var bob_target := _container_offset - (basis.inverse() * Vector3(applied.x, 0.0, applied.z) / 30.0)
		container.position = container.position.lerp(bob_target, clampf(delta * 10.0, 0.0, 1.0))


func _update_footsteps() -> void:
	if sound_footsteps == null:
		return
	sound_footsteps.stream_paused = true
	if not _can_walk():
		return
	if is_on_floor() and (absf(velocity.x) > 1.0 or absf(velocity.z) > 1.0):
		sound_footsteps.stream_paused = false


func _update_landing(delta: float) -> void:
	fps_camera.position.y = lerpf(fps_camera.position.y, 0.0, clampf(delta * 5.0, 0.0, 1.0))
	if is_on_floor() and gravity_force > 1.0 and not previously_floored:
		FpsAudio.play("third_party/kenney_fps/sounds/land.ogg")
		fps_camera.position.y = -0.1
	previously_floored = is_on_floor()


func _handle_interact() -> void:
	if current_station:
		_exit_station()
		role_switcher.set_mode(RoleSwitcher.Mode.MUSKET)
		_update_weapon_visibility()
		return
	try_enter_cannon_mode()


func _handle_fire() -> void:
	match role_switcher.current_mode:
		RoleSwitcher.Mode.MUSKET:
			try_fire_musket()
		RoleSwitcher.Mode.CANNON:
			_fire_at_station()
		RoleSwitcher.Mode.ORDER:
			pass


func _fire_at_station() -> void:
	if current_station == null:
		return
	if current_station.has_method("try_fire"):
		current_station.call("try_fire")
	elif current_station.has_method("fire"):
		current_station.call("fire")


func _find_nearest_shore_cannon() -> Node:
	var best: Node = null
	var best_distance := interact_range
	for station in get_tree().get_nodes_in_group("shore_cannons"):
		if not (station is Node3D):
			continue
		if station is WeaponStation:
			var ws := station as WeaponStation
			if ws.occupied and ws != current_station:
				continue
		var distance := global_position.distance_to((station as Node3D).global_position)
		if distance <= best_distance:
			best_distance = distance
			best = station
	return best


func _enter_station(station: Node) -> void:
	if station.has_method("enter"):
		station.call("enter", self)
	current_station = station
	_snap_to_station_seat()


func _exit_station() -> void:
	if current_station and current_station.has_method("exit"):
		current_station.call("exit", self)
	current_station = null


func _exit_station_if_needed() -> void:
	if current_station:
		_exit_station()


func _snap_to_station_seat() -> void:
	if current_station == null:
		return

	var look_dir := Vector3(0, 0, 1)
	if current_station.has_method("get_fire_forward"):
		look_dir = current_station.call("get_fire_forward")
	elif current_station is WeaponStation and (current_station as WeaponStation).muzzle:
		look_dir = -(current_station as WeaponStation).muzzle.global_transform.basis.z

	look_dir.y = 0.0
	if look_dir.length_squared() < 0.0001:
		look_dir = Vector3(0, 0, 1)
	else:
		look_dir = look_dir.normalized()

	if current_station.has_method("get_seat_transform"):
		var seat_xf: Transform3D = current_station.call("get_seat_transform")
		global_position = seat_xf.origin
	elif current_station is Node3D:
		var station_node := current_station as Node3D
		global_position = station_node.global_position - look_dir * 1.8 + Vector3.UP * 0.2

	look_at(global_position + look_dir, Vector3.UP)
	rotation_target.y = rotation.y
	rotation_target.x = 0.0
	fps_camera.rotation.x = 0.0


func _update_weapon_pose(delta: float) -> void:
	if weapon == null or container == null:
		return
	if role_switcher.current_mode != RoleSwitcher.Mode.MUSKET:
		return

	_ads = Input.is_action_pressed("aim")
	_container_offset = weapon.ads_offset if _ads else weapon.hip_offset

	# Carry tilt when hip; straighten for ADS.
	# Long-rifle GLB is +X length — basis is yaw 90° only (no Kenney SMG roll).
	var model := container.get_child(0) as Node3D if container.get_child_count() > 0 else null
	if model:
		var target_rot := weapon.rotation
		if not _ads:
			target_rot = weapon.rotation + Vector3(6.0, 0.0, 0.0)
		model.rotation_degrees = model.rotation_degrees.lerp(target_rot, clampf(weapon_pose_lerp * delta, 0.0, 1.0))

	var want_fov := ads_fov if _ads else hip_fov
	fps_camera.fov = lerpf(fps_camera.fov, want_fov, clampf(weapon_pose_lerp * delta, 0.0, 1.0))
	if weapon_camera:
		weapon_camera.fov = lerpf(weapon_camera.fov, 32.0 if _ads else 40.0, clampf(weapon_pose_lerp * delta, 0.0, 1.0))


func _update_weapon_visibility() -> void:
	var show_gun := role_switcher.current_mode == RoleSwitcher.Mode.MUSKET
	if container:
		container.visible = show_gun
	if muzzle_sprite:
		muzzle_sprite.visible = show_gun
	if crosshair:
		crosshair.visible = show_gun
	if not show_gun:
		_ads = false
		if fps_camera:
			fps_camera.fov = hip_fov


func _change_weapon_model() -> void:
	if weapon == null or container == null:
		return

	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

	if weapon.model == null:
		return

	var weapon_model := weapon.model.instantiate() as Node3D
	container.add_child(weapon_model)
	weapon_model.position = weapon.position
	weapon_model.rotation_degrees = weapon.rotation
	weapon_model.scale = Vector3(0.55, 0.55, 0.55)

	for child in weapon_model.find_children("*", "MeshInstance3D"):
		(child as MeshInstance3D).layers = 2

	_container_offset = weapon.hip_offset
	container.position = _container_offset
	raycast.target_position = Vector3(0, 0, -1) * float(weapon.max_distance)
	if crosshair and weapon.crosshair:
		crosshair.texture = weapon.crosshair


func get_musket_reload_progress() -> float:
	if can_fire() or weapon == null or weapon.cooldown <= 0.0:
		return 1.0
	return 1.0 - (blaster_cooldown.time_left / weapon.cooldown)


func can_fire() -> bool:
	return blaster_cooldown.is_stopped()


func try_fire_musket() -> bool:
	return musket_fire()


func musket_fire() -> bool:
	if not can_fire() or weapon == null:
		return false
	if role_switcher.current_mode != RoleSwitcher.Mode.MUSKET:
		return false

	FpsAudio.play(weapon.sound_shoot)

	if muzzle_sprite:
		muzzle_sprite.play("default")
		muzzle_sprite.rotation_degrees.z = randf_range(-45.0, 45.0)
		muzzle_sprite.scale = Vector3.ONE * randf_range(0.35, 0.65)
		muzzle_sprite.position = container.position - weapon.muzzle_position

	blaster_cooldown.start(weapon.cooldown)

	var spread := weapon.ads_spread if _ads else weapon.spread
	for n in weapon.shot_count:
		raycast.target_position.x = randf_range(-spread, spread)
		raycast.target_position.y = randf_range(-spread, spread)
		raycast.target_position.z = -float(weapon.max_distance)
		raycast.force_raycast_update()
		if not raycast.is_colliding():
			continue

		var collider := raycast.get_collider()
		if collider is HitZone:
			(collider as HitZone).apply_hit(weapon.damage, weapon.morale_damage, self)
		elif collider and collider.has_method("apply_hit"):
			collider.call("apply_hit", weapon.damage, weapon.morale_damage, self)
		elif collider and collider.has_method("apply_damage"):
			collider.call("apply_damage", weapon.damage)
		elif collider and collider.has_method("damage"):
			collider.call("damage", weapon.damage)

	var knock := _random_vec2(weapon.min_knockback, weapon.max_knockback)
	container.position.z += 0.18
	fps_camera.rotation.x += knock.x
	rotation.y += knock.y
	rotation_target.x += knock.x
	rotation_target.y += knock.y
	movement_velocity += Vector3(0.0, 0.0, weapon.knockback * 0.05)

	var root := get_tree().current_scene
	if root and fps_camera:
		var tip := Node3D.new()
		root.add_child(tip)
		tip.global_position = fps_camera.global_position - fps_camera.global_transform.basis.z * 1.0
		tip.global_basis = fps_camera.global_basis
		CombatFx.spawn_muzzle_blast(root, tip, false)
		tip.queue_free()
	return true


static func _random_vec2(_min: Vector2, _max: Vector2) -> Vector2:
	var side := -1.0 if randi() % 2 == 0 else 1.0
	return Vector2(randf_range(_min.x, _max.x), randf_range(_min.y, _max.y) * side)


## Pin feet to the shared heightfield until VoxelTerrain has collision underfoot.
func _hold_for_voxel_collisions(delta: float) -> void:
	_terrain_wait_s += delta
	var ground_y := CricketHillLandscape.height_at(global_position.x, global_position.z)
	global_position.y = ground_y + 0.15
	velocity = Vector3.ZERO
	movement_velocity = Vector3.ZERO

	if _voxel_terrain == null:
		_voxel_terrain = _find_voxel_terrain()

	var ready := false
	if _voxel_terrain != null and _voxel_terrain.has_method("is_area_meshed"):
		var probe := AABB(
			global_position + Vector3(-0.6, -0.25, -0.6),
			Vector3(1.2, 2.4, 1.2)
		)
		ready = bool(_voxel_terrain.call("is_area_meshed", probe))
	elif _terrain_wait_s > 0.75:
		ready = true

	if ready or _terrain_wait_s > 3.0:
		_awaiting_terrain = false


func _find_voxel_terrain() -> Node:
	var shore := get_tree().get_first_node_in_group("diggable_shore")
	if shore and shore.has_method("get_terrain"):
		return shore.call("get_terrain")
	var nodes := get_tree().get_nodes_in_group("voxel_terrain")
	if not nodes.is_empty():
		return nodes[0]
	var root := get_tree().current_scene
	if root:
		return root.find_child("VoxelShore", true, false)
	return null
