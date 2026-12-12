class_name ShipBroadside
extends RefCounted
## Builds a port-side battery of light ship guns aimed outboard (-X).


static func install(ship: Node3D, gun_count: int, half_length: float, beam: float, deck_y: float, pound: int = 6) -> void:
	if ship == null or gun_count <= 0:
		return

	var weapons := ship.get_node_or_null("Weapons") as Node3D
	if weapons == null:
		weapons = Node3D.new()
		weapons.name = "Weapons"
		ship.add_child(weapons)
	else:
		while weapons.get_child_count() > 0:
			var child := weapons.get_child(0)
			weapons.remove_child(child)
			child.free()

	var spacing := (half_length * 1.6) / float(maxi(gun_count - 1, 1))
	var start_z := -half_length * 0.8
	for i in gun_count:
		var gun := WeaponStation.new()
		gun.name = "PortGun_%d" % i
		gun.kind = WeaponStation.Kind.CANNON
		gun.player_usable = false
		gun.pound_rating = pound
		gun.yaw_limit = 22.0
		gun.pitch_limit = 12.0
		gun.aim_lerp_speed = 8.0
		# Rotate so gun local -Z points outboard (port / -X on the hull).
		gun.position = Vector3(-beam * 0.48, deck_y, start_z + float(i) * spacing)
		gun.rotation.y = PI * 0.5
		weapons.add_child(gun)

		var muzzle := Marker3D.new()
		muzzle.name = "Muzzle"
		gun.add_child(muzzle)
		muzzle.position = Vector3(0.0, 0.0, -1.4)
		muzzle.rotation = Vector3.ZERO
		gun.muzzle = muzzle
		gun.capture_base_yaw()
		gun.begin_staggered_reload()
