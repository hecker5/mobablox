# Tasks for Gemini (Antigravity)

You work ONLY in this folder: `C:\Users\xxtro\Documents\mobablox-gemini` (a git worktree on branch `gemini/economy`).
Claude (the main orchestrator) works in `C:\Users\xxtro\Documents\mobablox` on branch `claude/magical-heisenberg-3ffsba` at the same time, with Roblox Studio open. Claude reviews your branch and merges it.

## Rules (always)
- IMPORTANT: your earlier hero select work (commit a8d1f5e in the main folder) was accepted; Claude's UI session finishes and tests it in Studio. Do not edit it again, and from now on never write in `C:\Users\xxtro\Documents\mobablox`.
- Read `PROJECT_HANDOFF.md` section 4 (rules) first. Talk to the owner in Saudi Arabic. All user-facing game text is Arabic.
- **Never** touch the other folder (`...\mobablox`), never push to `claude/magical-heisenberg-3ffsba`, never open/edit Roblox Studio or `KAFU.rbxlx`, never run `tools/build_place.py`.
- Commit on `gemini/economy` after every finished sub-step (`git commit -m "..."`, then `git push -u origin gemini/economy`), and add a line to `docs/agents/GEMINI_REPORT.md` each time, so a stop never loses work.
- No paid generation of any kind (no image/3D/audio credits). Ask before deleting any file.
- Luau style: tabs, StyLua (`stylua.toml`), selene (`selene.toml`). Tools are pinned in `rokit.toml` (rojo, selene, stylua, lune). Run `selene src` and `stylua --check src` before each commit if the tools are installed.
- Do NOT edit these (another session is changing them right now): `src/client/*` (HUD, MainMenu, HeroSelectUI, Nameplates...), `src/shared/Heroes/*`, `src/shared/Config.luau`, `src/server/TrainingMap.luau`, `src/server/CombatService.luau`, `src/server/AbilityService.luau`, `assets/**`, `tools/**`. If you truly need a change there, write it as a note in your report instead.

## Task 1: economy, progression and missions backend (server only, no UI)

This is the deferred "Step E" of Phase 5 (`docs/phases/PHASE_5_menu_map.md`, section "Decided" at the end, and `PROJECT_HANDOFF.md` section 3 "Shop/economy"). Owner decisions so far:
- Coins are earned by playing and by completing missions, and can also be bought with Robux. There is also a premium currency (gems).
- Every hero has a level, and the account has a level.
- Free heroes at start: Tuwaiq (طويق), Raad (رعد), Siraj (سراج). The other 9 cost coins in two tiers: 3000 (medium) and 6000 (somewhat expensive). Propose which hero goes in which tier in the config with a one-line reason each; the owner confirms later.
- Robux developer product ids don't exist yet (the owner creates them later): keep them as clearly marked placeholders in config.

Build, as new files:
1. `src/shared/Economy.luau`: all numbers in one place: hero prices and tiers, free heroes, coin/XP rewards per match event (win, loss, kill, assist, healing done, objective time, match played), training rewards (small, capped per day), account and hero level curves, level-up rewards, mission definitions (daily ×3 and weekly ×3 pools, Arabic titles), dev product placeholders (coin packs, gem packs).
2. `src/server/DataService.luau`: player profiles in DataStore with **session locking** (UpdateAsync lock holding the server's JobId + timestamp; steal a stale lock after a timeout; release on leave and in `game:BindToClose`), autosave every few minutes, retries with backoff, a `version` field with migrations, and an in-memory fallback when DataStore isn't available (Studio without API access) that logs one clear warning. Profile: coins, gems, owned heroes, account xp/level, per-hero xp/level, missions state, processed purchase ids, settings.
3. `src/server/EconomyService.luau`: server-validated add/spend for coins/gems, `buyHero(player, heroId)` (price check, already-owned check, atomic), and an **idempotent** `MarketplaceService.ProcessReceipt` (record the PurchaseId in the profile before returning `PurchaseGranted`; never double-grant; return `NotProcessedYet` when the profile isn't loaded).
4. `src/server/ProgressionService.luau`: account and hero XP/levels from match events, level-up rewards, exposed as small public functions other services can call (`onKill`, `onAssist`, `onHeal(amount)`, `onObjectiveTime(seconds)`, `onMatchEnd(won)`, `onTrainingActivity()`).
5. `src/server/MissionService.luau`: daily/weekly mission rolls (reset at 00:00 Asia/Riyadh), progress from the same events, claim rewards, one reroll per day.
6. Client contract (data only, no UI): replicate what the UI needs as Player attributes, matching the names the hero select screen you wrote already reads: `Coins`, `Gems`, `AccountLevel`, `AccountXP`, `AccountXPMax`, and per hero `HeroLevel_<HeroId>`, `HeroXP_<HeroId>`, `HeroXPMax_<HeroId>`, `HeroOwned_<HeroId>`. Add the remotes you need for buy/claim/reroll in a NEW file `src/shared/EconomyRemotes.luau` (don't edit `Remotes.luau`). Document the contract in your report so Claude can wire the menu, shop and hero-select UI to it.
7. Do not wire it into `src/server/init.server.luau` yourself. Instead, write the exact lines to add in your report; Claude does it on merge.
8. Tests with lune in `tests/` (look at `tests/Combat.spec.luau` for the pattern): level curves, price/ownership checks, receipt idempotency (mock store), mission reset timing, session-lock steal logic (pure functions you factor out so they can be tested without Roblox).

Done = all files committed and pushed on `gemini/economy`, tests passing with lune, and `docs/agents/GEMINI_REPORT.md` (in Saudi Arabic for the owner + an English technical section for Claude): what you built, how to test, the client contract, the init lines, the proposed price tiers, open questions.
