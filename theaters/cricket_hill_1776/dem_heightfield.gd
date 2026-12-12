class_name DemHeightfield
extends RefCounted
## Loads baked USGS 3DEP heightmap (float32) + dem_meta.json for bilinear sampling.

const META_PATH := "res://assets/dem/cricket_hill/dem_meta.json"
const DEFAULT_EXAGGERATION := 2.25

var ready: bool = false
var exaggeration: float = DEFAULT_EXAGGERATION
var min_x: float = 0.0
var max_x: float = 0.0
var min_z: float = 0.0
var max_z: float = 0.0

var _samples: PackedFloat32Array = PackedFloat32Array()
var _width: int = 0
var _height: int = 0
var _mpp_x: float = 10.0
var _mpp_z: float = 10.0
var _sea: float = 0.0


func try_load() -> bool:
	if not FileAccess.file_exists(META_PATH):
		push_warning("DemHeightfield: missing %s" % META_PATH)
		return false

	var file := FileAccess.open(META_PATH, FileAccess.READ)
	if file == null:
		push_warning("DemHeightfield: cannot open meta")
		return false
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("DemHeightfield: invalid meta JSON")
		return false

	var meta: Dictionary = data
	var folder := META_PATH.get_base_dir()
	var image_name := str(meta.get("image", "heightmap.f32"))
	var bin_path := folder.path_join(image_name)
	if not FileAccess.file_exists(bin_path):
		push_warning("DemHeightfield: missing heightmap %s" % bin_path)
		return false

	_width = int(meta.get("width", 0))
	_height = int(meta.get("height", 0))
	if _width < 2 or _height < 2:
		push_warning("DemHeightfield: bad dimensions")
		return false

	var bin := FileAccess.open(bin_path, FileAccess.READ)
	if bin == null:
		return false
	var expected := _width * _height * 4
	var buf := bin.get_buffer(expected)
	bin.close()
	if buf.size() < expected:
		push_warning("DemHeightfield: heightmap truncated (%d < %d)" % [buf.size(), expected])
		return false

	_samples.resize(_width * _height)
	for i in _width * _height:
		_samples[i] = buf.decode_float(i * 4)

	min_x = float(meta.get("min_x", 0.0))
	max_x = float(meta.get("max_x", 0.0))
	min_z = float(meta.get("min_z", 0.0))
	max_z = float(meta.get("max_z", 0.0))
	_mpp_x = float(meta.get("meters_per_pixel_x", 10.0))
	_mpp_z = float(meta.get("meters_per_pixel_z", 10.0))
	_sea = float(meta.get("sea_level_meters", 0.0))
	exaggeration = float(meta.get("exaggeration", DEFAULT_EXAGGERATION))
	ready = true
	print("DemHeightfield: loaded %dx%d  X[%.0f,%.0f] Z[%.0f,%.0f] sea=%.2f exag=%.2f" % [
		_width, _height, min_x, max_x, min_z, max_z, _sea, exaggeration
	])
	return true


func height_at(x: float, z: float) -> float:
	var raw := _sample_raw(x, z)
	return (raw - _sea) * exaggeration


func bounds_aabb(pad_y: float = 40.0) -> AABB:
	var size := Vector3(max_x - min_x, pad_y * 2.0 + 80.0, max_z - min_z)
	return AABB(Vector3(min_x, -pad_y, min_z), size)


func _sample_raw(x: float, z: float) -> float:
	var fx := (x - min_x) / _mpp_x
	var fz := (z - min_z) / _mpp_z
	if fx < 0.0 or fz < 0.0 or fx > float(_width - 1) or fz > float(_height - 1):
		return _sea

	var x0 := int(floor(fx))
	var z0 := int(floor(fz))
	var x1 := mini(x0 + 1, _width - 1)
	var z1 := mini(z0 + 1, _height - 1)
	var tx := fx - float(x0)
	var tz := fz - float(z0)

	var v00 := _samples[z0 * _width + x0]
	var v10 := _samples[z0 * _width + x1]
	var v01 := _samples[z1 * _width + x0]
	var v11 := _samples[z1 * _width + x1]
	return lerpf(lerpf(v00, v10, tx), lerpf(v01, v11, tx), tz)
