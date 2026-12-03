# Phase 4b: UI v2, health ×10 and hero select (+ training map fix first)

Owner's notes, 2026-12-03. Runs AFTER Phase 6b (same Studio, same hero files). One session.

## Part 1: training map fix (do first, small)
- The map feels too small: heroes look like giants next to the houses. Scale the whole training map up (start ×1.5, judge in Play from the hero's camera: a door should be clearly taller than a hero). Do it in the builder / `tools/map_to_lua.py` (positions, part sizes, piece scale, light ranges, marker paths, dummy paths), not by re-importing the kit.
- A dash can take the player out of the map. Add tall invisible boundary walls around the yard (CanCollide, CanQuery false, transparent), and a fallback: anyone below the floor or outside the bounds returns to the spawn.

## Part 2: health ×10 and rebalance (Paladins scale)
- The owner wants health like Paladins (~2000 for a normal hero). Multiply every health, damage, heal, shield, absorb, DoT and lifesteal-cap number by 10 in `src/shared/Heroes/*.luau` and in every system that has its own numbers (dummies, shooter dummies, healing pads/bleed, Config, StatusService, MatchService, ult charge if it is damage-based, kill/assist thresholds). Then review every hero so the kits stay consistent (time-to-kill, heal per second vs damage per second, tank vs squishy) and fix the Arabic ability descriptions so the numbers they show match.
- Search for hard-coded numbers (`grep -rn "damage\|heal\|Health"`), don't trust only the hero files.

## Part 3: HUD v2 (APPROVED reference: `assets/ui/references/v2/hud_B.png`)
- Player panel bottom left: portrait, big health number "current / max", a long segmented bar (1 segment = 250 health), white fill with a soft glow, a red "recent damage" trail that drains after the hit, a pale-blue shield layer at the right end.
- Above-head bars: enemy red segmented bar with a dark outline and the name above; ally the same in turquoise.
- Floating numbers, stacked neatly like the reference: white normal hits, larger gold crit/headshot with a small burst, small purple poison ticks, green heals with "+". Dark outline + drop shadow, punchy pop-in, readable at 1080p. Combine very fast ticks so the screen doesn't flood.
- Keep the existing Clean Pro look (`src/client/UIKit.luau`), the ability bar, ult hexagon, team score and the side kill notices.

## Part 4: hero select (APPROVED reference: `assets/ui/references/v2/select_B.png`)
- Cards, not just names: each card is the hero's portrait (`assets/ui/portraits/<Hero>.png`, already uploaded), a small Arabic name, a hexagon level badge, and a thin XP line. Grouped in three rows by role (دفاع، هجوم، دعم) with a short role line, as in the reference. The selected card glows gold.
- Left side: the selected hero large (their real model or portrait), big name, role tag, "مستوى البطل" with the XP bar, a short description, and a gold "اختر" button.
- The reference's names and pictures are placeholders: use our 12 heroes. No locks yet (the shop is deferred); hero level and XP read from player data if it exists, else level 1 and an empty bar.

Done = all four parts tested in Play, build + commit + push, and a short Saudi-Arabic report with screenshots appended here.

## Progress (resume points)
- Part 1 done `237a3b1`: map x1.5 (`TrainingMap.SCALE`), boundary walls, return-to-spawn. Tested in Play.
- Part 2 done: health/damage/heal/shield x10 in all 12 heroes + Config, dummies, shooters, bleed, ult (`Config.UltPerHealth` 0.1), MVP score; rebalance: tanks 4500-5000, Sakhr punches 450/700, Reem heal arrow 450, Najma 600/s, Ghaith splash heal 300; descriptions updated. Tested in Play.
- Part 3 done: HUD v2 - `SegmentBar` (250 HP chips, white fill + glow, red trail, pale-blue shield), overhead bars red/turquoise with names, `DamageNumbers` stacks (white / gold crit burst / purple poison column merged / green heal), heal markers sent from `CombatService.heal`, training dummy labels moved under the feet. Tested in Play.
- Part 4 done: hero select (`a8d1f5e`, select_B) play-tested; fixed the "اختر" text (dark ink on gold, bigger) and the 3D hero framing (whole body in frame). Tested in Play.
