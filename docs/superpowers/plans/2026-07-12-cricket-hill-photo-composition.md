# Cricket Hill Photo Composition Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reshape the Cricket Hill theater so the default battery view matches `assets/reference/cricket-hill-today.png` without modern elements (1776-stripped).

**Architecture:** Composition blockout first (near shelf / water band / far bank + `ReferenceCamera`), then retarget `CricketHillLandscape` and markers onto that silhouette, dress with hybrid grass + period far-shore settlement, retune stylized water/sky. Dig and combat systems stay; only ground shape and look change.

**Tech Stack:** Godot 4.6 + Voxel Tools module, GDScript, existing Tree3D / MultiMesh decor, stylized water shader.

**Spec:** `docs/superpowers/specs/2026-07-12-cricket-hill-photo-composition-design.md`  
**Reference:** `assets/reference/cricket-hill-today.png`  
**Working directory:** `G:\Programming\BattleOfCricketHill2`  
**Commits:** Do **not** git commit unless the user explicitly asks. Implement and verify only.

---

## File map

| File | Responsibility |
|------|----------------|
| `theaters/cricket_hill_1776/composition_blockout.gd` | Builds graybox shelf, water extents, far ridge, placeholder houses; exposes `reference_camera` |
| `theaters/cricket_hill_1776/composition_blockout.tscn` | Scene root for blockout |
| `theaters/cricket_hill_1776/far_shore_settlement.gd` | Places 3–6 period house/shed meshes on far bank |
| `theaters/cricket_hill_1776/far_shore_settlement.tscn` | Settlement scene |
| `theaters/cricket_hill_1776/period_house.tscn` | One reusable simple wooden house (box + roof) |
| `theaters/cricket_hill_1776/cricket_hill_landscape.gd` | Heightfield matching photo composition |
| `theaters/cricket_hill_1776/diggable_shore.gd` | Brighter lawn grass colors; voxel_bounds if needed |
| `theaters/cricket_hill_1776/shore_decor.gd` | Trees on near shelf + far bank; ranges updated |
| `theaters/cricket_hill_1776/water.tscn` | Photo-tuned water colors |
| `theaters/cricket_hill_1776/theater_root.tscn` | Wire blockout/settlement; sky; BatteryPads/Anchorage/PlayerSpawn; hide blockout when done |
| `theaters/cricket_hill_1776/terrain_notes.md` | Document photo-composition pass |

### Target composition constants (shared)

Use these numbers everywhere so blockout and landscape agree. Coordinate system matches current theater: **−Z inland (battery), +Z open water / far bank**.

```gdscript
# Photo composition targets (meters)
const SHELF_Z := -72.0          # battery shelf centerline
const SHELF_Y := 12.5           # open green shelf height
const WATER_Z_NEAR := -20.0     # near water edge (marsh toe)
const WATER_Z_FAR := 95.0       # far bank waterline
const FAR_RIDGE_Z := 110.0      # wooded far bank ridge
const FAR_RIDGE_Y := 14.0       # far bank height
const BAY_FLOOR_Y := -3.0
const PLAY_X_HALF := 90.0       # ±X playable width
```

Default `ReferenceCamera` pose (battery looking across water toward far bank):

```gdscript
# Position on shelf looking +Z
position = Vector3(0.0, SHELF_Y + 1.6, SHELF_Z - 6.0)
# Look at far bank mid-water
look_at(Vector3(0.0, 4.0, 55.0), Vector3.UP)
```

---

### Task 1: Composition blockout + ReferenceCamera

**Files:**
- Create: `theaters/cricket_hill_1776/composition_blockout.gd`
- Create: `theaters/cricket_hill_1776/composition_blockout.tscn`
- Modify: `theaters/cricket_hill_1776/theater_root.tscn` (instance blockout only; do not change water/sky/pads yet)

- [ ] **Step 1: Create `composition_blockout.gd`**

```gdscript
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
	# Placeholder period houses (boxes) on far ridge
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
```

- [ ] **Step 2: Create `composition_blockout.tscn`**

Minimal scene: root `Node3D` named `CompositionBlockout` with script `composition_blockout.gd`.

- [ ] **Step 3: Instance under `theater_root.tscn`**

Add ext_resource and child after `DiggableShore`:

```
[node name="CompositionBlockout" parent="." instance=ExtResource("...composition_blockout.tscn")]
```

- [ ] **Step 4: Verify**

Open theater in editor or run project; confirm `CompositionBlockout/ReferenceCamera` exists and graybox shows near shelf / water band / far ridge / 5 house pads. Do not commit.

