# Battle of Cricket Hill

Godot **4.6 + Voxel Tools module** 3D game — Slice 1: shore battery at Cricket Hill (Mathews County VA / Gwynn's Island, 1776).

## Docs

- Design: `docs/superpowers/specs/2026-07-12-cricket-hill-shore-design.md`
- Voxel diggable shore: `docs/superpowers/specs/2026-07-12-voxel-diggable-shore-design.md`
- Plan: `docs/superpowers/plans/2026-07-12-cricket-hill-shore.md`

## Run

This project needs the **Voxel Tools** custom Godot under `tools/godot-voxel/` — stock Godot 4.7 will fail on F5 (`VoxelViewer` / terrain classes missing).

```powershell
.\scripts\run-game.ps1          # play
.\scripts\run-game.ps1 -Editor  # editor (use THIS for F5)
```

In Cursor: Run Task → **Godot: Run Project**, or open the voxel editor and press F5 there.

In Godot editor F5: open the project with `tools/godot-voxel/godot.windows.editor.x86_64.exe` (not `Godot_v4.7-stable_mono`).

## Controls (Slice 1)

| Key | Action |
|-----|--------|
| WASD | Move |
| Space | Jump |
| Mouse | Look / aim |
| LMB | Fire |
| RMB | Raise rifle to shoulder (ADS) |
| E | Enter / exit nearby shore cannon |
| 1 | Musket / rifle mode |
| 2 | Enter nearby cannon (must be in range) |
| 3 | Order mode |
| Q | Cycle musket ↔ order |

## Terrain

Diggable coastal shore uses [Zylann Voxel Tools](https://github.com/Zylann/godot_voxel) **module** build. Cannon hits carve craters via `TerrainDig`.

## Art

Drop `.glb` models into `assets/` and instance into actor sockets. See design spec §8.

FPS movement / weapon overlay adapted from [Kenney Starter Kit FPS](https://github.com/KenneyNL/Starter-Kit-FPS) (MIT; assets CC0) — see `third_party/kenney_fps/`.
