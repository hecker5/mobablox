# KAFU (كفو) — Project Handoff

This file lets a new Claude conversation continue the project without the owner explaining it again.
Read it fully before touching anything. Last updated: 2026-12-02 (after Phase 3).

**Talk to the owner in Saudi dialect (اللهجة السعودية).** Show a plan before any big piece of work.

---

## 0. Quick facts

| What | Value |
|---|---|
| Repo | `github.com/hecker5/mobablox`, branch `claude/magical-heisenberg-3ffsba` |
| Local clone | `C:\Users\xxtro\Documents\mobablox` (the ONLY working copy to use) |
| Git identity (repo-local) | `hecker5` / owner's email; push works (Git Credential Manager signed in as hecker5) |
| Place file the owner opens | `C:\Users\xxtro\Documents\mobablox\KAFU.rbxlx` (built by `tools/build_place.py`) |
| Old copy to ignore | `C:\Users\xxtro\Downloads\KAFU.rbxlx` (stale, from before this work) |
| Last pushed commit | see `git log` — Phase 3 (melee) is `16098ac` + `82cafb3` + the handoff commit after them |
| Work plan | 10 phases, one session each, owner approves before the next: 1) 11 hero models ✅, 2) per-hero test ✅, 3) melee fix ✅, 4) HUD/UI upgrade ✅ (added by the owner 2026-12-02), 5) ability redesign (moved up by the owner 2026-12-02: the plan is written while Phase 4 finishes, and every ability is explained to the owner and approved before it is built; changed abilities get new icons), 6) main menu + hero shop + training map (added by the owner 2026-12-02), 7) keyframe animation, 8) VFX, 9) sound, 10) full-match test |
| Blender | Use **Blender 5.2** (`C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`). The MCP add-on lives only in the 5.2 profile. Blender 5.0 is also installed but has no add-on. |
| Roblox Studio | MCP server `Roblox_Studio` (config in `.mcp.json`). Studio instance ids change every time a place is reopened: always call `list_roblox_studios` first. |

---

## 1. Game overview

KAFU is a Roblox **hero shooter** in the style of Overwatch / Paladins with a **Najdi Saudi** theme.

- **Mode:** two teams, **Gold (الذهب)** and **Turquoise (الفيروز)**, fight to capture the single point **"الديرة" (Al-Deera)** in the middle of the map **"الدرعية" (Diriyah)**. The team that reaches 100% wins; the screen shows **KAFU!** and the best player gets the title **"الكفو"**.
- **Map:** large, 3 routes per team (market, palm farm, rooftops/wadi). Built in code by `MapBuilder` + `MapLayout`.
- **Heroes:** 12, each with a Primary, Secondary, 3 abilities (Mobility, Ability, plus a role-specific one) and an Ultimate. Full list and numbers: `docs/GAME_DESIGN.md` and `src/shared/Heroes/*.luau`.

| Role | Heroes (id / Arabic) | Weapon id |
|---|---|---|
| Tank | Tuwaiq طويق | SpearShield (spear + round shield) |
| Tank | Sarim صارم | GreatSword (sword ⇄ tower shield, "Sword"/"Shield" forms) |
| Tank | Dirgham ضرغام | WarHammer (ult "Lion's Fury" grows him with `ScaleTo(1.35)`) |
| Tank | Sakhr صخر | StoneFists (right fist = tool, left fist = off-hand) |
| Damage | Hassad حصّاد | Scythe |
| Damage | Barq برق | Katana |
| Damage | Raad رعد | MachineGun |
| Damage | Theeb ذيب | Sniper (scope UI) |
| Support | Siraj سراج | Lantern |
| Support | Najma نجمة | Orb (a big orb floats separately, made by AbilityService) |
| Support | Ghaith غيث | WaterStaff |
| Support | Reem ريم | Bow (string beam) |

- **Gameplay loop:** pick a hero (HeroSelectUI) → spawn in team spawn room → fight for the point → die → respawn after `Config.RespawnTime` (hero can be changed only in spawn or while dead) → round ends at 100% capture.
- **Test helpers:** `U` fills the ultimate (Studio only, via TestService), `K` opens the ability info panel, training dummies (moving enemies, allies that lose health for healer testing).

