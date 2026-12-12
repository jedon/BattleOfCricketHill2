# Battle of Cricket Hill — Shore Mission Design (Slice 1)

**Date:** 2026-07-12  
**Engine:** Godot 4.6  
**Working title:** BattleOfCricketHill2  
**Slice:** Gwynn's Island / Cricket Hill, Mathews County VA, 1776 — shore battery mission

---

## 1. Vision

A 3D historical naval/coastal combat game spanning many eras and theaters. Players will eventually helm ships, command allies, and fight ashore. **Slice 1** is a single vertical slice: the American shore battery at **Cricket Hill** driving British vessels off the **Gwynn's Island** anchorage.

Long-term control fantasy (approved): **hybrid** — sail a flagship yourself and issue simple orders to allied AI. That helming experience is **Slice 2**, built on the same core systems. Slice 1 is shore-first and does not require player ship control.

---

## 2. Goals for Slice 1

### Player experience
- Freely switch between:
  1. **Musket / rifle mode** (FPS) — walk the bluff, aim, lead, reload slowly
  2. **Emplaced cannon mode** (FPS at the piece) — traverse/elevate, fire, deliberate reload cycle
  3. **Order mode** (pulled-back camera) — brief orders to nearby gun crews and any allied craft
- Context-switching cameras: FPS at gun/rifle, orbit/pull-back for orders; chase-cam reserved for later ship helm
- Arcade locomotion; **deliberate gunnery** (travel time, drop, lead)
- Scripted historical mission with clear victory: **force British ships to abandon the anchorage** via hull damage + morale