---

### Task 2: Retarget landscape heightfield

**Files:**
- Modify: `theaters/cricket_hill_1776/cricket_hill_landscape.gd`
- Modify: `theaters/cricket_hill_1776/diggable_shore.gd` (`voxel_bounds` only if needed)

- [ ] **Step 1: Replace `height_at` to match composition constants**

Near shelf around `z ≈ -72` at `y ≈ 12.5`, open water from `z ≈ -20` to `z ≈ 95`, far bank rise near `z ≈ 110` at `y ≈ 14`. Keep berms near battery pads. Keep SDF soft cliff. Example structure:

```gdscript
static func height_at(x: float, z: float) -> float:
	var bay := -3.0 + sin(x * 0.018) * 0.55 + cos(z * 0.014) * 0.4

	# Near bluff / battery shelf (−Z)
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
	var berm_l := _berm(x, z, -12.0, -72.0)
	var berm_r := _berm(x, z, 12.0, -72.0)
	var near_h := shelf + detail * 0.75 + berm_l + berm_r

	# Far bank (+Z) — wooded ridge across the water
	var far_mask := smoothstep(85.0, 105.0, z) * (1.0 - smoothstep(130.0, 160.0, z))
	var far_width := 1.0 - smoothstep(70.0, 120.0, absf(x))
	var far_h := 14.0 + sin(x * 0.08) * 1.2 + cos(z * 0.05) * 0.8

	var h := lerpf(bay, near_h, near_land)
	h = lerpf(h, far_h, clampf(far_mask * far_width, 0.0, 1.0))
	return h
```

Keep `sdf_at` and `_berm` unless cliff soft zone needs a small z retune for the new lip.

- [ ] **Step 2: Expand `voxel_bounds` if far bank is outside current AABB**

Current: `AABB(Vector3(-160, -24, -180), Vector3(320, 64, 360))` → z from −180 to +180. Far ridge at z=110 is inside. If you push ridge past +180, expand size.z. Prefer leaving bounds unless needed.

- [ ] **Step 3: Verify**

`CricketHillLandscape.height_at(0, -72)` ≈ 12–14; `height_at(0, 40)` underwater/near 0; `height_at(0, 110)` ≈ 12–16. Quick check via Godot or a tiny editor script / print. Do not commit.

---

### Task 3: Photo-tune water + sky

**Files:**
- Modify: `theaters/cricket_hill_1776/water.tscn`
- Modify: `theaters/cricket_hill_1776/theater_root.tscn` (WorldEnvironment / Sun only)

- [ ] **Step 1: Retune water toward photo blue-grey**

In `water.tscn` shader params, set approximately:

```
base_tint_color = Color(0.28, 0.42, 0.48, 1)
deep_color = Color(0.05, 0.14, 0.20, 1)
underwater_fog_color = Color(0.04, 0.12, 0.18, 1)
sea_choppy = 2.4
sea_height = 0.28
```

Keep stylized waves (not mirror-flat).

- [ ] **Step 2: Pale midday sky**

In `theater_root.tscn` ProceduralSkyMaterial:

```
sky_top_color = Color(0.45, 0.68, 0.92, 1)
sky_horizon_color = Color(0.78, 0.84, 0.88, 1)
```

Keep sun energy ~1.45; slight warm light_color is fine.

- [ ] **Step 3: Verify** visually when game runs. Do not commit.

---

### Task 4: Period far-shore settlement

**Files:**
- Create: `theaters/cricket_hill_1776/period_house.tscn`
- Create: `theaters/cricket_hill_1776/far_shore_settlement.gd`
- Create: `theaters/cricket_hill_1776/far_shore_settlement.tscn`
- Modify: `theaters/cricket_hill_1776/theater_root.tscn` (instance settlement)
- Modify: `theaters/cricket_hill_1776/shore_decor.gd` (far-bank tree scatter)

- [ ] **Step 1: `period_house.tscn`**

Simple Node3D with:
- Body: `BoxMesh` ~ `(6, 4, 5)`, material weathered wood `Color(0.55, 0.45, 0.32)` or whitewash `Color(0.85, 0.84, 0.78)` (export or two scene variants — one whitewash, one wood is enough via script tint)
- Roof: `BoxMesh` or prism approx `(7, 1.2, 6)` angled/dark `Color(0.25, 0.22, 0.18)`, y ≈ 3.2

No interiors. No modern details.

- [ ] **Step 2: `far_shore_settlement.gd`**

