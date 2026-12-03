# Phase 6: hero abilities

## تقرير الصباح ☀️

صباح الخير! **قدرات كل الـ 12 بطل الجديدة صارت داخل اللعبة**، وجربت كل بطل في ماب التدريب: كل خانة، على الدمى الثابتة والمتحركة والرامية، والشفاء على الحلفاء. الـ Output نظيف بدون أخطاء.

**الكوميتات (كلها مرفوعة):** `b7c8440` القدرات · `1eaec64` جداول GAME_DESIGN · `331329c` + `315c55a` الأيقونات.

### جرّب هذي أول

1. **صارم:** اضغط RMB عشان يتحول درع، ولاحظ إن LMB وShift وE تتغير وأيقوناتها تتغير معها. بعدين جرب E (الضربة الصاعدة) وهو سيف.
2. **رعد:** امسك LMB (الرشاش يسرع شوي شوي)، واضغط E (التثبيت) وكمل إطلاق، وShift (قفزة الرعد 30 خطوة).
3. **برق:** امسك E لين ثانية وفك (السلّة)، ولاحظ موجات البرق مع كل ضربة LMB.
4. **غيث:** Q (السيل) على الدمى: تندف بعيد وتبقى مكانها ثانيتين. وعلى الحلفاء: يتشافون 150.
5. **نجمة:** LMB على حليف، بعدين Shift: تنتقل جنبه. وQ: 4 نجوم تروح لأكثر الحلفاء تضرر.
6. **طويق:** شغّل رافعة الرماة، وامسك الدرع قدام الرامية كم ثانية، بعدين Shift على دمية: الاندفاعة تضرب أكثر من 40.

### وش تغير لكل بطل

**التانكات**
- **طويق:** الدرع يخزن عُشر الضرر اللي يصده (لين +60) ويضيفه لاندفاعة الدرع. الاندفاعة لو صدمت العدو بجدار: ضرر زيادة وتوقيف 0.8. رمية الحربة تخترق وتبطّئ. الزلزال يوقف 1.5 بدل 2.
- **صارم:** وضعين كاملين. سيف: الضربة الثقيلة، قفزة الصارم، **الضربة الصاعدة** (جديدة، ترفع العدو). درع: **ضربة الدرع**، **دفعة الدرع**، العزيمة. الألتميت يرجعه سيف.
- **ضرغام:** **انقضاض** على العدو اللي تأشر عليه (لين 30 خطوة)، والزئير يبطّئ ويرجّع لك 40 صحة عن كل عدو. الغضب: موجة أرض مع كل ضربة، والانقضاض يرجع كل 3 ثواني.
- **صخر:** جدار الصخر **ينفجر لقدام** لو ضغطت مرة ثانية. اندفاع الأرض يبطّئ اللي حولك. **رمية الصخرة** بدل جلد الصخر. السجن 3 ثواني والطلقات تعدي بين الأعمدة.

**الدمج**
- **حصّاد:** الخطّاف يسحب العدو لين قدامك وضربتك عليه +50%. **القطفة** (E) بدل الوسم: انقضاض بضربة منجل، الضرر ضعف إذا صحته تحت 40%، وترجع إذا قتل.
- **برق:** **سلسلة البرق**: كل ضربة تطلق موجة برق. خطوة البرق شحنتين وتضر اللي تعدي منه. **السلّة** (E): تشحن وتفك موجة برق طويلة 60→140.
- **رعد:** الرشاش يسرع مع الإطلاق. **قفزة الرعد** بدل الزحلقة. **التثبيت** (E) بدل التسارع: ما تتحرك، ضرر أقل عليك 30%، طلقات بدون نهاية.
- **ذيب:** الفخ يوقف 0.8 وينزل تحت حتى لو أشّرت على عدو. **عين الذيب**: الطلقات بالزوم مشحونة على طول وتخترق الأعداء.

**الهيلرز**
- **سراج:** نفس القدرات، والألتميت صار شكله أنظف (عمود نور فوق راسه، ما يغطي جسمه).
- **نجمة:** **نقلة النجمة** (Shift) بدل الطفو: تنتقل جنب الحليف اللي كرتك عليه. **الكوكبة** (Q): 4 نجوم لأكثر 4 متضررين.
- **غيث:** **رشّة الماء** تنزل بقوس وتشفي وتضر في مكانها. سحابة المطر تلحق الحليف. **السيل** صار موجة تدف الأعداء وتشفي الحلفاء 150.
- **ريم:** ما تغيرت، وجربتها وتشتغل.

**أنظمة**
- خانة تقدر تضغطها مرة ثانية (جدار صخر، التثبيت) تلمع ذهبي.
- لو القدرة ما اشتغلت (مثلاً نقلة النجمة بدون حليف) ما ينحسب عليك كولداون.
- الدمى الرامية صارت تضرب الدروع، والدمية اللي تندف تبقى مكانها ثانيتين قبل ترجع.

