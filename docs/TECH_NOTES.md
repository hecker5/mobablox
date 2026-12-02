# KAFU technical notes

Moved out of PROJECT_HANDOFF.md on 2026-12-02 to keep the handoff short. Read only when the current task needs it.

## Code foundations (pre-phases)

- Full game from before this handoff: combat, abilities, statuses, projectiles, barriers, match flow, HUD, kill feed, VFX, sounds, procedural animations, sniper scope, test mode.
- **Ability names cleaned** for Islamic appropriateness (commit `ad55e3d`, done in a separate session): no references to gods/divinity, death personified, etc. Hero names and `id`s unchanged.
- **3D model loading with fallback** (commit `bc48bc3` + later):
  - `src/shared/KafuAssets.luau` finds `ReplicatedStorage/KafuAssets/<HeroId>/{Body, Weapon}`.
  - `HeroCosmetics.applyModelBody` swaps the 15 R15 parts with `Humanoid:ReplaceBodyPartR15` and adds the model's Accessories (accessories are `CanQuery=false` → **hitbox = body only**; head shots still work because the body part is named `Head`).
  - `HeroService.spawn` uses `LoadCharacterWithHumanoidDescription(blank)` for heroes with a model (no avatar items), skips the built-from-parts outfit and the procedural off-hand.
  - `WeaponModels.build(weaponId, accent, heroId)` builds the Tool from the model: `Grip` attachment = hand, marker attachments copied (TrailA/B, BeamA/B → bow string Beam), parts with attribute `Glow` get light + sparkles, parts with attribute `Form` follow `DefaultForm` (Sarim).
  - If anything is missing the hero keeps the old built-from-parts look.
- **WeaponAnimator fix** (commit `9382ed7`): Roblox now joins avatars with `AnimationConstraint` (C0 is read-only), which broke every procedural swing for every hero. Animator now offsets `joint.Attachment0.CFrame` for AnimationConstraints and keeps rest poses correct after `ScaleTo`.
- **Persistence pipeline:** `tools/extract_assets.py` copies `ReplicatedStorage/KafuAssets` out of a Studio-saved place into `assets/KafuAssets.rbxmx`; `tools/build_place.py` puts it back into `KAFU.rbxlx`; `default.project.json` maps it for Rojo too. Verified round-trip works (Dirgham loads from the rebuilt file).

## Project structure

