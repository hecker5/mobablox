# KAFU (كفو) — Project Handoff (short)

Read this whole file (it is short on purpose). Open the detail files below ONLY when your task needs them.
Last updated: 2026-12-03 evening. RESUME HERE: Phases 4b + 6b done, Hassad v2 model in game. Next: owner tests Hassad v2, decides Theeb headshot (3000 one-shots 2000-2500 heroes, or ~1800), then Phase 7 (first person). Gemini works only in worktree `../mobablox-gemini` (branch `gemini/economy`, tasks `docs/agents/GEMINI_TASKS.md`); review + merge it when its report says done.

**Talk to the owner in Saudi dialect. Write prompts and reason in English.** Show a plan before big work. Ask before deleting files or spending credits.

## 0. Quick facts

| What | Value |
|---|---|
| Repo | `github.com/hecker5/mobablox`, branch `claude/magical-heisenberg-3ffsba` |
| Local clone | `C:\Users\xxtro\Documents\mobablox` (the ONLY working copy) |
| Place file | `KAFU.rbxlx` in the clone, built by `python tools/build_place.py`. Ignore `Downloads\KAFU.rbxlx` (stale). |
| Studio | MCP `Roblox_Studio`. Always `list_roblox_studios` first; exactly one KAFU instance, writable. Close with **Don't Save** before loading a rebuilt place. |
| Blender | **Blender 5.2** with the MCP add-on (port 9876). 1 Blender unit = 1 stud. |
| Platform | **PC only.** |

## 1. The game

Roblox hero shooter (Overwatch/Paladins style) with a **Najdi Saudi** identity. Two teams, **Gold (الذهب)** vs **Turquoise (الفيروز)**, capture the point **الديرة** on the map **الدرعية**; the winners see **KAFU!** and the best player gets **"الكفو"**.
12 heroes. Tanks: Tuwaiq طويق, Sarim صارم, Dirgham ضرغام, Sakhr صخر. Damage: Hassad حصّاد, Barq برق, Raad رعد, Theeb ذيب. Supports: Siraj سراج, Najma نجمة, Ghaith غيث, Reem ريم. Hero data: `src/shared/Heroes/*.luau`; design: `docs/GAME_DESIGN.md`. A 13th hero (an original agile dagger assassin, inspired by a Maeve-like playstyle, NOT a copy) is planned with the ability redesign.

## 2. Phases (one session each; the owner approves before the next)

| # | Phase | Status |
|---|---|---|
| 1 | 11 hero models in game | ✅ `docs/phases/PHASE_1_models.md` |
| 2 | Per-hero test | ✅ `docs/phases/PHASE_2_hero_test.md` |
| 3 | Melee fix | ✅ `docs/phases/PHASE_3_melee.md` |
| 4 | HUD/UI (Clean Pro look, red enemy bars, side kill notices with portraits) | ✅ `docs/phases/PHASE_4_hud.md`; **4b ✅** map ×1.5 + bounds, health ×10, HUD v2, hero select (`docs/phases/PHASE_4B_ui_v2.md`) |
| **5** | **Main menu + hero shop + Najdi training map built in Blender** (owner moved it first on 2026-12-02) | **IN PROGRESS**: references + Blender map approved; kit imported once into Studio (`KafuMaps/Training`), map built from `TrainingLayout` with dusk lighting, training is solo; main menu built as a flat screen from the reference art (العب → تدريب → hero → map, M back); training stations wired (dummies, shooters + lever, aim challenge, healing majlis) and a مغرب/عشاء setting. Shop, missions, levels and Robux deferred until after the ability phase. `docs/phases/PHASE_5_menu_map.md` |
| 6 | Ability redesign: coherent, self-contained kits + the 13th hero | ✅ all 12 kits in game; **6b ✅** (Reem, Siraj, Barq, Hassad, Theeb) per `docs/phases/PHASE_6B_kit_rework.md`; Muhra still to build. **Hassad v2 model ✅ in game** (image-to-3D pilot, `docs/phases/PHASE_HASSAD_model.md`); other 11 heroes to follow the same pipeline. `docs/phases/PHASE_6_abilities.md` |
| 7 | **First-person camera + viewmodels** (owner 2026-12-03) together with keyframe animation (keep `MeleeSweep` in sync); auto third person for shields and some ults; pilot on Hassad; refs APPROVED `assets/ui/references/first_person/` | next after 4b |
| 8 | VFX | later |
| 9 | Sound | later |
| 10 | Full-match test (the real match map comes back) | later |

