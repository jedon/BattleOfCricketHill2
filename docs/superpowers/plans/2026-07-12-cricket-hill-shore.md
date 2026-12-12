# Cricket Hill Shore Mission — Implementation Plan

> **For agentic workers:** Parallel workstreams own disjoint paths. Integrate in Main last. Prefer Godot 4.6 + GDScript.

**Goal:** Playable Slice 1 — shore battery at Cricket Hill forces AI British ships to abandon Gwynn's Island anchorage.

**Architecture:** Modular `core` / `combat` / `ai` / `actors` / `ui` + `theaters/cricket_hill_1776`. See `docs/superpowers/specs/2026-07-12-cricket-hill-shore-design.md`.

**Tech Stack:** Godot 4.7, GDScript, Terrain3D (optional addon stub), Gameidea water shader, Gameidea-style boat motion.

**Spec:** `docs/superpowers/specs/2026-07-12-cricket-hill-shore-design.md`

---

## File map (ownership)

| Path | Owner workstream |
|------|------------------|
| `project.godot`, `icon.svg`, `.gitignore` | Foundation (parent) |
| `core/boat_motion.gd` | Boat motion |
| `core/damageable.gd`, `core/morale_component.gd`, `core/mission_controller.gd`, `core/mission_resource.gd` | Mission / damage |
| `core/role_switcher.gd`, `core/camera_director.gd`, `actors/player_pawn.gd`, `actors/player_pawn.tscn` | Player / cameras |
| `combat/projectile.gd`, `combat/projectile.tscn`, `combat/weapon_station.gd`, `combat/hit_zone.gd` | Combat |
| `ai/ship_agent.gd`, `ai/land_npc_agent.gd`, `actors/ship.tscn`, `actors/ship_root.gd` | AI ships + land |
| `ui/hud.gd`, `ui/hud.tscn`, `ui/order_radial.gd` | UI |
| `theaters/cricket_hill_1776/water.gdshader`, `water.tscn`, `theater_root.tscn`, `terrain_notes.md` | Theater / water / terrain |
| `main.tscn` | Integration only |

---

## Workstream A — Foundation (parent, before parallel)

- [ ] Init git, `.gitignore` (`.superpowers/`, `.godot/`, `*.translation`)
- [ ] Create `project.godot` for Godot 4.6 (Forward+)
- [ ] Create empty dir stubs + `README.md` pointing at spec
- [ ] Commit foundation

## Workstream B — Boat motion module

**Files:** `core/boat_motion.gd`

- [ ] Implement reusable motion helper (accel, turn scales with speed, bob) from Gameidea boat tutorial patterns
- [ ] API: `apply_input(delta, move_axis, turn_axis)` and `apply_ai_throttle(delta, desired_forward, desired_yaw)`
- [ ] No player scene ownership

## Workstream C — Damage, morale, mission

**Files:** `core/damageable.gd`, `core/morale_component.gd`, `core/mission_resource.gd`, `core/mission_controller.gd`

- [ ] `Damageable`: hull HP, signal `damaged`, `destroyed`
- [ ] `MoraleComponent`: value 0–100, modifiers API, signal `broken` when below threshold
- [ ] `MissionResource`: win_abandon_count, defeat_when_batteries_dead
- [ ] `MissionController`: register ships, listen abandon/battery destroyed, emit `victory` / `defeat`

## Workstream D — Player, roles, cameras

**Files:** `actors/player_pawn.tscn`, `actors/player_pawn.gd`, `core/role_switcher.gd`, `core/camera_director.gd`

- [ ] CharacterBody3D FPS walk (arcade)
- [ ] Modes: MUSKET, CANNON, ORDER — switch on keys (1/2/3 or Tab cycle)
- [ ] CameraDirector: FPS cam vs order orbit cam
- [ ] Interact: E to enter nearest WeaponStation

## Workstream E — Combat

**Files:** `combat/hit_zone.gd`, `combat/projectile.gd`, `combat/projectile.tscn`, `combat/weapon_station.gd`

- [ ] HitZone types: HULL, RIGGING, CREW — apply damage/morale to parent ship
- [ ] Projectile: gravity, lifetime, on_hit
- [ ] WeaponStation: MUSKET / CANNON, aim, fire cooldown/reload stages, spawn projectile

## Workstream F — AI ships & land bots

**Files:** `actors/ship_root.gd`, `actors/ship.tscn`, `ai/ship_agent.gd`, `ai/land_npc_agent.gd`

- [ ] Ship: Damageable + Morale + HitZones + BoatMotion + ship gun WeaponStations
- [ ] ShipAgent: patrol points, fire at batteries/player, abandon → exit marker when morale/hull broken
- [ ] LandNpcAgent: shoot nearest ship with musket station; accept focus order

## Workstream G — Water, terrain notes, theater

**Files:** `theaters/cricket_hill_1776/*`

- [ ] Port Gameidea stylized water shader (depth + waves + foam essentials)
- [ ] `water.tscn` subdivided plane
- [ ] `terrain_notes.md`: USGS DEM → Terrain3D, exaggerate Y ~1.5–2.5×, sea level align
- [ ] Placeholder Terrain3D-free mesh bluff OR simple PlaneMesh+displacement note if addon absent
- [ ] `theater_root.tscn`: water + placeholder hill + ship spawns + battery pads + exit markers
- [ ] `cricket_hill_mission.tres`

## Workstream H — UI

**Files:** `ui/hud.tscn`, `ui/hud.gd`

- [ ] Crosshair, reload text, mode label, ship morale/hull readouts (simple)
- [ ] Victory / defeat banner listening to MissionController

## Workstream I — Integration

**Files:** `main.tscn`, wire autoloads if any

- [ ] Instance theater + player + HUD
- [ ] Ensure win loop playable with placeholders (boxes for ships/guns)
- [ ] `README.md` run instructions

---

## Parallel dispatch rules

1. Do not edit files outside your ownership table.
2. Use `class_name` for cross-references (`BoatMotion`, `Damageable`, `WeaponStation`, etc.).
3. Placeholders: `MeshInstance3D` boxes/cylinders OK.
4. If Godot CLI missing, still author valid `.gd` / `.tscn` / `.gdshader` text.
5. Return: files created + how to verify in editor.