```
mobablox/
├─ KAFU.rbxlx                 # built place (python tools/build_place.py) — owner opens this
├─ default.project.json       # Rojo tree (Shared, Server, Client, Health, KafuAssets)
├─ README.md                  # Arabic user guide
├─ PROJECT_HANDOFF.md         # this file
├─ docs/
│  ├─ GAME_DESIGN.md          # all heroes and abilities (Arabic)
│  ├─ HERO_REFERENCES.md      # Higgsfield turnaround images (URLs) + asset pipeline notes
│  └─ hero_reference_prompts.json
├─ src/
│  ├─ shared/                 # ReplicatedStorage.Shared
│  │  ├─ Config.luau          # teams, respawn, base values
│  │  ├─ Heroes/*.luau        # one hero per file (stats, abilities)
│  │  ├─ Combat.luau          # damage math
│  │  ├─ SwingStyles.luau     # procedural animation data (clients play it, the server rebuilds melee weapons from it)
│  │  ├─ HeroCosmetics.luau   # built-from-parts outfits + applyModelBody (3D models)
│  │  ├─ WeaponModels.luau    # procedural weapons + buildFromModel (3D weapons)
│  │  ├─ KafuAssets.luau      # finds ReplicatedStorage/KafuAssets/<HeroId>/<Body|Weapon>
│  │  ├─ Sounds.luau          # rbxasset sounds
│  │  └─ Remotes.luau
│  ├─ server/                 # ServerScriptService.Server
│  │  ├─ init.server.luau     # entry: MapBuilder → Status → Ability → Hero → Match → Test
│  │  ├─ HeroService.luau     # teams, spawning, dressing, weapon, revive
│  │  ├─ AbilityService.luau  # every ability (largest file)
│  │  ├─ CombatService.luau   # raycasts, cones, radius queries, damage, effects
│  │  ├─ MeleeSweep.luau      # weapon-true melee hits (forward kinematics + blade sweep)
│  │  ├─ StatusService.luau   # slows, stuns, shields, buffs, marks
│  │  ├─ Projectiles.luau, Barriers.luau, MatchService.luau, MapBuilder.luau, MapLayout.luau
│  │  ├─ PlayerState.luau, TestService.luau
│  ├─ client/                 # StarterPlayerScripts.Client
│  │  ├─ InputController.luau # input → UseAbility remote, camera, scope
│  │  ├─ WeaponAnimator.luau  # procedural swings (joint offsets), hit-stop, flinch
│  │  ├─ MeleeFeel.luau       # own melee swing on click, combo step, predicted hit-stop
│  │  ├─ Effects.luau, LegendaryEffects.luau, Particles.luau, CameraShake.luau
│  │  ├─ HUD.luau, HeroSelectUI.luau, AbilityInfoUI.luau, KillFeed.luau, ScopeUI.luau, BarrierView.luau
│  └─ character/Health.server.luau
├─ assets/
│  ├─ KafuAssets.rbxmx        # Studio-made hero models (all 12 heroes)
│  └─ export/                 # <Hero>.fbx, <Hero>_rig.json, <Hero>_palette.png, previews/
├─ tools/
│  ├─ build_place.py          # src + assets/KafuAssets.rbxmx → KAFU.rbxlx
│  ├─ extract_assets.py       # Studio-saved place → assets/KafuAssets.rbxmx
│  ├─ rig_to_lua.py           # <Hero>_rig.json → Luau data for the Studio setup helper
│  ├─ studio/setup_hero.luau  # Studio helper: imported FBX model → KafuAssets/<Hero>
│  └─ blender/
│     ├─ kafu_blender.py      # Hero class, shapes, shared R15 body plan, export
│     └─ heroes/<hero>.py     # one modeling script per hero
└─ tests/Combat.spec.luau
```

## Technical architecture & tool roles

**Tool roles (decided by the owner — keep them):**

| Tool | Job |
|---|---|
| **Blender** (MCP `blender`, add-on "MCP for Blender" in Blender 5.2, port 9876) | Everything 3D |
| **Higgsfield** | Images only, as **references** (characters, map, UI, anything) |
| **ForgeGUI** | GUI and 2D game assets (icons, textures, UI art; also has sound-effect generation) |
| **Roblox Studio** (MCP `Roblox_Studio`) | The game itself and the engine |
| **Claude** | The orchestrator ("العقل المدبر") |

**Do not spend the owner's credits** on paid generators without asking (the Hyper3D free trial key is out of funds; all Blender 3D generators are off).

### 3D hero pipeline (proven with Dirgham and Tuwaiq)
1. Reference: turnaround sheet linked in `docs/HERO_REFERENCES.md`.
2. Blender: `exec(open(r"...\tools\blender\heroes\<hero>.py", encoding="utf-8-sig").read(), ns)` then `ns["hero"].export()` → `assets/export/<Hero>.fbx` + `<Hero>_rig.json` + palette PNG. Units: 1 Blender unit = 1 stud; hero faces −Y, his left is +X; Roblox = (−x, z, y).
   - Each shape belongs to a part: 15 R15 body parts, accessories (`hero.accessory(part, attachmentName, pos, body_part=?)`), weapon (`hero.weapon(part, grip, trail_a, trail_b, extra=…, forms=…, default_form=…)`). Weapon space: grip at origin, +Z out of the fist, −Y forward.
   - Parts whose name ends in `Glow` become Neon in Roblox.
   - Only one hero exists in the Blender scene at a time (names must be unique for the FBX).
3. Studio import: **File → Import 3D (Ctrl+M)**, done by computer-use (Studio window). Multi-select works: type `"A.fbx" "B.fbx" …` in the file box after opening `assets\export`, then **Start Import** in the Import Queue. Models land in Workspace named after the hero, 100× too big (FBX in cm).
   - Open Cloud upload via MCP is NOT possible: MCP asset permissions only exist for places saved to Roblox ("Save to Roblox to manage MCP permissions").
