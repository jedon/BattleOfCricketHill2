# Cricket Hill — Minimap Design

**Date:** 2026-07-12  
**Approved:** User directed implement with no further questions (sensible defaults).

## Vision

A small corner map on the HUD showing the playable Cricket Hill / Milford Haven / near-island area with the player, shore batteries, and British ships.

## Decisions (defaults)

| Topic | Choice |
|-------|--------|
| Placement | Bottom-right HUD panel (~220×220) |
| Modes | Visible in musket, cannon, and order |
| Background | 2D land/water from DEM height samples (or procedural fallback) |
| Markers | Player (facing wedge), batteries (squares), enemy ships (dots) |
| Tech | `Control` + `_draw` — no SubViewport/3D camera |
| Frame | Playable combat AABB (same idea as voxel bounds), not full 7 km DEM |
| Interaction | Display-only (no click-to-move in Slice 1) |

## Architecture

- `ui/minimap.gd` — draws map; polls player + `batteries` / ships groups each frame (throttled)
- Instanced under `ui/hud.tscn`
- World→map: linear map from world XZ in fixed bounds to panel rect
- Land tint where `height_at > ~0.4`; water otherwise; cached ImageTexture rebuilt once at ready

## Out of scope

- Fog of war, click orders on map, full island LOD, rotating map (north-up fixed)

## Verification

- [ ] Minimap visible bottom-right in all modes
- [ ] Player / guns / ships update as they move
- [ ] Land vs water readable; no SubViewport cost spike
