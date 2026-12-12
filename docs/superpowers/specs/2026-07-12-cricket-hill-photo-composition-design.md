# Cricket Hill — Photo Composition Environment Design

**Date:** 2026-07-12  
**Engine:** Godot 4.6 + Voxel Tools module  
**Theater:** `theaters/cricket_hill_1776/`  
**Reference photo:** `assets/reference/cricket-hill-today.png`  
**Related:** `2026-07-12-cricket-hill-shore-design.md`, `2026-07-12-voxel-diggable-shore-design.md`

---

## 1. Vision

Match the modern Cricket Hill waterfront photo as the game’s default battery viewpoint — same silhouette and mood — with all modern anachronisms removed for a 1776 shore-battery mission.

**Success test:** A still from the default battery FPS view next to the reference photo should clearly read as the same place in 1776, not a generic bay.

---

## 2. Decisions

| Topic | Decision |
|-------|----------|
| Photo fidelity | Same viewpoint and layout as the reference; strip modern elements |
| Far shore | Sparse period settlement (wooden houses/sheds) tucked into trees |
| Near ground | Hybrid: lawn-like open green from distance; battery pads/earthworks readable up close |
| Water | Keep stylized water; retune colors/horizon toward the photo (not mirror-flat) |
| Geometry | Reshape playable volume so the default battery view roughly matches the photo |
| Approach | Photo-composition blockout first, then retarget landscape/dig/combat onto it |

---

## 3. Composition target

### Keep (silhouette)
- Near open green shelf / lawn plane in the lower third of frame
- Wide calm water band across the middle
- Continuous wooded far bank on the horizon
- Bright midday Chesapeake light, pale sky, strong greens

### Remove
- Porch / house the viewer stands in
- Swings, picnic tables, umbrellas, benches, gravel paths, signs
- Modern bridge
- Modern white houses and motorboat
- Any other anachronistic props

### Replace with
- Sparse period wooden houses/sheds on the far bank (about 3–6), half-buried in trees — whitewashed or weathered wood
- Hybrid near ground (see §5)
- Existing stylized water, photo-tuned colors/horizon

---

## 4. Blockout → retarget architecture

Work stays inside `theaters/cricket_hill_1776/`.

### Phase A — Composition blockout
Add a temporary, reviewable layer under the theater:

- `CompositionBlockout` — simple meshes for near shelf, water plane extents, far-bank ridge, placeholder far-shore house boxes
- `ReferenceCamera` — marker/camera aimed to match the photo framing (battery shelf looking across the anchorage)

No dig or combat changes are required to approve this camera shot.

**Blockout gate:** Reference-camera screenshot matches photo proportions (near shelf / water band / wooded far bank); no modern props; far-shore placeholders read as sparse period settlement.

### Phase B — Landscape retarget
Once the blockout silhouette is approved:

- Reshape `CricketHillLandscape` / `CricketHillGenerator` so near shelf, bay floor, and far bank match the blockout
- Nudge `voxel_bounds`, `BatteryPads`, and `Anchorage` markers to the new proportions
- Keep dig (`TerrainDig`) and gun spawn logic; only move where the ground is

### Phase C — Dressing
- Near shelf materials and battery earthworks (hybrid look)
- Far-bank trees + period house/shed silhouettes
- Retune water and sky/fog toward the photo palette
- Remove or hide blockout meshes once the voxel shore owns the shape

### Phase D — Reconnect verification
- Dig still carves lasting craters near guns
- Guns still spawn on the shelf
- Ships still patrol the anchorage band

---

## 5. Dressing details

### Near shelf
- Mid distance: open bright grass readable like the photo lawn
- Up close: packed-earth battery pads, light earthworks/gabions at the guns, marsh fringe where shelf meets water
- No gravel picnic paths; no modern furniture

### Far bank
- Dense pine + mixed tree line (Tree3D / MultiMesh as today)
- 3–6 simple period wooden houses/sheds as silhouettes only (no interiors)
- No bridge; water runs clear left–right

### Water & sky
- Keep stylized water shader
- Retune shallow/deep colors and horizon fog toward the photo’s blue-grey bay and pale sky
- Daytime sun close to the photo (bright, high-contrast greens)

---

## 6. Explicitly out of scope

- USGS DEM import (still a later optional upgrade per `terrain_notes.md`)
- Photoreal / mirror-flat water
- Full detail or interiors for far-shore houses
- Changing Slice 1 combat fantasy (musket / cannon / orders, abandon win loop)

---

## 7. Verification checklist

### Blockout gate
- [ ] Reference-camera still matches photo proportions
- [ ] No modern props in frame
- [ ] Far-shore placeholders read as sparse period settlement

### After retarget + dress
- [ ] Same camera still matches photo silhouette with real terrain/water/trees
- [ ] Battery pads readable up close; lawn-green open shelf from mid distance
- [ ] Dig still carves lasting craters near guns
- [ ] Guns still spawn on shelf; ships still patrol anchorage
- [ ] Blockout meshes removed or hidden

### Done
- [ ] Battery-view still sits next to `assets/reference/cricket-hill-today.png` and clearly reads as the same place in 1776

---

## 8. Files likely touched (implementation plan will detail)

| Area | Likely paths |
|------|----------------|
| Reference | `assets/reference/cricket-hill-today.png` |
| Theater | `theaters/cricket_hill_1776/theater_root.tscn`, new blockout scene/script |
| Landscape | `cricket_hill_landscape.gd`, `cricket_hill_generator.gd`, `diggable_shore.gd` |
| Decor | `shore_decor.gd`, new far-shore period prop scenes |
| Water / sky | `water.tscn`, `theater_root.tscn` WorldEnvironment |
| Notes | `terrain_notes.md` |