```gdscript
class_name FarShoreSettlement
extends Node3D
## Sparse 1776 houses/sheds on the far bank.

const HOUSE_SCENE := preload("res://theaters/cricket_hill_1776/period_house.tscn")
const FAR_RIDGE_Z := 110.0

@export var house_count: int = 5

func _ready() -> void:
	var xs := [-48.0, -22.0, 8.0, 35.0, 58.0]
	for i in mini(house_count, xs.size()):
		var house: Node3D = HOUSE_SCENE.instantiate()
		house.name = "PeriodHouse_%d" % i
		add_child(house)
		var x: float = xs[i]
		var z: float = FAR_RIDGE_Z - 4.0 + float(i % 2) * 3.0
		var h: float = CricketHillLandscape.height_at(x, z)
		house.position = Vector3(x, h, z)
		house.rotation.y = deg_to_rad(-15.0 + float(i) * 12.0)
		house.scale = Vector3.ONE * (0.85 + float(i % 3) * 0.08)
```

- [ ] **Step 3: Wire scene into `theater_root.tscn`**

- [ ] **Step 4: Extend `shore_decor.gd` `_spawn_trees`**

After existing near-shelf trees, add a second pass (or widen ranges) placing ~40–60 pines on far bank:

```gdscript
# Far bank trees
var x := rng.randf_range(-80.0, 80.0)
var z := rng.randf_range(95.0, 130.0)
var h := CricketHillLandscape.height_at(x, z)
if h < 8.0:
	continue
```

Increase `tree_count` default to ~70 or keep separate `far_tree_count := 45`.

- [ ] **Step 5: Verify** houses sit on far ridge, half-buried visually among trees. Do not commit.

---

### Task 5: Hybrid near-ground look + marker reconnect + hide blockout

**Files:**
- Modify: `theaters/cricket_hill_1776/diggable_shore.gd` (brighter lawn grass)
- Modify: `theaters/cricket_hill_1776/theater_root.tscn` (`BatteryPads`, `PlayerSpawn`, `Anchorage`; blockout `show_blockout=false` or remove)
- Modify: `theaters/cricket_hill_1776/terrain_notes.md`

- [ ] **Step 1: Brighter lawn-like grass mid-distance**

In `_configure_terrain`:

```gdscript
mat.set_shader_parameter("grass_color_a", Color(0.28, 0.48, 0.18))
mat.set_shader_parameter("grass_color_b", Color(0.42, 0.58, 0.22))
```

Keep dirt/sand for battery berms and toe. Berms in landscape already provide up-close earthwork read.

- [ ] **Step 2: Align markers to shelf**

```
BatteryPads: y = CricketHillLandscape.height_at(0,-72) ≈ 12.5–13.5, z = -72
PlayerSpawn: slightly inland of pads (z ≈ -78), y = height + 0.6
Anchorage: center over water band, e.g. (0, 0, 40) with patrols in z 20–70
```

Ensure gun pads still use `_berm` centers (−12/−72 and 12/−72).

- [ ] **Step 3: Hide blockout**

Set `CompositionBlockout.show_blockout = false` in the theater instance (or `visible = false`). Keep scene for future A/B; do not delete files.

- [ ] **Step 4: Update `terrain_notes.md`**

Add a short section: photo reference path, composition constants, blockout hidden after retarget, far-shore settlement.

- [ ] **Step 5: End-to-end verify**

Run `.\scripts\run-game.ps1`. Checklist:
- Battery view: open green shelf, wide water, wooded far bank with period houses
- No modern props
- Dig still works near guns
- Guns spawn; ships patrol
- Blockout not visible

Do not commit unless user asks.

---

## Parallelism notes for controllers

- **Safe parallel:** Task 1 (new blockout files only) ∥ Task 3 water.tscn-only (defer theater_root sky until merge) ∥ Task 4 `period_house.tscn` creation only  
- **Sequential:** Landscape (Task 2) after composition numbers locked; theater_root merges; Task 5 last  
- Prefer one writer per file; merge theater_root in a single final pass if parallel agents touched scenes

## Spec coverage

| Spec requirement | Task |
|------------------|------|
| Photo silhouette match | 1, 2 |
| Remove modern elements | 1, 4, 5 (no modern props added) |
| Sparse period far shore | 4 |
| Hybrid near ground | 2 berms + 5 grass |
| Stylized water photo-tuned | 3 |
| Reshape playable volume | 2, 5 markers |
| Blockout first | 1 then 2 |
| Dig/guns/ships still work | 5 |
| Hide blockout | 5 |
| terrain notes | 5 |
