# Phase 5: main menu + Najdi training map (+ shop later)

Session `kafu-phase5-menu-map`. Owner approves each step.

## Step A: references (done)
- Menu reference APPROVED and locked: `assets/ui/references/menu/1_main_menu.png` (hero on the left in a Najdi courtyard, Arabic RTL menu on the right: العب، الأبطال، المتجر، المهام، الملف، الإعدادات; player card top right; Clean Pro glass + gold). In game the hero is our own model, so the national emblem the image put on the chest is not used.
- Map references, round 1 rejected (each image a different place, too cartoony). Round 2 APPROVED: `assets/map/references/1_overview.png`, `2_firing_range.png`, `3_parkour_capture.png`, one consistent semi-realistic place (views 2 and 3 were generated from the overview, job `698a5f5c-a942-4a5c-89c6-c49711adcc16`). Higgsfield `gpt_image_2_6`, high, 2k, 16:9, 2 credits each (14 credits in all).

## Owner's training list (2026-12-02)
"دمى ثابته ودمى تتحرك وتدريب على الايم وايضا دمى تطلق امام ودمى ناقص دمها لكي اجرب الهيل":
1. static dummies (damage numbers), 2. moving dummies on paths at different speeds, 3. aim training (pop-up / head-size targets at distances, timed drill with score + accuracy), 4. dummies that shoot back (low fair damage, toggle), 5. ally dummies with missing health (start hurt / bleed, health bars).

## Step B: Blender map (APPROVED: "جمييييل مره مره")
- Script: `tools/blender/maps/training.py`. In Blender (MCP): `exec(open(path, encoding="utf-8-sig").read(), ns)`, `ns["build"]()`, `ns["render"](camera, path)`, `ns["export"]()`.
- How it is built (keeps Roblox light):
  - **parts** (177): walls, houses, floors, steps, ramps are plain boxes/cylinders/wedges, so in Roblox they become ordinary Parts with Roblox materials and exact collisions, with nothing to upload.
  - **pieces** (49 unique meshes, ~17.7k tris for the kit): crenellations, towers, gate + carved doors, windows, palms, props, targets, mannequin, capture ring... Each is made once and **placed 709 times**. Only the kit goes to FBX: `assets/export/maps/TrainingKit.fbx` (pieces in a row; object names `<piece>__<Material>`).
  - `assets/export/maps/Training.json`: materials (rgb + Roblox material), pieces (offset in the FBX row, sub-objects), parts, instances (piece, pos, rot about Blender Z, scale), markers. Blender axes, studs; **Roblox = (-x, z, y)** like the heroes.
  - Scene ≈ 115k tris with every copy counted (palms are most of it). Sadu texture: `assets/map/textures/sadu.png` (needs a free upload in Step C).
- Layout (Blender coords, +Y north). The fort's yard spans x ±108, y ±78; the walls are 16 high with round corner towers and the gate in the south.
  - **Spawn courtyard** (0, -60): hero-select dais (0, -67), guide board.
  - **Healing majlis** (x 26..46, y -76..-48): 6 ally pads (start health 0.2-0.6, some bleed), one on a raised dais, one out in the yard for range.
  - **Firing range** (x -106..-46, shooting line y = -44, lanes north): distance lines + floor numbers at 10/20/30/50. Lanes 1-2 static dummies (10/30, 20/50). Lanes 3-4 bullseye targets. Lane 5 has 8 pop-up posts at 12..54 for a timed aim drill, with a score board at the line. A rail at y = 14 carries a moving cart dummy (speed 14).
  - **Duel yard** (x -106..-44, y 24..76): 3 shooter dummies on platforms behind breastworks, waist-high cover for the player, a lever at (-40, 30) to turn them on/off, an info board.
  - **Combat yard + capture point** (0, 36), r 14: moving dummies on a slow loop around the point (8), a fast strafe at y = 62 (18), a medium one at y = 6 (12); a well, palms, cover.
  - **Parkour quarter** (x 48..106): steps 3/6 → roof A 10 (also stairs + ramp) → ledge → B 16 → gap 6 → C 16 → bridge → D 16 → beam ledges → E 22 (also a long stair) → gap 10 → F 20 → wall-top run → ladder → goal tower 34 with a flag; vault blocks along the lane; a side house for a lower route. Heroes jump 8.5 studs (`Config.BaseJump`).
- Previews: `assets/map/previews/{overview,range,parkour_capture,duel,spawn}.png`.

