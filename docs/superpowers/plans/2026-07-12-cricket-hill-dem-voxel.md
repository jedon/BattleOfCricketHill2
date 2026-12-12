# Cricket Hill DEM → Voxel Terrain Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Download USGS 3DEP for Mathews + Gwynn's Island, bake a heightmap, and drive voxel terrain via `CricketHillLandscape.height_at` with MSL align, 2.25× exaggeration, and light battery berms.

**Architecture:** Offline Python import (`seamless-3dep` + numpy) writes `assets/dem/cricket_hill/heightmap.exr` + `dem_meta.json`. Runtime GDScript loads the image/meta, bilinear-samples in local meters (origin = Fort Cricket Hill; +X east, +Z north toward island), falls back to procedural landscape if missing. Dig/generator keep using `height_at`/`sdf_at`.

**Tech Stack:** Python 3, seamless-3dep, numpy, Pillow/imageio or OpenEXR-via-png16 fallback; Godot 4.6 + Voxel Tools; GDScript.

**Spec:** `docs/superpowers/specs/2026-07-12-cricket-hill-dem-voxel-design.md`  
**Working directory:** `G:\Programming\BattleOfCricketHill2`  
**Commits:** Do not git commit unless the user asks.

---

## File map

| File | Responsibility |
|------|----------------|
| `scripts/dem/import_usgs_dem.py` | Download 3DEP, reproject/bake heightmap + meta JSON |
| `scripts/import_usgs_dem.ps1` | venv/deps + run Python importer |
| `assets/dem/cricket_hill/heightmap.png` | 16-bit (or float-as-RGB) heightmap |
| `assets/dem/cricket_hill/dem_meta.json` | Bounds, MSL, m/px, exaggeration, origin |
| `theaters/cricket_hill_1776/dem_meta.gd` | Resource/loader for meta + image |
| `theaters/cricket_hill_1776/cricket_hill_landscape.gd` | DEM sample + berms + procedural fallback |
| `theaters/cricket_hill_1776/diggable_shore.gd` | Expand voxel bounds from DEM extent |
| `theaters/cricket_hill_1776/theater_root.tscn` | Markers snapped for DEM orientation |
| `theaters/cricket_hill_1776/terrain_notes.md` | Document DEM pipeline |

### World convention