4. Setup in Studio (Edit): install `tools/studio/setup_hero.luau` as `ServerStorage.KafuSetup` (ModuleScript), then run
   `require(game.ServerStorage.KafuSetup)(HERO, D, ROOT, WEAPON_MAIN, DEFAULT_FORM)` with the data printed by `python tools/rig_to_lua.py assets/export/<Hero>_rig.json`. It scales the model, creates `KafuAssets/<Hero>/Body` (MeshParts + rig attachments + Accessories + Humanoid HipHeight) and `Weapon` (Grip, trails, glow, forms). Expect `fitError` ≈ 0.
5. Save the place (`save_place`, or Save As if read-only), `python tools/extract_assets.py <saved.rbxlx>`, `python tools/build_place.py`, commit, push.

### Runtime flow for a hero with a model
`PickHero` remote → `HeroService.spawn` (blank HumanoidDescription) → `applyHero` → `dressHero` → `HeroCosmetics.applyModelBody` → `equipWeapon` → `WeaponModels.build(...heroId)` → `buildFromModel`.

## Important scripts (details)

- `src/server/AbilityService.luau` — every ability by `type` (Melee, Deployable, Leap, Roar, Buff, …). Hero data drives it (`src/shared/Heroes/*.luau`: `type`, `input` press/hold/repeat, `cooldown`, `damage`, `range`, `arc`, `lunge`, …). Dirgham's ult: `ScaleTo(def.scale)` around line 1071.
- `src/server/CombatService.luau` — `raycast/classify` (head shot = part named `Head`), `enemiesInCone` (now only Siraj's flame and some abilities), `unitsInRadius`.
- `src/server/MeleeSweep.luau` — `segment(character, style, t, fromGrip)` rebuilds the blade; `start(opts)` runs a sweep on Heartbeat. Melee primaries go through `weaponSwing` in AbilityService.
- `src/shared/SwingStyles.luau` — one-shots (`Styles`) and holds (`Poses`) offsetting R/L/W/N joints and the grip (G); helpers `P` (arm: pitch, yaw, roll in degrees), `B` (waist/neck), `LA` (free left arm), `G` (blade tilt). Melee styles have `hold`, `active`, optional `limb`. Changing a melee style changes where it hits: re-check the reach in Play mode.
- `src/client/WeaponAnimator.luau` — plays SwingStyles; `hitStop`, `flinch`, `swingTime`. Supports Motor6D and AnimationConstraint.
- `src/client/InputController.luau` — keys → `UseAbility:FireServer(slot, phase, origin, direction)`; slots `Primary, Secondary, Mobility, Ability, Ultimate, Reload`.
- `src/server/TestService.luau` — `TestCommand "ult"` fills the ultimate (Studio only).
- Remotes for testing via MCP: `PickHero:FireServer(heroId)`, `UseAbility:FireServer(...)`, `TestCommand:FireServer("ult")`.

## Testing tips

- Screenshot recipe that works in Play mode: a client `RunService:BindToRenderStep` that sets a Scriptable camera every frame (the MCP resets `CameraType` after each `execute_luau`), move the character out of the cramped spawn room (e.g. to (-130, 3, 0) or (-110, 3, 0)) and hide `KafuHeroSelect`; move back to the spawn CFrame before the next `PickHero` (hero change only works in spawn). Then capture the Studio viewport with computer-use `zoom`.
3k. (Phase 3, testing) `PickHero` through the remote leaves HeroSelectUI's internal `open` flag set on the first pick, so clicks are ignored: press H once (check `KafuHeroSelect.Enabled` stays false). Unanchoring a dummy hands its physics to the nearby client: call `SetNetworkOwner(nil)` again. `screen_capture` ignores its camera arguments in Play mode (set a Scriptable camera in a RenderStep instead). To load a rebuilt place: stop Play, close Studio with **Don't Save** (saving would overwrite the rebuilt file with the old scripts), reopen `KAFU.rbxlx`; if two Studio windows are open, the second is read-only.
3g. (Phase 2, testing) The training dummies sit right next to the capture point: standing on their point side starts a capture and the round ends after ~2 min. MCP `execute_luau` has its own `require` cache, so editing `Config` from it does not affect the game.
