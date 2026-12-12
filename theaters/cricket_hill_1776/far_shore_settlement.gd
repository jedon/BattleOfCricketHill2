class_name FarShoreSettlement
extends Node3D
## Sparse 1776 houses/sheds on Gwynn's Island (NE of Cricket Hill).

const HOUSE_SCENE := preload("res://theaters/cricket_hill_1776/period_house.tscn")

@export var house_count: int = 5


func _ready() -> void:
	# Local meters from Fort Cricket Hill: +X east, +Z north onto the island.
	var spots: Array = [
		Vector2(1180.0, 980.0),
		Vector2(1320.0, 1050.0),
		Vector2(1450.0, 1120.0),
		Vector2(1260.0, 1200.0),
		Vector2(1380.0, 1280.0),
	]
	for i in mini(house_count, spots.size()):
		var house: Node3D = HOUSE_SCENE.instantiate()
		house.name = "PeriodHouse_%d" % i
		add_child(house)
		var xz: Vector2 = spots[i]
		var h: float = CricketHillLandscape.height_at(xz.x, xz.y)
		# Prefer dry ground; nudge if DEM sample is water-flat.
		if h < 0.8:
			h = CricketHillLandscape.height_at(xz.x + 40.0, xz.y + 40.0)
		house.position = Vector3(xz.x, maxf(h, 0.5), xz.y)
		house.rotation.y = deg_to_rad(-25.0 + float(i) * 14.0)
		house.scale = Vector3.ONE * (0.85 + float(i % 3) * 0.08)