- Geographic origin: `37.4875°N, 76.30611°W` (Fort Cricket Hill)
- Game: `+X` = east meters, `+Z` = north meters (toward Gwynn's Island)
- Water / MSL → `y = 0` before exaggeration
- Default exaggeration: `2.25`

### Bbox (west, south, east, north)

```
(-76.34, 37.46, -76.26, 37.53)
```

---

### Task 1: Offline DEM import script

**Files:**
- Create: `scripts/dem/import_usgs_dem.py`
- Create: `scripts/import_usgs_dem.ps1`
- Create: `scripts/dem/requirements.txt`

- [ ] **Step 1: requirements.txt**

```
seamless-3dep>=0.4.0
numpy>=1.26
Pillow>=10.0
rasterio>=1.3
```

(If rasterio is painful on Windows, fall back to seamless_3dep `tiffs_to_da` + numpy only and write PNG16.)

- [ ] **Step 2: Python importer**

Download with `seamless_3dep.get_dem(bbox, out_dir, res=10)`, mosaic to array, compute:

- `origin_lat`, `origin_lon` = 37.4875, -76.30611
- Local meters via equirectangular or UTM 18N
- Crop/resample onto a regular grid covering the bbox in local meters
- `sea_level_meters` = median of near-shore water samples or percentile of low values (document choice; use ~0–1 m NAVD88 coastal, or mode of values below 0.5m)
- Store raw heights in meters; write 16-bit PNG where `pixel = clamp((h - h_min) / (h_max - h_min) * 65535)` and put `h_min`/`h_max` in meta
- Write `dem_meta.json`:

```json
{
  "origin_lat": 37.4875,
  "origin_lon": -76.30611,
  "bbox_wgs84": [-76.34, 37.46, -76.26, 37.53],
  "meters_per_pixel_x": 10.0,
  "meters_per_pixel_z": 10.0,
  "min_x": -400.0,
  "max_x": 400.0,
  "min_z": -400.0,
  "max_z": 800.0,
  "h_min": -2.0,
  "h_max": 25.0,
  "sea_level_meters": 0.0,
  "exaggeration": 2.25,
  "image": "heightmap.png",
  "attribution": "USGS 3DEP (public domain)"
}
```

Exact min/max XZ come from the reprojection of the bbox around the origin.

- [ ] **Step 3: PowerShell wrapper**

```powershell
# scripts/import_usgs_dem.ps1
$Root = Split-Path $PSScriptRoot -Parent
if (-not $Root) { $Root = (Resolve-Path "$PSScriptRoot\..").Path }
# Actually: script is in scripts/, so root is parent
$Root = Resolve-Path (Join-Path $PSScriptRoot "..")
$Venv = Join-Path $Root ".venv-dem"
python -m venv $Venv
& "$Venv\Scripts\pip.exe" install -r (Join-Path $PSScriptRoot "dem\requirements.txt")
& "$Venv\Scripts\python.exe" (Join-Path $PSScriptRoot "dem\import_usgs_dem.py") --out (Join-Path $Root "assets\dem\cricket_hill")
```

- [ ] **Step 4: Run importer** and confirm `assets/dem/cricket_hill/heightmap.png` + `dem_meta.json` exist.

Do not commit unless asked.

---

### Task 2: DEM loader + landscape sampling

**Files:**
- Create: `theaters/cricket_hill_1776/dem_heightfield.gd`
- Modify: `theaters/cricket_hill_1776/cricket_hill_landscape.gd`

- [ ] **Step 1: `dem_heightfield.gd`**

```gdscript
class_name DemHeightfield
extends RefCounted
## Loads baked USGS DEM heightmap + meta; bilinear sample in game XZ meters.

const META_PATH := "res://assets/dem/cricket_hill/dem_meta.json"
const DEFAULT_EXAGGERATION := 2.25

var ready: bool = false
var exaggeration: float = DEFAULT_EXAGGERATION
var _img: Image
var _min_x: float
var _min_z: float
var _mpp_x: float
var _mpp_z: float
var _h_min: float
var _h_max: float
var _sea: float
var _w: int
var _h: int

func try_load() -> bool:
	if not FileAccess.file_exists(META_PATH):
		return false
	var f := FileAccess.open(META_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var folder := META_PATH.get_base_dir()
	var img_path: String = str(folder.path_join(str(data.get("image", "heightmap.png"))))
	_img = Image.load_from_file(ProjectSettings.globalize_path(img_path))
	# Prefer ResourceLoader if import exists:
	if _img == null:
		var tex := load(img_path) as Texture2D
		if tex:
			_img = tex.get_image()
	if _img == null:
		return false
	_img.convert(Image.FORMAT_RF) # or keep L8/RGBA and decode from 16-bit via r+g
	# For PNG16 stored as RGBA8 grayscale pair: decode in _sample_raw
	_w = _img.get_width()
	_h = _img.get_height()
	_min_x = float(data.get("min_x", -400.0))
	_min_z = float(data.get("min_z", -400.0))
	_mpp_x = float(data.get("meters_per_pixel_x", 10.0))
	_mpp_z = float(data.get("meters_per_pixel_z", 10.0))
	_h_min = float(data.get("h_min", 0.0))
	_h_max = float(data.get("h_max", 30.0))
	_sea = float(data.get("sea_level_meters", 0.0))
	exaggeration = float(data.get("exaggeration", DEFAULT_EXAGGERATION))
	ready = true
	return true

func height_at(x: float, z: float) -> float:
	# bilinear raw meters, then (raw - sea) * exaggeration
	...
```

Decode convention must match the Python writer (document both sides: e.g. 16-bit in R+G of RGBA8, or Godot imports PNG as Image FORMAT_L8 — prefer writing a simple `.res` Image or EXR if Godot loads it; if EXR hard, use raw `.bin` float32 + width/height in meta).

**Preferred simple bake for Godot without import pain:** write `heightmap.bin` float32 row-major + meta dimensions; GDScript `FileAccess.get_buffer` + encode. Avoid PNG bit-depth fights.

Update Python to also/prefer:

```
heightmap.f32  # float32 raw meters, row-major, size width*height
```

meta: `"image": "heightmap.f32", "width": W, "height": H`

- [ ] **Step 2: Wire `CricketHillLandscape`**

```gdscript
static var _dem: DemHeightfield
static var _dem_checked: bool = false

static func _ensure_dem() -> void:
	if _dem_checked:
		return
	_dem_checked = true
	_dem = DemHeightfield.new()
	if not _dem.try_load():
		_dem = null

static func height_at(x: float, z: float) -> float:
	_ensure_dem()
	var h: float
	if _dem != null and _dem.ready:
		h = _dem.height_at(x, z)
	else:
		h = _procedural_height_at(x, z)
	# Light berms / platforms on top (battery)
	h = _apply_battery_earthworks(x, z, h)
	return h
```

Rename current body to `_procedural_height_at`. `_apply_battery_earthworks` uses existing parapet/platform helpers but **relative to DEM**: flatten platforms to `dem_h + small` or absolute targets near DEM height at pad centers — prefer:

```gdscript
var base := dem_or_proc_height_without_earthworks
# parapet ridges as additive bumps
# flatten platforms to max(base, target) blended — target = height_at_pad + 0.2
```

Keep `is_battery_keepout` near world battery pads (update coords in Task 3).

- [ ] **Step 3: Quick check** — with DEM present, `height_at(0,0)` near exaggerated shelf; water samples near 0.

---

### Task 3: Voxel bounds + theater markers

**Files:**
- Modify: `diggable_shore.gd`
- Modify: `theater_root.tscn`
- Modify: `far_shore_settlement.gd` / `shore_decor.gd` ranges if needed
- Modify: `main.gd` battery spawn positions if hardcoded

- [ ] **Step 1: Bounds from meta**

In `diggable_shore.gd`, after load (or hardcode from known meta once baked):

```gdscript
# Example after bake — replace with values from dem_meta.json
terrain.bounds = AABB(Vector3(min_x, -40, min_z), Vector3(max_x - min_x, 100, max_z - min_z))
```

Optionally load JSON once in DiggableShore.

- [ ] **Step 2: Markers**

With origin at Cricket Hill and +Z north:

- `BatteryPads` near `(0, y, -20..0)` facing +Z (island)
- `PlayerSpawn` slightly inland (−Z)
- `Anchorage` over water toward island (+Z)
- `FarShoreSettlement` houses on island (+Z large)
- Update `is_battery_keepout` and earthwork centers to match new pad positions
- Update `shore_decor` tree ranges for mainland (−Z) and island (+Z)

- [ ] **Step 3: Run game** (`.\scripts\run-game.ps1`) smoke: terrain generates, no crash, dig works.

---

### Task 4: Docs

**Files:**
- Modify: `terrain_notes.md`
- Modify: plan checkboxes as done

Document: attribution, re-import command `.\scripts\import_usgs_dem.ps1`, exaggeration 2.25, world axes, fallback behavior.

---

## Spec coverage

| Spec item | Task |
|-----------|------|
| USGS download | 1 |
| Wide crop | 1 |
| Bake + meta checked in | 1 |
| height_at DEM sample | 2 |
| MSL + 2–2.5× | 1–2 |
| Light berms | 2 |
| Expand voxel bounds | 3 |
| Markers / decor snap | 3 |
| Fallback procedural | 2 |
| terrain_notes | 4 |