## Owner's lighting change (2026-12-02)
"الإضائة حيل فاقعه هديها شوي وخليها كانه مغرب او العشى وتصير اناره ديناميكيه": calmer, maghrib / isha, real dynamic lights.
- Light props added to the kit before the import: `brazier` (منقل on a tripod), `brazier_low` (stone base, on towers), `lantern_wall` (فانوس on a bracket), `lantern_hang`, `lamp_post`. Each has light points in `Training.json` (`pieces.<name>.lights`: offset, kind lamp|fire, range, brightness, colour). 63 lights placed: gate, wall faces, spawn, majlis, range, duel, capture point, parkour doors and goal tower, and 4 lamp posts on the strip between the combat yard and the parkour quarter (it sits in the houses' dusk shadow).
- `Earth` floor uses Roblox `Sand` (Ground was too dark at dusk).

## Step C: Studio (map in, look WAITING for approval; dummies not wired yet)
- **Kit import (done once, 2026-12-03):** File → Import 3D of `assets/export/maps/TrainingKit.fbx` (Scale Unit Stud; the importer still scaled every mesh ×70). `tools/studio/setup_map_kit.luau` then makes `ReplicatedStorage/KafuMaps/Training/Kit`, one Model per piece around the origin: each mesh resized to the stud size and placed at the centre `Training.json` records (Roblox = (-x, z, y)), Roblox material + colour, Sadu texture (free upload `rbxassetid://71771945293669`), collisions (cloth/foliage/flames/glow and decor pieces: no collide, no query; walls, crates, gate, pads: Box; towers, canopies, braziers, well: Default; jars, rocks, palm trunks: Hull), and lights (Attachment + light, attribute `Kind`; fire lights tagged `KafuFlame`; wall lanterns are SpotLights facing out of the wall so they don't leak through; only `brazier` lights cast shadows).
- **Kept in the repo:** `tools/extract_assets.py` now copies both `KafuAssets` and `KafuMaps` out of a saved place (`assets/KafuMaps.rbxmx`, ~1 MB); `tools/build_place.py` puts both back and merges their SharedStrings. A Studio save drops the kit models' pivots, so the builder places every part from its own position instead of `PivotTo`.
- **Layout:** `python tools/map_to_lua.py` turns `Training.json` into `src/shared/Maps/TrainingLayout.luau` (generated, don't edit). After changing `training.py`: build + export in Blender, run the tool, `python tools/build_place.py`. No re-import unless the meshes change.
- **Builder:** `src/server/TrainingMap.luau`: `build(parent)` makes 177 Parts (wedges rise toward Roblox +Z, cylinders stood up) and clones 772 pieces (≈1700 parts, 63 lights) in chunks, and returns `markers` in Roblox space (`position`, `cframe` from `facing`, `path`). `applyLighting()` sets the dusk look. Since 2026-12-03 the server entry loads it instead of the Diriyah map (owner: "يبديني الماب القديم"): Training is **private and solo** (owner: "التدريب بيكون برايفت لشخص واحد بس ومافي وقت"): `HeroService.setSoloTeam` puts every player on the first team (no enemy team), `TrainingMap.matchInfo()` returns `mode = "Training"` with one spawn in the courtyard, MatchService then skips rounds, the timer and capturing (Phase `Training`) and lets the hero change anywhere, and the HUD hides the team scores / timer bar. The capture ring is decoration. First-pass dummies from the markers: static + shooters stand still, moving/rail ones patrol back and forth, the ally pads bleed. `MapBuilder` (Diriyah) stays in the code for matches but isn't loaded.
- **Dusk look (`TrainingMap.DUSK`):** ClockTime 17.85 (sun just above the horizon; Roblox sets it toward -X), latitude 24.7, Brightness 1.3, ExposureCompensation -0.25, warm ColorShift_Top, EnvironmentDiffuseScale 1 (lifts the long shadows), Atmosphere orange glow + violet decay, light grade, soft bloom, faint sun rays, a Sky with a smaller sun and moon and stars. Studio has no `Technology` setting any more: `LightingStyle = Realistic` + `PrioritizeLightingQuality` (the old Future) are written into the place by `build_place.py`.
- **Client:** `src/client/MapFX.luau` flickers `KafuFlame` lights near the camera (calm noise, not a strobe).
- Screenshots: `assets/map/previews/studio/` (1-5 dusk, 6 the spawn at isha, ClockTime 18.6, for comparison).

## Step C plan (rest, after the look is approved)
Server entry: training mode builds `TrainingMap` + `applyLighting()` instead of the Diriyah map. An invisible TrussPart on the ladder. Dummies from the markers: reuse `MatchService.spawnDummy` (static with damage numbers, patrol paths at their speeds, the rail cart, shooters with the lever toggle, pop-up aim drill with score + accuracy on the `aim_score` board, ally pads with start health / bleed). Spawn + hero select at the dais. Then Step D (menu).
