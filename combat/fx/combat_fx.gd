class_name CombatFx
extends Node
## Spawns muzzle blasts, water splashes, and ship-hit bursts.

const SMOKE_ATLAS_PATH := "res://assets/vfx/smoke_atlas.png"
const FIRE_ATLAS_PATH := "res://assets/vfx/fire_atlas.png"

static var _smoke_cache: Texture2D
static var _fire_cache: Texture2D


static func _smoke_tex() -> Texture2D:
	if _smoke_cache == null:
		_smoke_cache = _load_png_texture(SMOKE_ATLAS_PATH)
	return _smoke_cache


static func _fire_tex() -> Texture2D:
	if _fire_cache == null:
		_fire_cache = _load_png_texture(FIRE_ATLAS_PATH)
	return _fire_cache


static func _load_png_texture(path: String) -> Texture2D:
	# Load from disk directly so FX works before Godot has imported the PNGs.
	var abs_path := ProjectSettings.globalize_path(path)
	var img := Image.new()
	var err := img.load(abs_path)
	if err != OK:
		push_warning("CombatFx: failed to load texture %s (%s)" % [abs_path, error_string(err)])
		return null
	return ImageTexture.create_from_image(img)


static func spawn_muzzle_blast(parent: Node, muzzle: Node3D, heavy: bool = true) -> void:
	if parent == null or muzzle == null:
		return
	var xf := muzzle.global_transform
	var fx := _MuzzleBlast.new()
	parent.add_child(fx)
	fx.global_transform = xf
	fx.setup(heavy)


static func spawn_water_splash(parent: Node, world_pos: Vector3) -> void:
	if parent == null:
		return
	var fx := _WaterSplash.new()
	parent.add_child(fx)
	fx.global_position = world_pos


static func spawn_ship_impact(parent: Node, world_pos: Vector3) -> void:
	if parent == null:
		return
	var fx := _ShipImpact.new()
	parent.add_child(fx)
	fx.global_position = world_pos


