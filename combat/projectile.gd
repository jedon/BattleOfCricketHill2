class_name Projectile
extends Area3D
## Ballistic shot with gravity. Hit zones, water splash, ship impact, terrain dig.

@export var ballistic_gravity: float = 9.8
@export var lifetime: float = 4.0
@export var dig_terrain: bool = true
@export var water_level: float = 0.05

var velocity: Vector3 = Vector3.ZERO
var damage: float = 10.0
var morale_damage: float = 5.0
var source: Node
var is_cannonball: bool = false

var _age: float = 0.0
var _has_hit: bool = false


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)
	_apply_visual_scale()


func _physics_process(delta: float) -> void:
	if _has_hit:
		return

	_age += delta
	if _age >= lifetime:
		queue_free()
		return

	var previous_y := global_position.y
	velocity.y -= ballistic_gravity * delta
	global_position += velocity * delta

	# Orient ball along flight path.
	if velocity.length_squared() > 0.01:
		look_at(global_position + velocity, Vector3.UP)

	# Water crossing / impact.
	if previous_y > water_level and global_position.y <= water_level:
		_hit_water()
		return


func configure(
	p_velocity: Vector3,
	p_damage: float,
	p_morale_damage: float,
	p_source: Node = null,
	p_lifetime: float = -1.0,
	p_is_cannonball: bool = false
) -> void:
	velocity = p_velocity
	damage = p_damage
	morale_damage = p_morale_damage
	source = p_source
	is_cannonball = p_is_cannonball
	if p_lifetime > 0.0:
		lifetime = p_lifetime
	_apply_visual_scale()


func resolve_hit(hit_zone: HitZone) -> void:
	if _has_hit or hit_zone == null:
		return

	_has_hit = true
	hit_zone.apply_hit(damage, morale_damage, source)
	var root := get_tree().current_scene
	CombatFx.spawn_ship_impact(root if root else get_parent(), global_position)
	queue_free()


func _hit_water() -> void:
	if _has_hit:
		return
	_has_hit = true
	global_position.y = water_level
	var root := get_tree().current_scene
	CombatFx.spawn_water_splash(root if root else get_parent(), global_position)
	queue_free()


func _on_area_entered(area: Area3D) -> void:
	if _has_hit or _should_ignore(area):
		return

	if area is HitZone:
		resolve_hit(area as HitZone)


func _on_body_entered(body: Node3D) -> void:
	if _has_hit or _should_ignore(body):
		return

	if body is HitZone:
		resolve_hit(body as HitZone)
		return

	if body is CollisionObject3D:
		var col := body as CollisionObject3D
		if (col.collision_layer & 1) == 0:
			return

	if dig_terrain:
		_try_dig_terrain(global_position)
	_has_hit = true
	# Dirt puff near shore / ground.
	var root := get_tree().current_scene
	CombatFx.spawn_ship_impact(root if root else get_parent(), global_position)
	queue_free()


func _try_dig_terrain(world_pos: Vector3) -> void:
	var digs := get_tree().get_nodes_in_group("terrain_dig")
	for node in digs:
		if node.has_method("dig_at"):
			node.dig_at(world_pos, damage)
			return


func _apply_visual_scale() -> void:
	var mesh_inst := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh_inst == null:
		return
	var radius := 0.18 if is_cannonball else 0.035
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	mesh_inst.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.12) if is_cannonball else Color(0.35, 0.3, 0.22)
	mat.metallic = 0.35 if is_cannonball else 0.05
	mat.roughness = 0.55
	mesh_inst.material_override = mat

	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape:
		var ss := SphereShape3D.new()
		ss.radius = radius * 1.15
		shape.shape = ss


func _should_ignore(node: Node) -> bool:
	if node == null:
		return true

	if source != null:
		if node == source or source.is_ancestor_of(node):
			return true
		if node.is_ancestor_of(source):
			return true

	return false
