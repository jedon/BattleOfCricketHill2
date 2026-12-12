class_name ProceduralHull
extends Node3D
## Cheap stand-in ship visuals (boxes + mast + sail planes). Use for fleet fillers.

enum SizeClass { SMALL, MEDIUM, FRIGATE }

@export var size_class: SizeClass = SizeClass.SMALL


func _ready() -> void:
	_build()


func _build() -> void:
	var hull_size: Vector3
	var mast_h: float
	var sail_w: float
	var sail_h: float
	var hull_color: Color
	match size_class:
		SizeClass.SMALL:
			hull_size = Vector3(2.0, 1.1, 5.5)
			mast_h = 4.5
			sail_w = 2.2
			sail_h = 2.8
			hull_color = Color(0.45, 0.33, 0.2)
		SizeClass.MEDIUM:
			hull_size = Vector3(3.2, 1.6, 9.0)
			mast_h = 7.0
			sail_w = 3.5
			sail_h = 4.2
			hull_color = Color(0.42, 0.3, 0.18)
		SizeClass.FRIGATE:
			hull_size = Vector3(8.0, 4.0, 28.0)
			mast_h = 16.0
			sail_w = 10.0
			sail_h = 9.0
			hull_color = Color(0.34, 0.24, 0.15)

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = hull_color
	hull_mat.roughness = 0.92

	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.86, 0.83, 0.74)
	sail_mat.roughness = 0.95
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = Color(0.28, 0.2, 0.12)
	mast_mat.roughness = 0.9

	var hull := MeshInstance3D.new()
	hull.name = "HullMesh"
	var box := BoxMesh.new()
	box.size = hull_size
	hull.mesh = box
	hull.material_override = hull_mat
	hull.position = Vector3(0.0, hull_size.y * 0.45, 0.0)
	add_child(hull)

	# Slight bow taper cue (second smaller box forward).
	var bow := MeshInstance3D.new()
	bow.name = "Bow"
	var bow_box := BoxMesh.new()
	bow_box.size = Vector3(hull_size.x * 0.7, hull_size.y * 0.75, hull_size.z * 0.22)
	bow.mesh = bow_box
	bow.material_override = hull_mat
	bow.position = Vector3(0.0, hull_size.y * 0.4, -hull_size.z * 0.42)
	add_child(bow)

	var mast_count := 1 if size_class == SizeClass.SMALL else (2 if size_class == SizeClass.MEDIUM else 3)
	for i in mast_count:
		var t := 0.0 if mast_count == 1 else lerpf(-0.28, 0.28, float(i) / float(mast_count - 1))
		var mast := MeshInstance3D.new()
		mast.name = "Mast_%d" % i
		var mast_mesh := BoxMesh.new()
		mast_mesh.size = Vector3(hull_size.x * 0.08, mast_h, hull_size.x * 0.08)
		mast.mesh = mast_mesh
		mast.material_override = mast_mat
		mast.position = Vector3(0.0, hull_size.y * 0.7 + mast_h * 0.5, hull_size.z * t)
		add_child(mast)

		var sail := MeshInstance3D.new()
		sail.name = "Sail_%d" % i
		var sail_mesh := BoxMesh.new()
		sail_mesh.size = Vector3(sail_w, sail_h, 0.08)
		sail.mesh = sail_mesh
		sail.material_override = sail_mat
		sail.position = Vector3(0.0, hull_size.y * 0.85 + mast_h * 0.55, hull_size.z * t)
		add_child(sail)
