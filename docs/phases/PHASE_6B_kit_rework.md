# Phase 6b: kit rework after the owner's first test (2026-12-03)

The owner tested the Phase 6 kits and asked for these changes. **APPROVED** (Hassad's ult chosen: "انقضاض الحاصد").
Mechanics may borrow ideas from other games (Seris, Zhin, Vora, Khaleed, Vendetta). Names, looks and effects must stay our own. Numbers are starting values: tune them in Play.

## Reem
- **Shift, قفزة الغزال:** the leap now barely does anything; find out why (Leap handler / client `movement.Leap`). Make it a clear backward leap (~35 studs back, higher). After the leap: **+40% speed for 2.5 s** to escape.

## Siraj (new kit; remove the beam, flame, glide, lantern post, Dawn Light)
- **LMB, شرار الفانوس:** medium-size round light orbs from his hand. ~90 studs range, not too fast. 45 damage, 6 shots, R reloads from the lantern. Each hit puts a **mark** on the enemy (max 4 per enemy, shown on the enemy).
- **RMB, لمسة النور:** when the crosshair is on an ally, the HUD shows "اضغط RMB"; press to heal that ally 110 and Siraj 40. Cooldown ~4 s.
- **Shift, الغياب:** invisible to enemies for 2.5 s (teammates see him faint), faster. Attacking reveals him.
- **E, الاشتعال:** every marked enemy in view (≤60 studs) takes 25 per mark; enemies with 4 marks are stunned 1 s. Siraj takes the marks: per mark +2% damage and +2% healing for 6 s (cap 20%), and heals himself 15.
- **Q, دوّامة السراج:** throws a light ball; where it lands it pulls enemies to its centre for 2 s. Nothing else.

## Barq
- **LMB:** all 3 swings fire a slash wave (now only short): swings 1 and 2 a wave, swing 3 a bigger, stronger wave. Range ~55 studs (was 14), slower (~70 instead of 120) so it can be seen and aimed.
- **Shift (dash):** slower so it can be seen (0.22 → ~0.4 s); damage hits all around him in a wider radius (4 → ~7), like a spinning dash. Keep 2 charges.
- **RMB, الصد:** a 1 s guard stance, no damage taken. If hit during it, he answers with a strong slash wave forward (80) when it ends.
- **E, طيف البرق** (replaces السلّة): becomes a shadow for 2.5 s, +40% speed, immune to ALL damage, can't attack. Nothing else.
- **Q:** unchanged.

## Hassad
- **LMB:** swings right then left; each swing throws a big scythe-blade projectile that travels far (~70 studs) at medium speed (aim and lead it). Lower hit damage (~30) + a fast poison: many small numbers (e.g. 8 ticks over ~1.2 s, ~40 total). Lifesteal 30% of all his damage, poison included.
- **Shift, خطوة الحاصد** (replaces the dash): 3 s of +45% speed and a floaty, lighter movement. The first attack during it becomes a circle around him: 70 damage + 0.8 s stun (ends the buff).
- **RMB** (replaces the hook throw): a circular sweep around him (radius ~9) then a very short dash (~6 studs); recast up to 3 times within 3 s; the third circle is bigger (~13) and stronger (45/45/70).
- **E** (replaces القطفة; the owner called it "لعنة الموت", assumed to be E): throws the scythe far (~40 studs), 50 damage to whoever it hits, then he teleports to where it landed automatically.
- **Q, انقضاض الحاصد** (replaces دوّامة المنجل): leaps high and floats up to 2 s while choosing where to land, then dives: 14-stud circle, 150 damage, 1 s stun, leaves a poison pool for 3 s.

## Theeb
- The owner: the aim is "not right and not smooth". Test the scope in Play and fix: mouse sensitivity while scoped (`SCOPE_SENSITIVITY`), zoom tween, the shot landing exactly on the crosshair (camera ray vs muzzle), the recoil shake (`Effects.luau` ~line 497), the charge feel. Make it precise and smooth.

## Icons
About 9 new ability icons (Siraj ×5, Barq ×1, Hassad ×4) in the Phase 4/6 style. Use the recipe in `docs/phases/PHASE_4_hud.md`. Higgsfield images are approved (no videos).