### الأيقونات
9 أيقونات جديدة بنفس ستايل المرحلة 4 (صارم ×2، صخر، حصّاد، رعد ×2، نجمة، برق، غيث). أيقونتين قديمتين صارت لدرع صارم. الباقي يناسب القدرات فما غيرته.
**ملاحظة:** ForgeGUI ما كان متصل في هالجلسة، فرفعت الأطالس الأربعة من Studio نفسه (مجاني، على نفس حسابك). الأرقام الجديدة في `assets/ui/atlas/ids.json`.

### اللي ما خلص
- **مهرة (البطل 13) ما سويتها.** مودلها يحتاج أتحكم بالشاشة في Studio (Import 3D)، وهذا يحتاج موافقتك وانت نايم. وما أبي أحطها بشكل مؤقت مو بروفشنل. خطتها كاملة جاهزة تحت.
- رفعت كل الأبطال في كوميت واحد بدل كوميت لكل بطل، لأن كل القدرات تمشي على نفس ملفات الأنظمة.

### أشياء انتبه لها وقت التجربة
- طلقات الدمى الرامية ضعيفة، فتخزين طويق في التدريب يطلع صغير (+1 لكل طلقة). ضد لاعبين حقيقيين يكون أكبر. وما فيه رقم على الشاشة يوريك كم خزّنت: لو تبيه أضيفه.
- ألتميت سراج: أول ثانية فيه وميض قوي وبعدين يهدى. لو تبيه أخف قولي.

---

## Technical notes

### Systems added or changed (src/)
- `AbilityService`: Reap, ChargeRelease (hold), Blink to the orb's ally (lands on the near side), Constellation, Brace (recast), Leap `distance` + `takeoffBlast`, Shield `storeBlocked` (uses the barrier's absorbed amount), `slashWave` on melee swings, splash-on-impact projectiles (`splashHeal`), flat sweeping waves (`sweepRadius`, `healAllies`, knockback), Sarim's `modeAbilities` (ShieldPrimary/Mobility/Ability). `setMode` moved above its first use. A handler that returns `false` now sends the slot state back, so the client drops its predicted cooldown.
- `InputController`: `arcTo` holds flat velocity for the air time; Leap `distance` branch; crosshair LOS ignores units.
- `HUD`: recast slots pulse gold and are never shown as blocked or cooling. `ScopeUI`: full charge during Wolf Eye.
- `CombatService`: kill-feed icon for mode abilities is `mode .. slot`.
- `TrainingService`: shooter dummies fire at shields (LOS ignores barriers, bolts carry damage); a pushed static dummy waits 2 s off its pad before going home.
- `Effects`: Siraj dawn light rewritten (column above the head, rotating shafts, soft ground wash); Ghaith "Splash" area style.
- `tools/make_ui_atlas.py`: Sarim has three form icons (`FORM_SLOTS`). 63 icons in 4 atlases.

### Icons
- New (Higgsfield `gpt_image_2_6`, references the Phase 4 sheet job `bad75ec7-…`, transparent): `Sarim_Ability`, `Sarim_ShieldPrimary`, `Sakhr_Ability`, `Hassad_Ability`, `Raad_Mobility`, `Raad_Ability`, `Najma_Mobility`, `Barq_Ability`, `Ghaith_Ultimate`.
- Reused: old `Sarim_Ability` → `Sarim_ShieldAbility`, old `Sarim_ShieldPrimary` → `Sarim_ShieldMobility`.
- Atlas ids (uploaded with Studio `upload_image`; ForgeGUI was not connected): icons_1 `120367686462774`, icons_2 `119680839294116`, icons_3 `93492342567506`, icons_4 `114948959801148`. Portraits unchanged.

### Play test log (training map)
Every hero, every slot, against static, moving and shooter dummies, and heals on the ally dummies. Checked in the damage/status logs and with screenshots. Examples: Najma's Constellation put 4 stars on the 4 most hurt allies; the Flood healed 5 allies for 150 each and pushed a dummy 14 studs; Raad's Thunder Jump goes 29 studs; Tuwaiq's stored damage rises while blocking shooters; Najma's Star Shift lands 3 studs from the ally on the near side. Output: no errors.

### Muhra (hero 13): plan ready, not started
Design: `docs/ABILITY_REDESIGN.md` §5 and the Muhra rows of the implementation table. Order when the owner approves:
1. Reference images (Higgsfield, images only): front, side, combat pose, the twin khanjars. Modest: hijab, litham, loose short abaya over wide trousers, desert colors.
2. Blender model with `tools/blender/kafu_blender.py` (same pipeline as Phase 1 heroes), export FBX.
3. Studio Import 3D (needs computer use, so the owner must be awake to approve access), then KafuSetup like the other heroes.
4. `src/shared/Heroes/Muhra.luau` (Damage, order 5, weapon `TwinKhanjar`): LMB melee combo 35/35/60; RMB 3-dagger fan with 3 charges; Shift pounce (crosshair target, usable from walls, reset on kill); E Mirage (transparency for distant enemies, +30% speed, first hit +50%); Q 5 s dagger dance. Passive wall run 1.5 s + wall jump in `InputController`.
5. HeroSelect must fit 13 heroes; 5 icons + portrait in the Phase 4 style; atlas rebuild and upload.