---

## 2. Current progress (what is DONE — do not redo)

### Code (all pushed)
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

### 3D models
- **All 12 heroes are modeled in Blender** (stylized low-poly, built by code, 3.4k–7.4k triangles each), one FBX + rig JSON per hero in `assets/export/`, preview renders in `assets/export/previews/`.
- **All 12 heroes are in the game (Phase 1, done 2026-12-01, commit `f859fa5`).** `assets/KafuAssets.rbxmx` holds Dirgham, Tuwaiq, Sarim, Sakhr, Hassad, Barq, Raad, Theeb, Siraj, Najma, Ghaith, Reem, each with `Body` (15 R15 MeshParts + Accessories + Humanoid) and `Weapon` (Grip + markers). The 11 were re-imported in one clean Studio window (File → Import 3D batch), set up with `ServerStorage.KafuSetup` (fitError ≤ 0.0011 studs for every hero), saved, extracted and rebuilt. The rebuilt `KAFU.rbxlx` was reopened and every hero was spawned in Play mode with `PickHero`: each loads its model, accessories and weapon Tool (screenshots in the session notes folder `phase1_screenshots/`, not in the repo). Each Import 3D batch uploads new mesh assets to the owner's account, so do not re-import unless a model changes.
- `assets/export/<Hero>.fbm/` (importer side-folders with the palette PNG) are now tracked for all 12.
- **Dirgham** was also tested earlier (hitbox through cape/mane, swings, ult scaling).

