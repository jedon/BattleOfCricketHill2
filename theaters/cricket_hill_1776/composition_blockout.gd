class_name CompositionBlockout
extends Node3D
## Temporary graybox matching cricket-hill-today.png proportions.
## Hide or free this node after landscape retarget is approved.

const SHELF_Z := -72.0
const SHELF_Y := 12.5
const WATER_Z_NEAR := -20.0
const WATER_Z_FAR := 95.0
const FAR_RIDGE_Z := 110.0
const FAR_RIDGE_Y := 14.0
const PLAY_X_HALF := 90.0

@export var show_blockout: bool = true

func _ready() -> void:
	if not show_blockout:
		visible = false
		return
	_build()

func _build() -> void:
	_add_box("NearShelf", Vector3(PLAY_X_HALF * 2.0, 1.0, 55.0), Vector3(0.0, SHELF_Y, SHELF_Z), Color(0.35, 0.55, 0.22))
	_add_box("WaterBand", Vector3(PLAY_X_HALF * 2.2, 0.2, WATER_Z_FAR - WATER_Z_NEAR), Vector3(0.0, 0.05, (WATER_Z_NEAR + WATER_Z_FAR) * 0.5), Color(0.25, 0.45, 0.55, 0.55))
	_add_box("FarRidge", Vector3(PLAY_X_HALF * 2.4, 8.0, 28.0), Vector3(0.0, FAR_RIDGE_Y * 0.5, FAR_RIDGE_Z), Color(0.18, 0.32, 0.14))
	var house_xs := [-48.0, -22.0, 8.0, 35.0, 58.0]
	for i in house_xs.size():
		_add_box("HousePad_%d" % i, Vector3(6.0, 5.0, 5.0), Vector3(house_xs[i], FAR_RIDGE_Y + 1.5, FAR_RIDGE_Z - 4.0), Color(0.75, 0.72, 0.65))
	var cam := Camera3D.new()
	cam.name = "ReferenceCamera"
	cam.current = false
	add_child(cam)
	cam.global_position = Vector3(0.0, SHELF_Y + 1.6, SHELF_Z - 6.0)
	cam.look_at(Vector3(0.0, 4.0, 55.0), Vector3.UP)

func _add_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
