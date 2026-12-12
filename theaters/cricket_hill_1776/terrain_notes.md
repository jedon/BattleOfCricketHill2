# Cricket Hill 1776 — Terrain Pipeline Notes

Playable volume: **Cricket Hill shore battery** overlooking the **Gwynn's Island** anchorage (1776).

## Current: USGS DEM → voxel shore

- **DEM:** USGS **3DEP** (public domain), wide crop Mathews mainland + full Gwynn's Island.
- **Bake:** `.\scripts\import_usgs_dem.ps1` → `assets/dem/cricket_hill/heightmap.f32` + `dem_meta.json`
- **Runtime:** `DemHeightfield` bilinear-samples the float32 map; `CricketHillLandscape.height_at` applies MSL align + **2.25×** exaggeration + light battery berms/platforms. Falls back to procedural heightfield if DEM files are missing.
- **Voxel:** `diggable_shore.tscn` → `VoxelTerrain` + `CricketHillGenerator` SDF from `height_at` / `sdf_at`. Height sampling uses the **full** DEM; voxel **bounds** are limited to the playable combat volume (battery + channel + near island) so generation stays practical. `max_view_distance` ≈ 768.
- **World axes:** origin = Fort Cricket Hill (`37.4875°N, 76.30611°W`); **+X east**, **+Z north** (toward the island).
- **Look:** triplanar grass/dirt/sand + Tree3D pines + Simple Grass Textured + MultiMesh rocks/marsh.
- **Dig:** `TerrainDig` sphere carve on projectile hits.
- **Addon:** Voxel Tools module via `tools/godot-voxel/` — use `scripts/run-game.ps1`.
- Specs: `docs/superpowers/specs/2026-07-12-cricket-hill-dem-voxel-design.md`, `2026-07-12-voxel-diggable-shore-design.md`

### Re-import DEM

```powershell
.\scripts\import_usgs_dem.ps1
```

Requires Python 3. Creates `.venv-dem/` (gitignored). Raw tiles land in `assets/dem/cricket_hill/_raw/` (gitignored).

### Attribution

Elevation data from the **U.S. Geological Survey 3D Elevation Program (3DEP)** — public domain.

## Shore battery layout (Slice 1)

Guns face **+Z** (north into Milford Haven / Gwynn's Island). On the DEM they sit on the **NE bluff** crest (~15–25 m from water), not the low marsh at the coordinate origin:

| Battery | Count | Caliber | Placement |
|---------|------:|---------|-----------|
| **Upper** | 2 | **18-pounder** | Inland shelf `x ≈ 100…115`, `z ≈ 98` |
| **Lower** | 5 | **12-pounder** | Shore crest `x ≈ 90…130`, `z ≈ 112…115` |

Fleet patrol stays in the channel **north** of the bluff only (no boats in the western mainland creek).

Man a gun with **E** (or **2** in range). **E** again returns to musket.

## Photo composition (historical note)

Earlier procedural photo-match used a toy-scale bay. DEM replaces that silhouette with real geography; stylized water / sky / lawn colors from the photo pass still apply.

## Verification checklist

- [ ] DEM loads at runtime (`DemHeightfield: loaded …` in output)
- [ ] Mainland + Gwynn's Island readable from battery / order cam
- [ ] Bluff readable at 2.25×; water plane at y=0
- [ ] Guns sit on DEM shelf with berms; dig carves craters
- [ ] Ships patrol Milford Haven channel markers
- [ ] Missing DEM falls back to procedural without crash
