# Diggable Voxel Shore + Visual Upgrade

**Date:** 2026-07-12  
**Engine:** Godot 4.6 **custom build** with Zylann Voxel Tools **module** v1.6 (`tools/godot-voxel/`)  
**Note:** Stock Godot 4.7 + GDExtension was tried; extension registration fails on 4.7. Module editor is the supported path.

## Goals

1. Shore/earthworks deform when cannon (and light musket) projectiles hit.
2. Replace the flat box bluff with a coastal heightfield that reads as Virginia bay shoreline from FPS and order cam.
3. Keep game logic in GDScript for now; voxel engine stays C++ via GDExtension. Dig API is a thin GDScript bridge (`TerrainDig`).

## Approach

| Piece | Choice |
|--------|--------|
| Distribution | Custom Godot 4.6 + Voxel Tools **module** (`tools/godot-voxel`, via `scripts/run-game.ps1`) |
| Volume | `VoxelTerrain` (constant LOD, no seam gaps) + `VoxelMesherTransvoxel`, bounded play volume |
| Shape | Custom `VoxelGeneratorScript` (`CricketHillGenerator`) — bluff plateau, cliff face, marsh shelf, bay floor |
| Dig | `TerrainDig.dig_sphere` → `VoxelTool.MODE_REMOVE` + `do_sphere` |
| Look | Triplanar grass/dirt/sand shader + MultiMesh pines, rocks, marsh grass |
| Out of scope | Custom .NET Godot, full-world infinite voxels, DEM import (later) |

## Integration

- Projectile `body_entered` on world collision → dig (radius from damage) then free.
- `VoxelViewer` on player so chunks stream/generate around the camera.
- Battery pads / player spawn stay at plateau height (~11–12 m).
