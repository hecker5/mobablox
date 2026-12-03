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

---

## التقرير (تم، 2026-12-03)

كل الأبطال الخمسة تعدّلوا وتجرّبوا في Play على خريطة التدريب، والـOutput نظيف. Commits: ريم `0358953`، برق `a28d877`، حصّاد `f2df6fc`، سراج `23a139a`، ذيب `4abf30c`، الأيقونات `ae3fff9`.

### جرّب أول شي
1. **ذيب:** امسك RMB على دمية 50 خطوة واضرب. الزوم صار يدخل بنعومة، والماوس بنفس الإحساس داخل الزوم وبرّاه، والطلقة تنزل على الكروس بالضبط.
2. **سراج:** اضرب دمية 4 مرات (تطلع فوقها 4 علامات)، بعدها E: ينشل ثانية. جرّب RMB على الحليف المصاب (يطلع "اضغط RMB").
3. **حصّاد:** Q، اختر مكان بالماوس (تطلع علامة على الأرض)، وبعدها LMB ينقض.
4. **برق:** RMB والدمية تضربك، أو جرّب E (طيف البرق).
5. **ريم:** Shift: قفزة لورا وبعدها سرعة.

### وش تغيّر
- **ريم:** القفزة كانت شبه ما تتحرك لأن التحكم بالهوا كان يوقفها. الحين قفزة عالية لورا 35 خطوة وبعدها +40% سرعة 2.5 ثانية.
- **برق:** كل الضربات الثلاث تطلع موجة تمشي لين 55 خطوة بسرعة 70 (30، 30، والثالثة أكبر 50). داش أبطأ (0.4 ثانية) يلف ويضر كل اللي حوله (7 خطوات). الصد صار وقفة ثانية ما ينضرب فيها، وإذا انضرب يرد بموجة 80. E صار طيف البرق.
- **حصّاد:** نصال سم ترتمي لين 70 خطوة (30 + سم 40 على 8 ضربات) و30% من كل ضرره يرجع له صحة. خطوة الحاصد، دوائر الحصاد (45/45/70)، قذفة المنجل مع انتقال، وانقضاض الحاصد مع علامة الهبوط.
- **سراج:** عدّة جديدة كاملة: شرار الفانوس مع العلامات، لمسة النور، الغياب، الاشتعال، دوّامة السراج. الشعاع واللهب والانزلاق وفانوس الحوش ونور الفجر انشالت من الكود.
- **ذيب:** وش كان غلط:
  - هزة الكاميرا كانت تنحط على الكاميرا نفسها، وكاميرا روبلوكس تقرا اتجاهها من الكاميرا، فكل هزة كانت تحرّك التصويب شوي ويبقى (قسناها: كل طلقة بالزوم تزيح التصويب ~0.1 درجة، وبدون زوم 3 أضعاف).
  - حساسية الزوم كانت ثابتة 0.45 والصح 0.38، وتتغير مرة وحدة والزوم لسه يتحرك.
  - الكاميرا كانت تنط 5 خطوات لقدام في فريمين وقت الزوم.

  الحين:
  - الهزة والارتداد للشكل بس وترجع بالضبط.
  - الطلقة على خط الكاميرا النظيف.
  - الحساسية تمشي مع الزوم.
  - الكاميرا تنزلق للعين في 0.15 ثانية وجسمك يختفي.

### أرقام غيرتها عن المواصفات وليش
- **حصّاد، خطوة الحاصد:** الجاذبية 0.6 بدل أخف من كذا، لأن 0.45 كانت طايرة زيادة وتلخبط الحركة.
- **حصّاد، E:** اسمها "قذفة المنجل" بدل "لعنة الموت"، عشان نبعد عن أسماء الموت.
- **حصّاد، Q:** زدت علامة على الأرض تبين وين بتنزل، والنزول يوقف قبل الهدف بخطوتين ونص عشان ما تطيح فوق العدو.
- **سراج، E:** الشفاء 15 لكل علامة (المواصفات ما كانت واضحة). شلل الأربع علامات ثانية كاملة (أعلى من حد الشلل العادي 0.8).
- **سراج، LMB:** سرعة الكرات 75 وبين كل طلقة 0.42 ثانية، عشان تنشاف وتتصوّب.
- **برق، الضربة الثالثة:** موجتها 50 ضرر.
- **الأيقونات:** صارت 10 مو 9: سراج 5، حصّاد 4 (RMB، Shift، E، Q؛ أيقونة LMB القديمة تمشي)، وبرق 1.

### أشياء مفتوحة
- قفزات صارم وضرغام ورعد بدون هدف فيها نفس مشكلة التحكم بالهوا اللي كانت في ريم. ما لمستها لأنها برا هالمرحلة.
- علامات سراج والأشرطة فوق الروس ما تطلع في صور Studio. تأكدت منها من حالة اللعبة، بس شيّك عليها بعينك.
- كرة دوّامة السراج ممكن نخليها تروح أبعد إذا حسيتها قصيرة.
- جدول "مهارات السفاحين" في GAME_DESIGN تحدّث. الطعنة من الخلف انشالت لأن ما فيه بطل يستخدمها الحين.

### تعديلات بعد تجربة المالك (الجولة الثانية)
- **حصّاد، ضرره كان عالي مرة:** نزلت ضرره كله. نصل LMB صار 20 والسم 24 (كان 30 و40)، يعني تقريباً 73 ضرر بالثانية من بعيد بدل 117. هذا أقل من رعد (قرابة 140 من قريب) وبرق (ضربات قريبة). سرقة الصحة صارت 20% بدل 30%، عشان ما يصير صعب ينقتل.
  - **RMB:** الدوائر 12، 12، 16 (كانت 9، 9، 13)، والضرر 35، 35، 55. الاندفاعة بعد كل دايرة صارت 13 خطوة (كانت 6). جربتها: كل وحدة تمشي قرابة 14 خطوة.
  - **Shift (خطوة الحاصد):** تطول 5 ثواني (كانت 3)، والكولداون 11 بدل 8 عشان ما تصير شغالة على طول. ضربة الدايرة صارت 12 خطوة (كانت 9) و55 ضرر. جربتها: صادت دمية على بعد 11.5.
  - **E:** 40 ضرر (كان 50).
  - **Q:** 120 ضرر (كان 150)، والسم 8 كل نص ثانية بدل 10.
- **برق، طيف البرق:** 3.5 ثانية (كان 2.5). الكولداون نفسه 12، لأنه مناعة كاملة وما أبي أطوله زيادة.
- **سراج، صار مثل الفكرة اللي تبيها (بأسمائنا وشكلنا):** الكرة تعدي الأعداء وتصيب وتعلّم كل اللي في طريقها. 10 طلقات (كانت 6)، والتعبئة 1.6 ثانية. الضرر 22 بدل 45، يعني قرابة 50 بالثانية، ضرر يساعد الفريق بس. الاشتعال صار 20 لكل علامة (4 علامات = 80 وشلل ثانية). جربتها: كرة وحدة صادت دميتين وعلّمتهم، والاشتعال سوّى 80 وأعطاه +8%.
- **ما تغيّر:** شفاء لمسة النور (110 للحليف و40 لسراج)، الغياب، والدوامة.