### World
- Playable volume: Cricket Hill battery overlooking the bay toward Gwynn's Island
- Real heightmap terrain (USGS / coastal DEM) imported via a Godot terrain addon (prefer **Terrain3D**), with **modest vertical exaggeration** so the bluff reads from water and order cam
- Stylized bay water using the [Gameidea stylized 3D water shader](https://gameidea.org/2026/02/01/creating-a-stylized-3d-water-shader/)
- High historical polish art (user-sourced models); placeholders until assets arrive

### Opponents & allies
- **British AI ships** patrol / drift / reposition in the anchorage (not static), return fire, accumulate damage + morale, then **abandon** (sail out of play volume)
- **Land bots**: militia with muskets; gun crews on batteries the player is not manning; obey simple orders in order mode

### Explicitly out of scope (Slice 1)
- Player ship helming / boarding
- Other eras and theaters
- Multiplayer
- Full sailing simulation (sail trim school, ballast, etc.)

---

## 3. Architecture

Modular systems + first **theater content pack**.

```
res://
  core/           # role switch, cameras, damage, morale, orders, mission state
  combat/         # weapon stations, projectiles, hit zones
  ai/             # ship agents, crew/battery bots, abandon behavior
  actors/         # player pawn, NPC soldier, ship root scenes (sockets for art)
  theaters/
    cricket_hill_1776/   # terrain, water, spawns, mission resource, art hooks
  ui/             # crosshair, load status, order radial, debrief
  addons/         # Terrain3D (or chosen terrain addon)
```

**Runtime flow:** Mission loads theater → spawns British AI ships + shore batteries/NPCs → player starts as shore soldier → switches roles → hits apply ship damage + morale → threshold forces abandon → victory when enough ships leave the anchorage.

**Later slices** add a ship-helm role + chase camera on the same core; theaters are additional content packs.

---

## 4. Player roles & combat

### Shared rules
- Movement: arcade (no stamina sim)
- Ballistics: projectile travel time, gravity drop, moving targets — player must lead
- Ship hit zones: **hull**, **rigging/sails**, **crew** — each feeds damage and morale differently
  - Hull: primary structural damage toward abandon
  - Rigging: slows ship, raises morale pressure
  - Crew: soft hull effect, strong morale ticks (muskets excel here)

### Musket mode
- First-person character on the bluff
- Slow reload; low hull damage; good vs crew / morale

### Emplaced cannon mode
- Enter interactable `WeaponStation` → FPS at the piece
- Traverse / elevate; fire; reload stages (powder, shot, ram — can be simplified to timed stages with prompts)
- High hull/rigging damage and large morale swings

### Order mode
- Pulled-back tactical camera over battery + bay
- Issue brief orders: focus fire (target ship), hold, relocate (simple waypoint for crews/allied boats if present)
- Does not micromanage reload animations

### Role switcher
- Single `PlayerController` owns mode state
- Swapping never soft-locks; exiting a cannon returns to musket at that gun's pad
- Camera profiles swap with mode

---

## 5. AI, mission & win loop

### British ship AI
- Hold anchorage with **dynamic motion**: patrol loops, drift, occasional reposition for gun arcs (Gameidea [boat movement](https://gameidea.org/2025/10/15/making-simple-3d-boat-game-in-godot-engine/) pattern: `CharacterBody3D` or equivalent, accel/turn, bobbing — adapted for AI)
- Return fire at batteries and visible militia (ship guns as weapon stations)
- Track `hull_integrity` and `morale` (0–1 or 0–100)
- Morale modifiers: crew hits, sails shredded, nearby ships abandoning, sustained battery fire
- Past configurable threshold → **abandon**: break patrol, sail to exit marker, despawn or disable → counts for victory

### Land bots
- Militia AI engage nearest threatening ship when idle
- Battery crews auto-serve unmanned guns
- In order mode, accept focus/hold/relocate

### MissionController
- Resource-driven mission (`CricketHillMission.tres`): ship count/types, win count (e.g. N of M abandoned), defeat condition
- **Victory:** enough ships have abandoned the play volume
- **Defeat (light for slice 1):** all player-side batteries silenced / destroyed
- Optional debrief score later; slice 1 can show simple win/lose UI

---

## 6. Water

Adopt [Creating a Stylized 3D Water Shader](https://gameidea.org/2026/02/01/creating-a-stylized-3d-water-shader/) (Godot 4.6):

- Subdivided plane (chunked later if needed)
- Depth/thickness from depth buffer → shallow vs deep color, underwater fog
- Vertex waves + fragment normals
- Foam / edge cues suitable for Chesapeake nearshore
- Sea level aligned with exaggerated terrain shoreline

Tune for readability from **bluff FPS** and **order camera**.

---

## 7. Terrain

- Source real elevation for Mathews / Cricket Hill / Gwynn's Island (USGS 3DEP or equivalent coastal DEM)
- Import via **Terrain3D** (or equivalent Godot 4 heightmap terrain)
- Apply **modest vertical exaggeration** so the bluff and battery shelf read clearly (not flat, not alpine)
- Crop to playable bay + battery volume; soft out-of-bounds
- Land cover / earthworks painted or meshed on top; period props at battery

Until DEM is imported: placeholder heightfield or sculpted Terrain3D region matching approximate coastline silhouette.

---

## 8. Art requirements (user-sourced)

Prefer **glTF (.glb)**, meters, Y-up. Systems expose sockets / scenes so art can drop in.

### Environment
- Cricket Hill / Mathews shoreline + shallow bay context (heightmap + textures)
- Period vegetation (pine, marsh grass), paths
- Optional Chesapeake summer HDRI / sky

### Shore combat
- Militia soldier (player + NPC variants), musket
- Emplaced shore cannon(s) on carriages
- Battery props: earthworks/gabions, powder kegs, shot piles
- Reload staging props (optional)

### Ships (1776 British / Dunmore-era)
- 1–2 larger armed vessels with modular hit-zone markers (hull / sails / crew volumes)
- 1–2 smaller craft (tender/gunboat) for motion variety
- Damaged sail/rigging variants or material swaps (can be later)

### VFX / audio
- Muzzle flash, smoke, water splash, wood splinter
- Cannon / musket / ambient bay bed (placeholders OK)

---

## 9. Tech stack

| Item | Choice |
|------|--------|
| Engine | Godot **4.7** |
| Language | GDScript |
| Terrain | Terrain3D (addon) + real DEM, exaggerated Y |
| Water | Gameidea stylized water shader |
| Boat motion baseline | Gameidea simple boat (arcade accel/turn/bob) |
| Physics | CharacterBody3D (player, boats); Area3D / ray for hits as needed |
| Mission data | Custom `Resource` types |

---

## 10. Verification (Slice 1)

1. Role switch musket ↔ cannon ↔ order without soft-lock
2. Projectiles require lead on moving ships; hit zones update damage + morale
3. Ships patrol/reposition and return fire; abandon past threshold → victory
4. Water readable from FPS and order cam; terrain bluff readable with exaggeration
5. Placeholders run the full loop before final art arrives

---

## 11. Slice 2 preview (not implemented now)

- Player boat helm using same motion module + chase camera
- Boarding / transfer from shore optional beat
- Additional theaters as content packs

---

## 12. Decisions log

| Topic | Decision |
|-------|----------|
| Long-term fantasy | Hybrid flagship + allied orders |
| Slice 1 shape | Scripted historical shore mission at Cricket Hill |
| Player control | Freely switch cannon / musket / orders |
| Cameras | Context-switching (FPS / order / later chase) |
| Feel | Arcade move, deliberate gunnery |
| Ship helm in mission 1 | No — next slice |
| Win | Drive ships off via damage + morale |
| Art | High polish; user sources models; systems list sockets |
| Architecture | Modular systems + theater pack |
| Water / boats | Gameidea tutorials |
| Terrain | Real heightmaps + Godot terrain addon, exaggerate Y |