class _MuzzleBlast extends Node3D:
	func setup(heavy: bool) -> void:
		# Flame jet out the muzzle (+ forward = -local Z after orient).
		_add_fire_jet(heavy)
		_add_ember_sparks(heavy)
		_add_smoke_bloom(heavy)
		# Residual smoke is expensive with many AI guns — shore pieces only.
		if heavy:
			_add_residual_smoke(heavy)
		_add_flash_light(heavy)
		_add_boom(heavy)
		get_tree().create_timer(2.4 if heavy else 1.4).timeout.connect(queue_free)


	func _add_fire_jet(heavy: bool) -> void:
		var fire := GPUParticles3D.new()
		fire.emitting = true
		fire.one_shot = true
		fire.explosiveness = 0.98
		fire.lifetime = 0.35 if heavy else 0.22
		fire.amount = 16 if heavy else 10
		fire.fixed_fps = 0
		fire.visibility_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 0.05, -1)
		mat.spread = 12.0
		mat.initial_velocity_min = 18.0 if heavy else 10.0
		mat.initial_velocity_max = 32.0 if heavy else 18.0
		mat.gravity = Vector3(0, 2.0, 0)
		mat.damping_min = 8.0
		mat.damping_max = 14.0
		mat.scale_min = 0.8 if heavy else 0.4
		mat.scale_max = 2.4 if heavy else 1.2
		mat.color = Color(1.0, 0.85, 0.35, 1.0)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(1.0, 0.95, 0.6, 1.0),
			Color(1.0, 0.45, 0.08, 0.9),
			Color(0.25, 0.08, 0.02, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		mat.color_ramp = gtex
		fire.process_material = mat
		fire.draw_pass_1 = _billboard_quad(0.55 if heavy else 0.35)
		fire.material_override = _flipbook_mat(CombatFx._fire_tex(), 2, 2, true, Color(1.2, 0.9, 0.4, 1.0))
		add_child(fire)


	func _add_ember_sparks(heavy: bool) -> void:
		var sparks := GPUParticles3D.new()
		sparks.emitting = true
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		sparks.lifetime = 0.55 if heavy else 0.3
		sparks.amount = 12 if heavy else 6
		sparks.visibility_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 0.2, -1)
		mat.spread = 35.0
		mat.initial_velocity_min = 12.0 if heavy else 6.0
		mat.initial_velocity_max = 28.0 if heavy else 14.0
		mat.gravity = Vector3(0, -6.0, 0)
		mat.scale_min = 0.08
		mat.scale_max = 0.22
		mat.color = Color(1.0, 0.7, 0.25, 1.0)
		sparks.process_material = mat
		var mesh := SphereMesh.new()
		mesh.radius = 0.06
		mesh.height = 0.12
		sparks.draw_pass_1 = mesh
		var draw := StandardMaterial3D.new()
		draw.albedo_color = Color(1.0, 0.75, 0.3, 1.0)
		draw.emission_enabled = true
		draw.emission = Color(1.0, 0.5, 0.1)
		draw.emission_energy_multiplier = 4.0
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sparks.material_override = draw
		add_child(sparks)


	func _add_smoke_bloom(heavy: bool) -> void:
		var smoke := GPUParticles3D.new()
		smoke.emitting = true
		smoke.one_shot = true
		smoke.explosiveness = 0.92
		smoke.lifetime = 1.6 if heavy else 0.9
		smoke.amount = 36 if heavy else 18
		smoke.fixed_fps = 0
		smoke.visibility_aabb = AABB(Vector3(-20, -8, -20), Vector3(40, 40, 40))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 0.35, -1)
		mat.spread = 42.0
		mat.initial_velocity_min = 3.5 if heavy else 2.0
		mat.initial_velocity_max = 9.0 if heavy else 5.0
		mat.gravity = Vector3(0, 1.6, 0)
		mat.damping_min = 0.4
		mat.damping_max = 1.2
		mat.scale_min = 1.2 if heavy else 0.6
		mat.scale_max = 4.5 if heavy else 2.2
		var scale_curve := Curve.new()
		scale_curve.add_point(Vector2(0.0, 0.35))
		scale_curve.add_point(Vector2(0.25, 1.0))
		scale_curve.add_point(Vector2(1.0, 1.8))
		var scale_tex := CurveTexture.new()
		scale_tex.curve = scale_curve
		mat.scale_curve = scale_tex
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.75, 0.72, 0.68, 0.0),
			Color(0.55, 0.53, 0.5, 0.85),
			Color(0.35, 0.34, 0.32, 0.45),
			Color(0.25, 0.25, 0.24, 0.0),
		])
		grad.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		mat.color_ramp = gtex
		mat.anim_speed_min = 0.6
		mat.anim_speed_max = 1.1
		mat.anim_offset_min = 0.0
		mat.anim_offset_max = 1.0
		smoke.process_material = mat
		smoke.draw_pass_1 = _billboard_quad(1.4 if heavy else 0.8)
		smoke.material_override = _flipbook_mat(CombatFx._smoke_tex(), 4, 4, false, Color(0.85, 0.83, 0.8, 1.0))
		add_child(smoke)


	func _add_residual_smoke(heavy: bool) -> void:
		if not heavy:
			return
		var linger := GPUParticles3D.new()
		linger.emitting = true
		linger.one_shot = true
		linger.explosiveness = 0.2
		linger.lifetime = 2.2
		linger.amount = 16
		linger.fixed_fps = 0
		linger.visibility_aabb = AABB(Vector3(-16, -4, -16), Vector3(32, 36, 32))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 1, -0.2)
		mat.spread = 55.0
		mat.initial_velocity_min = 0.4
		mat.initial_velocity_max = 1.8
		mat.gravity = Vector3(0, 0.55, 0)
		mat.scale_min = 2.0
		mat.scale_max = 5.5
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.5, 0.48, 0.45, 0.0),
			Color(0.4, 0.39, 0.37, 0.35),
			Color(0.3, 0.3, 0.29, 0.0),
		])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		mat.color_ramp = gtex
		mat.anim_speed_min = 0.2
		mat.anim_speed_max = 0.5
		mat.anim_offset_max = 1.0
		linger.process_material = mat
		linger.draw_pass_1 = _billboard_quad(2.0)
		linger.material_override = _flipbook_mat(CombatFx._smoke_tex(), 4, 4, false, Color(0.7, 0.68, 0.65, 1.0))
		add_child(linger)


	func _add_flash_light(heavy: bool) -> void:
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.72, 0.3)
		flash.light_energy = 22.0 if heavy else 8.0
		flash.omni_range = 28.0 if heavy else 10.0
		flash.shadow_enabled = false
		add_child(flash)
		var tween := create_tween()
		tween.tween_property(flash, "light_energy", 0.0, 0.28 if heavy else 0.15)


	func _add_boom(heavy: bool) -> void:
		var boom := AudioStreamPlayer3D.new()
		boom.stream = CombatFx._make_boom_stream(heavy)
		boom.max_distance = 520.0 if heavy else 280.0
		boom.unit_size = 6.0 if heavy else 3.5
		boom.volume_db = 4.0 if heavy else -1.0
		add_child(boom)
		boom.play()


	func _billboard_quad(size: float) -> QuadMesh:
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		return q


	func _flipbook_mat(tex: Texture2D, h_frames: int, v_frames: int, additive: bool, tint: Color) -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		if tex:
			mat.albedo_texture = tex
		mat.albedo_color = tint
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.particles_anim_h_frames = h_frames
		mat.particles_anim_v_frames = v_frames
		mat.particles_anim_loop = false
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if additive:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.55, 0.15)
			mat.emission_energy_multiplier = 2.5
		return mat