## 3. Phase 5 requirements (owner, 2026-12-02)

- **Main menu first** when the game opens. Layout inspired by the Paladins/Overwatch main menus (never copy their branding or art): the selected hero's 3D model standing in a Najdi scene on one side; menu on the other: **العب** (→ **تدريب** for now), **الأبطال** (hero gallery), **المتجر** (shop), **المهام** (missions), profile, settings; a player card at the top right (name, account level bar, coins, premium currency). Use the Phase 4 "Clean Pro" UI look (`src/client/UIKit.luau`). Hide Roblox's PlayerList in the menu.
- **Training map, built in Blender, Najdi style, polished:** a dedicated training ground (mud-brick walls, towers, palms, wooden doors, Sadu accents) with a firing range with distance markers, static and moving enemy dummies, ally dummies that lose health for healers, a small capture-point practice zone, a mobility/parkour course (walls, ledges, rooftops), and spawn/hero-select spots. Performance-friendly (modular kit, sensible triangle counts, simple collisions). The old code-built Diriyah map (`MapBuilder`) stays in the code for the later match map.
- **References first:** Higgsfield reference images of the training map (and the menu) go to the owner, who says yes or no BEFORE any Blender or Studio work.
- **Shop/economy** (after menu + map): coins earned by playing and completing missions AND buyable with Robux; premium currency too; every hero has a level and the account has a level; hero prices in two tiers (medium, somewhat expensive). Still to ask the owner: which heroes are free at start (suggest one per role: Tuwaiq, Raad, Siraj), exact prices, level rewards. Needs DataStore persistence with session locking; Robux via `MarketplaceService.ProcessReceipt` (idempotent).

## 4. Rules that always apply

- Nothing that contradicts Islam: no gods, crosses or religious symbols, no death personified. Female heroes wear hijab and loose clothing.
- Najdi identity as accents; the UI and abilities should read like Paladins/Overwatch. No "كفو" text on kills.
- Tool roles: **Blender** = all 3D. **Higgsfield** = references (and, by the owner's choice, the Phase 4 icons). **ForgeGUI** = 2D assets and free Roblox image upload (its paid generation is nearly out of credits until 2027-01-01). **Studio** = the game. **Claude** = the orchestrator.
- Credits: show a priced list and get approval before any paid generation, unless the owner asked for that exact generation.
- After every code change: `python tools/build_place.py`, commit (message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`), push. When another session shares the checkout, commit with `git commit -- <your paths>`, never `-a`.
- Luau: tabs, StyLua, selene. Hero stats only in `src/shared/Heroes`. User-facing text in Arabic.
- Checkpoint often (commit + push + a short progress note here); the owner may stop at any time.

## 5. Where to find details

| Need | File |
|---|---|
| Code structure, pipelines (3D hero import, Studio setup), important scripts, testing tips | `docs/TECH_NOTES.md` |
| Open issues (numbers to sync, ability bugs, network, testing pitfalls) | `docs/OPEN_ISSUES.md` |
| What a finished phase did and how | `docs/phases/PHASE_<n>_*.md` |
| Ability redesign plan | `docs/ABILITY_REDESIGN.md` |
| Hero references, UI assets and atlas ids | `docs/HERO_REFERENCES.md`, `assets/ui/atlas/ids.json` |
