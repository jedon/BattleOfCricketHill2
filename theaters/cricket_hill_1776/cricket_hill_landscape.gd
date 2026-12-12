class_name CricketHillLandscape
extends RefCounted
## Shared heightfield for Cricket Hill.
## Prefers baked USGS DEM (`DemHeightfield`); falls back to procedural bluff.
## Used by the voxel generator and decoration placers so shapes stay in sync.


static var _dem: DemHeightfield
static var _dem_checked: bool = false


static func _ensure_dem() -> void:
	if _dem_checked:
		return
	_dem_checked = true
	var dem := DemHeightfield.new()
	if dem.try_load():
		_dem = dem
	else:
		_dem = null
		push_warning("CricketHillLandscape: DEM missing — using procedural fallback")


static func uses_dem() -> bool:
	_ensure_dem()
	return _dem != null and _dem.ready


static func get_dem() -> DemHeightfield:
	_ensure_dem()
	return _dem


static func height_at(x: float, z: float) -> float:
	_ensure_dem()
	var h: float
	if _dem != null and _dem.ready:
		h = _dem.height_at(x, z)
	else:
		h = _procedural_height_at(x, z)
	return _apply_battery_earthworks(x, z, h)


static func sdf_at(x: float, y: float, z: float) -> float:
	# Approximate heightfield SDF (negative = solid).
	var h := height_at(x, z)
	var sdf := y - h

	# Soften steep faces a little so Transvoxel isn't razor-flat.
	var cliff_zone := smoothstep(-40.0, -10.0, z) * (1.0 - smoothstep(40.0, 120.0, z))
	if not uses_dem():
		cliff_zone = smoothstep(-75.0, -45.0, z) * (1.0 - smoothstep(-30.0, -5.0, z))
	if cliff_zone > 0.01:
		var face_noise := sin(x * 0.35 + y * 0.5) * 0.55 * cliff_zone
		sdf -= face_noise

	return sdf


static func _procedural_height_at(x: float, z: float) -> float:
	# Soft bay / anchorage floor (mostly underwater; open water mid-channel).
	var bay := -3.0 + sin(x * 0.018) * 0.55 + cos(z * 0.014) * 0.4

	# Near shelf / battery plateau inland (−Z); fades before open water.
	var near_inland := 1.0 - smoothstep(-35.0, -5.0, z)
	var near_width := 1.0 - smoothstep(55.0, 100.0, absf(x))
	var near_land := clampf(near_inland * near_width, 0.0, 1.0)

	var plateau := 12.5
	var cliff_face := smoothstep(-95.0, -55.0, z)
	var shelf := lerpf(plateau + 1.4, plateau, cliff_face)

	var toe := smoothstep(-55.0, -18.0, z)
	shelf = lerpf(shelf, 1.0, toe)

	var detail := (
		sin(x * 0.11) * cos(z * 0.09) * 1.0
		+ sin(x * 0.31 + z * 0.27) * 0.4
		+ cos(x * 0.07 - z * 0.13) * 0.55
	)

	var near_h := shelf + detail * 0.55

	var far_mask := smoothstep(85.0, 105.0, z) * (1.0 - smoothstep(130.0, 160.0, z))
	var far_width := 1.0 - smoothstep(70.0, 120.0, absf(x))
	var far_h := 14.0 + sin(x * 0.08) * 1.2 + cos(z * 0.05) * 0.8

	var h := lerpf(bay, near_h, near_land)
	h = lerpf(h, far_h, clampf(far_mask * far_width, 0.0, 1.0))
	return h


## Light 1776 earthworks on top of DEM (or procedural) shelf.
static func _apply_battery_earthworks(x: float, z: float, h: float) -> float:
	var out := h
	if not uses_dem():
		out += _parapet_ridge_at(x, z, 0.0, -58.0, 22.0, 1.05)
		out += _parapet_ridge_at(x, z, 0.0, -75.0, 12.0, 0.95)
		out = _flatten_platform(x, z, 0.0, -64.0, 22.0, 5.5, 12.65, out)
		out = _flatten_platform(x, z, 0.0, -80.0, 12.0, 5.0, 13.95, out)
		return out

	# DEM: NE bluff overlooking Milford Haven (+Z = north toward the island).
	out += _parapet_ridge_at(x, z, 110.0, 118.0, 28.0, 1.0)
	out += _parapet_ridge_at(x, z, 107.0, 104.0, 18.0, 0.9)
	var lower_target := _dem.height_at(110.0, 113.0) + 0.35
	var upper_target := _dem.height_at(107.0, 98.0) + 0.45
	out = _flatten_platform(x, z, 110.0, 113.0, 28.0, 6.0, lower_target, out)
	out = _flatten_platform(x, z, 107.0, 98.0, 16.0, 5.5, upper_target, out)
	return out


static func _parapet_ridge_at(
	x: float,
	z: float,
	cx: float,
	cz: float,
	half_w: float,
	height: float
) -> float:
	var along := 1.0 - smoothstep(0.9, 1.25, absf(x - cx) / maxf(half_w, 0.01))
	var dz := z - cz
	var across := exp(-dz * dz / 3.2)
	return along * across * height


static func _flatten_platform(
	x: float,
	z: float,
	cx: float,
	cz: float,
	half_w: float,
	half_d: float,
	target_h: float,
	h: float
) -> float:
	var wx := 1.0 - smoothstep(0.82, 1.18, absf(x - cx) / maxf(half_w, 0.01))
	var wz := 1.0 - smoothstep(0.82, 1.18, absf(z - cz) / maxf(half_d, 0.01))
	return lerpf(h, target_h, wx * wz)


## True on lower/upper terrepleins and parapets — keep trees/rocks off the gun line.
static func is_battery_keepout(x: float, z: float) -> bool:
	if uses_dem():
		if absf(x - 110.0) < 32.0 and z > 105.0 and z < 122.0:
			return true
		if absf(x - 107.0) < 20.0 and z > 90.0 and z < 106.0:
			return true
		return false
	if absf(x) < 24.0 and z > -70.0 and z < -55.0:
		return true
	if absf(x) < 14.0 and z > -86.0 and z < -72.0:
		return true
	return false
