# Phase 5: main menu + Najdi training map (+ shop later)

Session `kafu-phase5-menu-map`. Owner approves each step.

## Step A: references (done)
- Menu reference APPROVED and locked: `assets/ui/references/menu/1_main_menu.png` (hero on the left in a Najdi courtyard, Arabic RTL menu on the right: العب، الأبطال، المتجر، المهام، الملف، الإعدادات; player card top right; Clean Pro glass + gold). In game the hero is our own model, so the national emblem the image put on the chest is not used.
- Map references, round 1 rejected (each image a different place, too cartoony). Round 2 APPROVED: `assets/map/references/1_overview.png`, `2_firing_range.png`, `3_parkour_capture.png`, one consistent semi-realistic place (views 2 and 3 were generated from the overview, job `698a5f5c-a942-4a5c-89c6-c49711adcc16`). Higgsfield `gpt_image_2_6`, high, 2k, 16:9, 2 credits each (14 credits in all).

## Owner's training list (2026-12-02)
"دمى ثابته ودمى تتحرك وتدريب على الايم وايضا دمى تطلق امام ودمى ناقص دمها لكي اجرب الهيل":
1. static dummies (damage numbers), 2. moving dummies on paths at different speeds, 3. aim training (pop-up / head-size targets at distances, timed drill with score + accuracy), 4. dummies that shoot back (low fair damage, toggle), 5. ally dummies with missing health (start hurt / bleed, health bars).

## Step B: Blender map (built, previews sent, WAITING for approval)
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

## Step C plan (after approval)
Import `TrainingKit.fbx` once (File → Import 3D), store the pieces in `KafuMaps/Training/Kit`; a Python tool turns `Training.json` into a Luau layout module; at run time (or in the build) clone pieces and build Parts from it. Collisions: Parts exact; mesh pieces `CollisionFidelity = Box`/`Hull`, palms' leaves and small props `CanCollide = false`; an invisible TrussPart on the ladder. Lighting: warm sun from the west, Atmosphere haze. Dummies: reuse `MatchService.spawnDummy` (add patrol paths, rail, shooter mode, pop-ups, scoring).