### Phase 2: per-hero test (done 2026-12-02)
- Method: Play mode, real input (`user_mouse_input` LMB/RMB at viewport centre, `user_keyboard_input` Shift/E/R/U/Q) with a client RenderStep camera aimed at a training dummy; dummy/self health and status attributes logged on the client. Screenshots (one per hero) are in the session notes folder `phase2_screenshots/`, not in the repo.
- Result: **all 12 heroes, every slot works** (damage, healing or effect confirmed in the logs); Output had no script errors (only the known MeshPartHeadsAndAccessories warning in some runs).
- Specific checks: Sarim's Sword⇄Shield form switch shows the right model parts; Dirgham's ult scales to 1.35 with the hammer in hand and shrinks back; Theeb's round scope UI shows and a charged scoped head shot does 300; Raad's head shots do 1.5×; Reem's bow string Beam is on; Najma's orb floats by her head, follows an ally and heals 45/s; Hassad's mark gives +20% damage for 6 s; buffs apply (overshield, fire rate, parry, immortal, cleanse, reveal). Hitbox: on all 12 model heroes, rays from 7 directions hit the `Head` mesh and the torso; accessories and weapons never block.
- Fixed: `isGrounded` in AbilityService cast only 4 studs down, but model heroes stand with the root ~4.1 studs up (HipHeight ~3.1), so leap slams (Sarim, Reem…) always waited the 2.5 s timeout before landing.
- Fixed: crosshair targeting (`findInCrosshair` for Hassad's mark, ally buffs, Siraj's beam, Najma's orb) measured the angle from the head, but the aim ray comes from the over-the-shoulder camera; at close range the parallax (~23° at 6 studs) was far over the 8° limit, so Hassad's mark only landed beyond ~18 studs. Now measured from `ctx.shotStart` (the point on the camera ray nearest the head). The mark itself works: +20% damage for 6 s.
- Test pitfalls: the training dummies sit next to the capture point — stand on their far side (z < −22) or the round ends after ~2 min. MCP `execute_luau` has its own `require` cache, so editing `Config` from it does not affect the game. Moving dummies + no lag compensation make some hitscan shots miss (anchor the dummy's root for clean numbers).
- Both fixes were re-checked in a fresh Play run: the mark lands at 7 studs with an in-game-like shoulder camera, and Sarim's leap slam lands ~1 s after the press (was ~3 s).
- Found but left for later phases (not script errors): see section 7, items 3b–3f.

### Phase 3: melee fix (done 2026-12-02)
- **No lunge:** the `lunge` field and the client push in `InputController` are gone. Melee heroes stay where they stand (measured: < 0.1 stud per swing). Dashes and leaps are unchanged.
- **Weapon-true hits:** new `src/shared/SwingStyles.luau` holds all procedural animation data (moved out of `WeaponAnimator`) and is used by both sides. New `src/server/MeleeSweep.luau` rebuilds the weapon on the server from the attacker's root part with the same joint math (forward kinematics), then each frame of the swing's `active` window tests the blade segment (TrailB→TrailA on the handle; hand→tip for `hitFromGrip` weapons; the left fist for `limb = "Left"`) with `GetPartBoundsInBox` against enemy bodies (accessories are CanQuery=false; HumanoidRootPart is skipped). Sub-steps stop fast blades skipping targets; one hit per target per swing; line of sight from the chest to the contact point; enemy barriers are hit by the blade too. Checked: the server blade matches the on-screen blade within 0.1–0.2 stud.
  - Melee swings force the R15 "tool held" pose (`SwingStyles.HOLD`, the toolnone transforms) on the arms they use while they play (in `PreSimulation`), so the swing looks the same while running and the server knows the exact pose.
  - Latency: the client sends the click time (`extra.t`, server clock) and its combo step with `UseAbility`; the server starts its copy of the swing at that time (at most `Config.MeleeMaxRewind` = 0.25 s back). `hitRadius` per hero (0.9–1.5, default `Config.MeleeHitRadius`) is the tolerance.
  - Siraj's flame (`visual = "Flame"`) has no blade and keeps the old cone (`enemiesInCone`).
- **Hit feel:** the attacker's own swing starts on the click (`src/client/MeleeFeel.luau`, `Effects.playSwing`); the client predicts the impact from the drawn weapon and freezes the swing for `Config.MeleeHitStop` (60 ms, measured 4 frames) with a small camera kick; a server-confirmed hit the prediction missed triggers it late. Every hit sends a `MeleeHit` effect: sparks at the contact point, an impact sound, a white flash on the victim and a flinch (the victim's chest and head lean away ~16°, 1.6× for heavy/crit hits, back in 0.32 s; `WeaponAnimator.flinch`, its own "react" layer). The victim also gets a short shove (`StatusService.shove`, `Config.MeleeShove` 9 studs/s; heroes with `knockback` keep theirs).
- **Issue 3b fixed:** a melee click up to `Config.MeleeBuffer` (0.5 s) before the swing is ready is kept and fires when ready (`InputController` `buffered`). The client predicts the combo step; the server accepts it if it is the next step or a restart (window + `Config.MeleeComboGrace`). Tested with real clicks: Barq clicked every 0.2 s → all 3 hits incl. the 85 finisher; Sakhr double-click 0.15 s → right + left punch; Hassad hook then LMB 0.15 s later → dummy pulled 12.5→8.2 studs and the swing hit with the follow-up bonus (112, crit).
- **Swings:** each melee hero has its own wind-up → strike → follow-through → recover style with per-key easing, and new swings blend from the previous pose (smooth combos): Tuwaiq `SpearThrust` (spear drawn back beside the shield, driven along the crosshair line; the whole spear hits), Sarim `GreatCleave` (raised high right, diagonal cleave to low left), Dirgham `HammerSlam` (two-handed lift behind the head, slam down in front), Sakhr `StoneJabRight`/`StoneJabLeft` (straights with chest rotation), Hassad `ScytheReap` (hooked far back right, wide flat reap; the shaft hits up close, the blade tip gives the edge bonus), Barq `KatanaRight`/`KatanaLeft`/`KatanaThrust`. Hero files use `swing` / `swings` (combo order), `hitRadius`, `hitFromGrip`.
- **Reach measured** (root to root, dummy straight ahead): Tuwaiq hits at 9 and 14, misses at 15.5; Barq 5; Sarim 9; Dirgham 8; Sakhr 5; Hassad 3 (75) and 7.5 (edge 105). Coverage grids per style were checked with an FK evaluator before writing the data.
- **Fixed on the way:** training dummies ignored server velocity changes (their humanoid controller cancelled them), so Dirgham's knockback moved a dummy 0.5 stud and Hassad's pull did nothing. `StatusService.impulse` now drives the same arc with a short `LinearVelocity` for non-player units (knockback 40 → 6.5 studs, pull → 5.4 studs, the dummy stays upright).
- Output had no script errors in the final run. Screenshots (Barq arc, Sarim wind-up, Hassad strike) are in the session notes folder `phase3_screenshots/`, not in the repo.

### Phase 4: HUD/UI upgrade (done 2026-12-02)
- **Direction A "Clean Pro"** (owner's pick from 5 Higgsfield references in `assets/ui/references/`): dark slate glass, thin warm-gold edges, cream glyph icons; Najdi only as light accents; PC only.
- **Assets** (owner approved each batch and the Roblox upload): 61 ability icons (12 heroes × 5 slots + Sarim's shield blast) and 12 hero portraits, made with Higgsfield `gpt_image_2_6` (exception to "Higgsfield = references only", owner's choice after ForgeGUI ran out of credits; ~89 credits). Najma and Reem wear hijab; Reem's portrait was regenerated so no hair shows. Sources: `assets/ui/icons/<Hero>_<Slot>.png` (transparent), `assets/ui/portraits/<Hero>.png`, `assets/ui/frames/UltHex.png`. The 3 ForgeGUI pilot icons are kept in `assets/ui/icons/forgegui/`.
- **Atlases:** `python tools/make_ui_atlas.py` packs everything into five 1024² atlases (`assets/ui/atlas/icons_1..4.png`, `portraits.png` incl. UltHex; cells of 256) and writes `src/shared/UIAssets.luau` (cells + `UIAssets.apply/icon/portrait`). Roblox image ids live in `assets/ui/atlas/ids.json`: icons_1 `136338979124141`, icons_2 `72993695755269`, icons_3 `110526931248042`, icons_4 `127750899031127`, portraits `112258087185200` (owner's account, user 993215604, all moderation-approved). Upload path (free): ForgeGUI `image_upload_authorize` → PUT the PNG to the signed URL → `image_upload_register` → `artifact_publish` (Image, connection `02f8eeb9-4c04-424a-881e-63905dbfaa61`) → `publication_status` for the asset id. If an atlas id is missing the UI draws fallbacks (glyphs, hero initial, a diamond for the ult).
- **HUD** (`src/client/HUD.luau`, shared look in `src/client/UIKit.luau`): bottom left portrait (team-color frame) + hero name/role + segmented health (25 HP per segment) with gold overshield extending the bar, a red damage chunk that drains, low-health pulse, blue barrier bar for tanks; bottom right icon tiles for RMB/Shift/E with a cooldown wipe + seconds, key chips, charge pips and a flash when ready; hex ultimate that fills from the bottom, READY state (gold pulse, "جاهز", icon lit, pop + screen glow + sound); weapon icon + ammo above. Roblox's own health bar is turned off.
- **Kills:** the big centered "كفو!" multi-kill text is gone. The killer gets a small line under the crosshair ("قضيت على …" + ×N chip). Side kill notices (`KillFeed.luau`): killer name + portrait, the ability icon, victim portrait + name, team colors, gold border when you are involved, ×N multi-kill tag. `CombatService` now adds `killerHeroId`, `victimHeroId`, `abilitySlot` (looked up from the ability's Arabic name; ability logic untouched) and `multi` to the `KillFeed` payload. The end screen ("KAFU!", "الكفو") is unchanged.
- **Overhead bars** (`src/client/Nameplates.luau`): enemies red, only within 70 studs and in line of sight (raycast every 0.1 s); allies in team color within 120 studs, also through walls; overshield and damage chunk; names up close; default Humanoid name/health hidden.
- **Phase 4 progress (checkpoint 2026-12-02, PC shutdown):** all Phase 4 work is done and pushed (last code commit `8e9ed17`); nothing was half-finished. Studio was stopped and saved; `KAFU.rbxlx` equals the build. Next step: none for Phase 4. Phase 5 starts from the main session. Waiting on the owner: look at the 5 screenshots (HUD, enemy bars, kill notice, ult ready) and say if anything should change.
- **Tested** in Play mode (Barq vs dummies): cooldowns, charges, overshield, damage chunk, ult fill/READY/use, a double kill (`slot=Ultimate multi=2`), notices and enemy bars. No script errors in Output. Screenshots: session notes folder `phase4_screenshots/` (not in the repo).

---

## 3. Project structure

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

---

## 4. Technical architecture & tool roles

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

---

## 5. Important scripts (details)

- `src/server/AbilityService.luau` — every ability by `type` (Melee, Deployable, Leap, Roar, Buff, …). Hero data drives it (`src/shared/Heroes/*.luau`: `type`, `input` press/hold/repeat, `cooldown`, `damage`, `range`, `arc`, `lunge`, …). Dirgham's ult: `ScaleTo(def.scale)` around line 1071.
- `src/server/CombatService.luau` — `raycast/classify` (head shot = part named `Head`), `enemiesInCone` (now only Siraj's flame and some abilities), `unitsInRadius`.
- `src/server/MeleeSweep.luau` — `segment(character, style, t, fromGrip)` rebuilds the blade; `start(opts)` runs a sweep on Heartbeat. Melee primaries go through `weaponSwing` in AbilityService.
- `src/shared/SwingStyles.luau` — one-shots (`Styles`) and holds (`Poses`) offsetting R/L/W/N joints and the grip (G); helpers `P` (arm: pitch, yaw, roll in degrees), `B` (waist/neck), `LA` (free left arm), `G` (blade tilt). Melee styles have `hold`, `active`, optional `limb`. Changing a melee style changes where it hits: re-check the reach in Play mode.
- `src/client/WeaponAnimator.luau` — plays SwingStyles; `hitStop`, `flinch`, `swingTime`. Supports Motor6D and AnimationConstraint.
- `src/client/InputController.luau` — keys → `UseAbility:FireServer(slot, phase, origin, direction)`; slots `Primary, Secondary, Mobility, Ability, Ultimate, Reload`.
- `src/server/TestService.luau` — `TestCommand "ult"` fills the ultimate (Studio only).
- Remotes for testing via MCP: `PickHero:FireServer(heroId)`, `UseAbility:FireServer(...)`, `TestCommand:FireServer("ult")`.

---

## 6. Design decisions & requirements (agreed)

- Najdi Saudi theme; nothing that contradicts Islam: no gods/deities, no crosses or other religious symbols (a cross-shaped star was replaced by diamonds), no death personified. **Female heroes (Najma, Reem) wear hijab and loose, modest clothing** (Najma's reference showed uncovered hair and tight clothes — changed on purpose).
- Hero 3D models: R15-compatible, weapon a separate model, outfit pieces separate where possible, ≤ ~10k triangles. Current style is stylized low-poly built by code (owner approved all looks).
- Accessories (capes, hoods, mane, shemagh, sleeves) are looks only — no hitbox.
- Wide bisht sleeves are separate accessories on the upper arms so they follow the arms.
- Always keep a fallback to the built-from-parts look if a model is missing.
- After every change: `python tools/build_place.py`, commit, push to the same branch.

---

## 7. Current issues (open)

1. ~~Old skins~~ **Fixed in Phase 1**: all 12 heroes are in `KafuAssets` and load in the rebuilt place. Still open: the stale `C:\Users\xxtro\Downloads\KAFU.rbxlx` exists; the owner must open only `Documents\mobablox\KAFU.rbxlx`. **Ask before deleting** the Downloads copy. Opening the place with `Start-Process` also opens an empty Studio start-page window next to it (harmless; it is not a place instance).
2. ~~Dirty `KAFU.rbxlx` / untracked `.fbm` folders~~ fixed in Phase 1 (rebuilt and committed).
2b. Observations from the Phase 1 screenshots (for Phase 2): ranged heroes (Raad, Theeb) hold the gun at shoulder height and it hides the head from a front-right view; Hassad's scythe blade is hard to see at rest; the team armband (Neon, `HeroCosmetics.Armband`, scaled from the part size) looks bulky on the model arms. None are errors.
3. ~~Melee feels wrong~~ **Fixed in Phase 3** (no lunge, weapon-true hits, hit-stop, flinch, new swings).
3b. ~~Dropped melee clicks / Hassad's swing after the pull~~ **Fixed in Phase 3** (click buffer, combo step, dummy impulse fix).
3h. (Phase 3, ability design) Hassad's pull (`pullTo`) uses speed `min(power, dist*2.2)` but the target is only in the air ~0.18 s, so it travels ~5 studs (12.5 → 8.2), not to "in front of the puller". Players fly the same arc. Revisit in the ability redesign.
3i. (Phase 3, numbers) Melee reach is now what the weapon really reaches; the `range`/`arc` fields of melee primaries only drive the arc VFX. Sakhr's fists reach ~6 studs (data says range 8); Tuwaiq's spear reaches ~13 to the body surface (data 11). Sync the numbers and the AbilityInfo text in the redesign.
3j. (Phase 3, looks) Model heroes are ~2 studs taller than the default R15 training dummies, so horizontal swings meet the dummies at head/shoulder height (against heroes they meet the chest). Swings are VFX-light (old crescent arcs, Roblox default sounds) until the VFX/sound phases. The "hold" pose makes melee arms ignore the run animation during a swing (intended).
3k. (Phase 3, testing) `PickHero` through the remote leaves HeroSelectUI's internal `open` flag set on the first pick, so clicks are ignored: press H once (check `KafuHeroSelect.Enabled` stays false). Unanchoring a dummy hands its physics to the nearby client: call `SetNetworkOwner(nil)` again. `screen_capture` ignores its camera arguments in Play mode (set a Scriptable camera in a RenderStep instead). To load a rebuilt place: stop Play, close Studio with **Don't Save** (saving would overwrite the rebuilt file with the old scripts), reopen `KAFU.rbxlx`; if two Studio windows are open, the second is read-only.
3c. (Phase 2, network) Hitscan and projectiles have no lag compensation: against the moving dummies the first bullets of a Raad burst and some Najma stars miss although the crosshair is on the target (anchoring the dummy gives 100% hits).
3d. (Phase 2, ability design) Theeb's trap fails silently when aimed at an enemy's body (it needs a ground point); Ghaith's rain cloud goes where the crosshair hits the world, so aiming at an ally puts it behind them; Najma's stars start from the orb wherever it is (on a far ally they fly from there); Reem's ult revive could not be tested solo (its 300 heal works).
3e. (Phase 2, numbers) Some numbers differ from `docs/GAME_DESIGN.md`: Hassad LMB 75 (doc 55), Barq HP 200 (doc 225), Theeb unscoped 60 (doc 56), Najma orb burst heal 160 (doc 120), Siraj ult ~140/s (doc 100), Najma ult ~88/s (doc 60). Sync in Phase 4.
3f. (Phase 2, looks) Siraj's ult light hides his model; buffs have little visible feedback; Raad/Theeb guns hide the head from front-right.
3g. (Phase 2, testing) The training dummies sit right next to the capture point: standing on their point side starts a capture and the round ends after ~2 min. MCP `execute_luau` has its own `require` cache, so editing `Config` from it does not affect the game.
4. **Abilities feel random** (owner): no synergy, no combos. Needs a review and redesign. Hassad's **mark** and the crosshair-targeted buffs were failing at close range because of the camera parallax; fixed in Phase 2 (`3d419c4`). The mark logic itself (+20%) always worked.
5. Procedural animations are basic; owner wants them to look "legendary". VFX and sounds should be much better (sounds are rbxasset defaults).
6. Roblox spawn warning "Instance outside of DataModel; could not read property Workspace.MeshPartHeadsAndAccessories" (harmless so far).
7. Pre-existing: built-from-parts head cosmetics disappear after spawn (moot once models are used).
8. ~~Never verified visually~~ Verified in Phase 2: ScopeUI round frame, the bow string, every weapon in hand, Sarim's form switch, Najma's floating orb.
9. (Phase 4, credits) ForgeGUI has 611 credits left (one generation costs 1600; refill 2027-01-01). Its free image upload/publish to Roblox still works. Higgsfield was used for the Phase 4 assets as a one-phase exception.
10. (Phase 4, icons) Icons match the current abilities. When Phase 5 changes an ability, make a new icon in the same style (Higgsfield, `image_references` = icon sheet job `bad75ec7-ed0b-4160-8752-5a1a83523f0e`, `background: "transparent"`, glyph only), save it as `assets/ui/icons/<Hero>_<Slot>.png`, run `tools/make_ui_atlas.py`, upload only the atlases that changed, update `ids.json`, run the script again and rebuild.
11. (Phase 4, layout) Roblox's PlayerList sits in the top-right corner over the kill notices when it is open (Tab). Consider hiding it in Phase 5 (menu) or moving the notices.
12. (Phase 4, testing) Studio MCP `screen_capture` does not draw BillboardGuis (the overhead bars); use computer-use screenshots of the Studio window. A Folder in PlayerGui is cleared on respawn, so billboards live straight in PlayerGui with `ResetOnSpawn = false`. Twice during testing the Windows Start menu opened over Studio after `user_keyboard_input`; click Studio's title bar to close it. Training dummies have no hero, so their notices show no portrait (intended).
13. (Phase 4, numbers) The doc/number sync from 3e was not done in Phase 4 (HUD only); do it with the ability redesign.

---

## 8. Next steps (priority order)

1. ~~Clean up Studio~~ and 2. ~~Finish the 11 models~~ — **done in Phase 1** (commit `f859fa5`). Always confirm with `list_roblox_studios` that exactly one KAFU instance is open, on `Documents\mobablox\KAFU.rbxlx`.
   - Screenshot recipe that works in Play mode: a client `RunService:BindToRenderStep` that sets a Scriptable camera every frame (the MCP resets `CameraType` after each `execute_luau`), move the character out of the cramped spawn room (e.g. to (-130, 3, 0) or (-110, 3, 0)) and hide `KafuHeroSelect`; move back to the spawn CFrame before the next `PickHero` (hero change only works in spawn). Then capture the Studio viewport with computer-use `zoom`.
3. ~~Per-hero test~~ **done in Phase 2** (see section 2).
4. ~~Fix melee~~ **done in Phase 3** (see section 2).
4b. ~~HUD/UI upgrade~~ **done in Phase 4** (see section 2). Original request kept for reference:
   - A clear player HUD: own health bar, the ability slots with cooldowns, and the ultimate charge, all readable at a glance.
   - **Enemy health bars in red above enemy heads** (BillboardGui), visible in combat; allies keep their team color.
   - **Kills:** stop showing the big centered "كفو!" multi-kill text (`HUD.luau` ~line 717). Instead, show a kill notice at the **side of the screen** with the **killer's hero portrait + name → victim's hero portrait + name** (extend `KillFeed.luau`). Portraits: prefer free `ViewportFrame` renders of `KafuAssets/<Hero>/Body`, or the Blender previews in `assets/export/previews/` (uploading images needs the owner). The end-of-round "KAFU!" screen and the "الكفو" title stay.
4c. **Main menu + hero shop + training map (Phase 5, owner request 2026-12-02, after the HUD is done):**
   - The game opens on a **main menu** first (layout like Paladins/Overwatch main menus, as inspiration only, no copying of their branding): the selected hero standing in a Najdi scene on one side, menu on the other: **العب (Play)**, **الأبطال**, **المتجر (Shop)**, profile, settings; a player card at the top (name, level, currency).
   - **Shop:** buy heroes. Owner's answers (2026-12-02):
     - The currency can be bought **both ways**: earned in game AND bought with Robux (developer products for currency packs).
     - Coins are earned by **playing matches and completing missions/quests** (daily/weekly missions).
     - **Levels:** every hero has its own level, and the account has a level too (XP from matches and missions).
     - **Prices:** two tiers, **medium** and **a bit expensive**.
     - Still open (ask at the start of Phase 5): which heroes are free at the start (suggested: one per role, e.g. Tuwaiq, Raad, Siraj), exact prices, and level rewards.
     - Needs persistence (DataStore/ProfileStore-style session locking) for coins, owned heroes, hero levels, account level and mission progress. Robux purchases via `MarketplaceService.ProcessReceipt` with idempotent receipts.
   - **Play → Training** for now: a dedicated training map (firing range with static and moving dummies, ally dummies for healers). The real match map (Diriyah, Al-Deera point) comes back once everything is tuned.
   - References first (Higgsfield mockups of the menu and shop, priced list, owner approval), then ForgeGUI assets, then build in Studio. PC only (see the UI direction in Phase 4).
5. **Ability redesign** (show the owner a plan first): give each hero a clear identity with combos and team synergy; fix broken ones (Hassad's mark, buffs); update `docs/GAME_DESIGN.md`, hero files and `AbilityInfoUI` text; keep names Islam-appropriate.
6. **Animation upgrade:** (keep `MeleeSweep` in sync: either sample the keyframe poses into SwingStyles-like data for the server, or keep the procedural melee styles as the hit source) move from procedural joint offsets to real keyframe animations (Roblox Animation Editor / `generate_animation` in Studio MCP; `KeyframeSequence` + `Animator:LoadAnimation`), with anticipation, follow-through and hit-stop.
7. **VFX upgrade:** better ParticleEmitters/Beams/Trails per ability, flipbook textures from ForgeGUI, camera shake and hit-stop; keep LegendaryEffects for ultimates.
8. **Sound upgrade:** ForgeGUI sound effects / Roblox audio library per ability, hit, footstep and UI.
9. **Final full-match test:** a whole round with dummies — capture, deaths/respawns, healing, round end, KAFU screen — and fix everything found.

The owner's open questions (answer them when relevant): how to make animations amazing, how to make movement "legendary", how to make VFX amazing, how to get better sounds → covered by steps 6–8.

---

## 9. Working rules

- Speak Saudi dialect. Show a plan before big work. Ask before deleting anything or spending credits.
- After every code change: `python tools/build_place.py`, commit (ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`), push to `claude/magical-heisenberg-3ffsba`.
- If Studio is open and MCP connected: run the game, read the Output, fix errors yourself.
- Luau style: tabs, StyLua (`stylua.toml`), selene; hero data lives in `src/shared/Heroes`, never hard-code hero stats elsewhere.
- New user-facing text in Arabic; keep names appropriate for Islam.
- PowerShell `Set-Content -Encoding utf8` adds a BOM: avoid it for Python files (or read with `utf-8-sig`).
- Studio's place files from the repo have CRLF line endings in script sources; normalize when doing text replacements through `execute_luau`.
- Never grant yourself Studio MCP permissions or enter API keys — the owner does that.

---

## 10. Already finished — do not repeat

- Repo clone, git identity, push access.
- Blender MCP add-on update and Blender 5.2 setup.
- Ability renames for Islamic appropriateness.
- KafuAssets loading code, fallback, hitbox rule, spawn without avatar items, off-hand skip.
- WeaponAnimator AnimationConstraint fix.
- extract/build persistence pipeline and Rojo mapping.
- Blender modeling of **all 12 heroes** + FBX/rig exports + previews (approved by the owner).
- Dirgham in-game setup and tests.
- Special weapon support in `WeaponModels` (glow, forms, bow string) and the Studio setup helper.
- **Phase 1:** Import 3D + KafuSetup of the 11 remaining heroes, `assets/KafuAssets.rbxmx` with all 12, rebuilt `KAFU.rbxlx`, every hero spawned with model + weapon in Play mode. Do not re-import (each import uploads new mesh assets to the owner's account).
- **Phase 2:** every slot of all 12 heroes tested in Play mode, hitbox checked on all model bodies, two fixes (leap landing `a88d97a`, crosshair aim `3d419c4`).
- **Phase 3:** melee fix (no lunge, weapon-true sweep, hit-stop + flinch + shove, click buffer / combo step, per-hero swings, dummy impulse fix), all six melee heroes tested with real clicks (`16098ac`, `82cafb3`).