class _WaterSplash extends Node3D:
	func _ready() -> void:
		var splash := GPUParticles3D.new()
		splash.emitting = true
		splash.one_shot = true
		splash.explosiveness = 0.95
		splash.lifetime = 1.8
		splash.amount = 90
		splash.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 24, 24))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 1, 0)
		mat.spread = 58.0
		mat.initial_velocity_min = 7.0
		mat.initial_velocity_max = 16.0
		mat.gravity = Vector3(0, -20.0, 0)
		mat.scale_min = 0.35
		mat.scale_max = 1.5
		mat.color = Color(0.75, 0.88, 0.95, 0.9)
		splash.process_material = mat
		var mesh := SphereMesh.new()
		mesh.radius = 0.18
		mesh.height = 0.36
		var draw := StandardMaterial3D.new()
		draw.albedo_color = Color(0.8, 0.9, 1.0, 0.7)
		draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		splash.draw_pass_1 = mesh
		splash.material_override = draw
		add_child(splash)

		var mist := GPUParticles3D.new()
		mist.emitting = true
		mist.one_shot = true
		mist.lifetime = 2.4
		mist.amount = 36
		mist.explosiveness = 0.7
		var mm := ParticleProcessMaterial.new()
		mm.direction = Vector3(0, 1, 0)
		mm.spread = 70.0
		mm.initial_velocity_min = 1.5
		mm.initial_velocity_max = 4.0
		mm.gravity = Vector3(0, 0.4, 0)
		mm.scale_min = 1.2
		mm.scale_max = 3.5
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.85, 0.92, 1.0, 0.0),
			Color(0.8, 0.88, 0.95, 0.4),
			Color(0.75, 0.82, 0.9, 0.0),
		])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		mm.color_ramp = gtex
		mist.process_material = mm
		var q := QuadMesh.new()
		q.size = Vector2(1.2, 1.2)
		mist.draw_pass_1 = q
		mist.material_override = _splash_smoke_mat()
		add_child(mist)

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.4
		torus.outer_radius = 1.2
		ring.mesh = torus
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.85, 0.92, 1.0, 0.55)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = ring_mat
		add_child(ring)
		var tw := create_tween()
		tw.tween_property(ring, "scale", Vector3(8, 0.35, 8), 0.7)
		tw.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.7)

		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = CombatFx._make_splash_stream()
		sfx.max_distance = 340.0
		sfx.volume_db = 1.0
		add_child(sfx)
		sfx.play()

		get_tree().create_timer(2.6).timeout.connect(queue_free)


	func _splash_smoke_mat() -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = CombatFx._smoke_tex()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.particles_anim_h_frames = 4
		mat.particles_anim_v_frames = 4
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.9, 0.95, 1.0, 1.0)
		return mat


class _ShipImpact extends Node3D:
	func _ready() -> void:
		var burst := GPUParticles3D.new()
		burst.emitting = true
		burst.one_shot = true
		burst.explosiveness = 0.9
		burst.lifetime = 0.9
		burst.amount = 40
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3(0, 0.4, 0)
		mat.spread = 80.0
		mat.initial_velocity_min = 3.0
		mat.initial_velocity_max = 9.0
		mat.gravity = Vector3(0, -12.0, 0)
		mat.scale_min = 0.15
		mat.scale_max = 0.55
		mat.color = Color(0.45, 0.28, 0.14, 1)
		burst.process_material = mat
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.15, 0.08, 0.2)
		burst.draw_pass_1 = mesh
		add_child(burst)

		var smoke := GPUParticles3D.new()
		smoke.emitting = true
		smoke.one_shot = true
		smoke.lifetime = 1.8
		smoke.amount = 28
		var sm := ParticleProcessMaterial.new()
		sm.direction = Vector3(0, 1, 0)
		sm.spread = 45.0
		sm.initial_velocity_min = 1.0
		sm.initial_velocity_max = 3.5
		sm.gravity = Vector3(0, 0.5, 0)
		sm.scale_min = 0.8
		sm.scale_max = 2.4
		var grad := Gradient.new()
		grad.colors = PackedColorArray([
			Color(0.4, 0.38, 0.35, 0.7),
			Color(0.25, 0.24, 0.22, 0.0),
		])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		sm.color_ramp = gtex
		smoke.process_material = sm
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		smoke.draw_pass_1 = q
		var draw := StandardMaterial3D.new()
		draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		draw.albedo_texture = CombatFx._smoke_tex()
		draw.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		draw.particles_anim_h_frames = 4
		draw.particles_anim_v_frames = 4
		draw.cull_mode = BaseMaterial3D.CULL_DISABLED
		smoke.material_override = draw
		add_child(smoke)

		get_tree().create_timer(2.0).timeout.connect(queue_free)


static func _make_boom_stream(heavy: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.55 if heavy else 0.28
	var n := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var amp := 0.7 if heavy else 0.42
	for i in n:
		var t := float(i) / float(sample_rate)
		var env := exp(-t * (5.0 if heavy else 9.0))
		var crack := sin(TAU * 70.0 * t) * 0.4 + sin(TAU * 38.0 * t) * 0.5
		var rumble := sin(TAU * 18.0 * t) * 0.35 * (1.0 if heavy else 0.2)
		var noise := (randf() * 2.0 - 1.0) * 0.6
		var s := clampf((crack + rumble + noise) * env * amp, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


static func _make_splash_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var n := int(sample_rate * 0.45)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(sample_rate)
		var env := exp(-t * 5.0)
		var s := clampf((randf() * 2.0 - 1.0) * env * 0.35 + sin(TAU * 180.0 * t) * 0.08 * env, -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream
