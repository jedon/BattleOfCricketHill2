extends Resource
class_name FpsWeapon
## Kenney-style FPS weapon definition (adapted from Starter Kit FPS).

@export_subgroup("Model")
@export var model: PackedScene
@export var position: Vector3 = Vector3.ZERO
@export var rotation: Vector3 = Vector3.ZERO
@export var muzzle_position: Vector3 = Vector3(0.1, -0.4, 1.5)

@export_subgroup("Hip / ADS offsets (weapon overlay camera space)")
@export var hip_offset: Vector3 = Vector3(0.55, -0.75, -1.35)
@export var ads_offset: Vector3 = Vector3(0.02, -0.42, -1.05)

@export_subgroup("Properties")
@export_range(0.1, 10.0) var cooldown: float = 3.0
@export_range(1, 500) var max_distance: int = 200
@export_range(0, 100) var damage: float = 8.0
@export_range(0, 100) var morale_damage: float = 18.0
@export_range(0, 5) var spread: float = 0.35
@export_range(0, 5) var ads_spread: float = 0.05
@export_range(1, 5) var shot_count: int = 1
@export_range(0, 50) var knockback: float = 8.0
@export var min_knockback: Vector2 = Vector2(0.01, 0.005)
@export var max_knockback: Vector2 = Vector2(0.03, 0.015)

@export_subgroup("Sounds")
## Path under res://, optionally comma-separated variants.
@export var sound_shoot: String = "third_party/kenney_fps/sounds/musket_placeholder.ogg"

@export_subgroup("Crosshair")
@export var crosshair: Texture2D
