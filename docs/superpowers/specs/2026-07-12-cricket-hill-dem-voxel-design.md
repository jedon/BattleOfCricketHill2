# Cricket Hill — USGS DEM → Voxel Terrain Design

**Date:** 2026-07-12  
**Engine:** Godot 4.6 + Voxel Tools module (`tools/godot-voxel/`)  
**Theater:** `theaters/cricket_hill_1776/`  
**Related:** `2026-07-12-voxel-diggable-shore-design.md`, `2026-07-12-cricket-hill-photo-composition-design.md`, `terrain_notes.md`

---

## 1. Vision

Replace the procedural bluff/bay heightfield with **real USGS 3DEP elevation** for Mathews mainland + full Gwynn's Island, driving the existing **voxel** shore (`CricketHillGenerator` SDF + dig + materials).

**Success test:** From the battery shelf, the player sees a recognizable Chesapeake layout (mainland shore, Milford Haven, Gwynn's Island) with a readable bluff at modest exaggeration; cannon dig still works.

---

## 2. Decisions

| Topic | Decision |
|-------|----------|
| DEM source | Download USGS 3DEP as part of this work |
| Crop | Wide: Mathews mainland + full Gwynn's Island anchorage |
| Vertical exaggeration | Modest **2–2.5×** after sea-level align |
| Battery earthworks | Raw DEM shelf + **light procedural berms/pads** on top |
| Pipeline | Offline bake → heightmap Image + meta → sample in `CricketHillLandscape.height_at` |
| Ground system | Voxel-only (no Terrain3D dual ground) |
| Missing DEM fallback | Keep current procedural landscape so the project boots |

---

## 3. Geographic crop & world alignment

**Anchor:** Fort Cricket Hill ≈ `37.4875°N, 76.3061°W` — battery shelf origin looking toward Gwynn's Island across Milford Haven.

**Starting WGS84 bbox (tune during import):** ~`37.46–37.53°N`, `76.34–76.26°W` so mainland + entire island fit.

**Mapping:**
1. Reproject DEM to a local metric grid (UTM zone 18N or equivalent)
2. Place the battery site at the theater origin convention (document final -Z/+Z look direction in meta)
3. Shift elevations so local mean sea level ≈ **game y = 0** before exaggeration
4. Apply **2.0–2.5×** vertical exaggeration uniformly

**Meta resource fields (`dem_meta.tres`):**
- `origin_lat`, `origin_lon`
- `meters_per_pixel` (or pixel size X/Z)
- `sea_level_meters` (raw DEM value treated as MSL)
- `exaggeration` (default 2.25)
- `image_size` (width, height)
- `world_origin_xz` / battery UV or world offset used when sampling
- Optional: `bbox_wgs84` for re-download

---

## 4. Offline import pipeline

**Script:** `scripts/import_usgs_dem.ps1` (and/or Python helper) that:

1. Downloads / fetches 3DEP elevation for the bbox (USGS National Map / The National Map Elevation API or equivalent bulk GeoTIFF)
2. Crops and reprojects to a metric local grid
3. Bakes a Godot-friendly heightmap (`EXR` preferred for float heights, or 16-bit PNG + scale in meta)
4. Writes `dem_meta.tres` (or JSON converted to Resource) beside the image
5. Outputs under `assets/dem/cricket_hill/` (or `theaters/cricket_hill_1776/dem/`)

**Checked-in artifacts:** Baked heightmap + meta are present in the repo so play does **not** require a live USGS call. Re-run the script only when refreshing the DEM.

**Licensing note:** USGS 3DEP is public domain; keep a short attribution line in `terrain_notes.md`.

---

## 5. Runtime architecture

```
USGS GeoTIFF (offline)
    → bake heightmap + dem_meta
        → CricketHillLandscape.height_at (bilinear sample + MSL + exaggeration + berms)
            → CricketHillGenerator SDF blocks
            → ShoreDecor / FarShoreSettlement / BatteryPads snap
            → TerrainDig unchanged
```

### `CricketHillLandscape`
- If DEM image + meta load successfully: `height_at` = DEM sample path
- Else: existing procedural heightfield (fallback)
- Berms: keep `_berm` (or equivalent) at battery pad world positions on top of DEM height
- `sdf_at`: remains approximate heightfield SDF (`y - height`) with optional soft cliff noise only where slope is steep

### `diggable_shore.gd`
- Still assigns `CricketHillGenerator`
- Expand `VoxelTerrain.bounds` to cover the wide DEM crop (exact AABB from meta / meters extent)
- Materials, dig bridge, decor wiring unchanged in role

### Theater markers & props
- Re-snap `BatteryPads`, `PlayerSpawn`, `Anchorage`, `FarShoreSettlement`, decor using DEM `height_at`
- Water plane stays at `y = 0`
- Photo-composition blockout remains optional/hidden; DEM shape supersedes procedural photo-matched math

---

## 6. Explicitly out of scope

- Terrain3D (or any second ground mesh) as the playable surface
- In-editor full GIS suite
- Photoreal / mirror-flat water
- Historical reconstruction of 1776 earthworks beyond light berms
- Live streaming DEM at runtime

---

## 7. Verification checklist

- [ ] Offline import produces heightmap + meta for the wide bbox
- [ ] Game runs with DEM loaded; mainland + full Gwynn's Island readable from battery / order cam
- [ ] Bluff readable at ~2–2.5× exaggeration; water aligns at y=0
- [ ] Guns sit on DEM shelf with light berms; dig carves lasting craters
- [ ] Decor / settlement sit on DEM heights without floating
- [ ] Missing DEM falls back to procedural landscape without crash
- [ ] `terrain_notes.md` documents path, exaggeration, attribution, re-import command

---

## 8. Files likely touched (implementation plan will detail)

| Area | Likely paths |
|------|----------------|
| Import | `scripts/import_usgs_dem.ps1`, optional `scripts/dem/*.py` |
| Assets | `assets/dem/cricket_hill/` (heightmap + meta) |
| Landscape | `cricket_hill_landscape.gd` (+ small DEM sampler helper if needed) |
| Shore | `diggable_shore.gd` (bounds) |
| Theater | `theater_root.tscn` / marker positions as needed |
| Notes | `terrain_notes.md` |
| Specs | this document |
