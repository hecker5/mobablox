# مجسم حصّاد v2 (تجربة الخط الجديد للمجسمات)

## سجل التقدم (Progress log — resume point)

| # | Step | Status | Notes |
|---|---|---|---|
| 1 | Model sheet (A-pose, no scythe, 4 views) | ✅ | `gpt_image_2_6` 4k high, job `b3746cb5-01f9-4f73-913f-ef0df99fcdab` (3.25 cr). Sheet `assets/heroes/hassad/ref/sheet_v1.jpg`, crops `view_front/left/back/right.png` (same scale, 1769 px squares). |
| 1b | Scythe sheet (side + front) | ✅ | `gpt_image_2_6` 4k high, job `4671c9d3-9526-47a7-9f2a-625ea6efeef7` (3.25 cr). Crops `scythe_side.png`, `scythe_front.png`. Glow lines asked as abstract lines, no runes/letters. |
| 2 | Body image-to-3D | ✅ | Tripo H3.1 multiview (front, left, back, right), texture+PBR, detailed/detailed. Job `85d2623a-9c92-4e4b-bd01-ac1f3aacb3ba`, **18 credits**. GLB (65 MB, not in git): https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261203_105613_85d2623a-9c92-4e4b-bd01-ac1f3aacb3ba.glb → save as `assets/heroes/hassad/gen/hassad_tripo_85d2623a.glb` |
| 2b | Scythe | ✅ traced | Built in Blender from the side view instead of AI 3D (a thin flat blade comes out cleaner, 0 credits). `python tools/blender/heroes/hassad_v2_scythe_trace.py` → `assets/heroes/hassad/scythe_profile.json`. |
| 3a | Normalize + R15 split (classify) | ✅ | Tripo GLB → `work/hassad_v2_stage1.blend` (turned to face −Y, 6.4 studs, decimated 2M→150k). `tools/blender/heroes/hassad_v2.py` `classify()` gives every face a part (15 R15 + Cloak + Flaps). Joints in `J`. |
| 3b | Build: decimate, cut, cap, pose arms | ✅ | `cut()` decimates the whole mesh to 32k first (per-part decimation tore the chest), head/hands weighted, then cuts at part borders and caps small flat joint loops (2.5k tris). Tripo UVs kept (re-packing shattered into slivers; Tripo gives ~100 texels/stud at 1K, face included). `assemble()` swings the arms to 10° from down around the shoulders and moves the body axis to y=0. Saved `work/hassad_v2_stage2.blend`. |
| 3c | Scythe weapon | ✅ | `scythe()`: flat blade slab from the traced outline (triangle_fill), round shaft loft, violet glow strips (Neon) on both blade faces + shaft. 2,100 tris. Markers Grip / TrailA (blade tip) / TrailB (heel). |
| 5 | Studio import + KafuSetup | ✅ | File → Import 3D of `Hassad_v2/Hassad.fbx`, `KafuSetup` fitError **0.00075**, 15 body + 2 accessories + 2 weapon parts, all textured (importer uploaded the color + scythe maps). Play test on the training map passed (see report). Saved, `extract_assets.py`, `build_place.py` (commit `37ba963`). Rebuilt place reopened with Don't Save: Hassad loads with 19 meshes + Scythe tool, LMB works, Output clean. |
| 4 | Previews + FBX export | ✅ | `export()` → `assets/export/Hassad_v2/` ; `previews()` → `assets/export/previews/Hassad_v2_*.png`. Blend: `work/hassad_v2_final.blend` (not in git). |

Credits: images 6.5, 3D 18 (of 60) → **24.5 total**.

---

## التقرير (بالسعودي)

### وش انسوّى
- **شيت مرجعي** لحصّاد (A-pose، 4 زوايا، بدون المنجل) + **شيت للمنجل** (جانبي وأمامي) من Higgsfield `gpt_image_2_6`. المراجع كلها في `assets/heroes/hassad/ref/`.
- **الجسم**: Tripo H3.1 multiview (أمام/يسار/خلف/يمين) مع texture وPBR، بعدين تنظيف كامل في Blender:
  - لفّيناه يطالع −Y، وطوله نفس طول حصّاد القديم تقريباً (قمة الكبّوس ~6.4 ستد).
  - خفّضنا المجسم من 2 مليون مثلث إلى ~32 ألف، مع حماية الوجه واليدين.
  - قسّمناه **15 قطعة R15** + **Cloak** (العباءة من ورا) + **Flaps** (الأطراف القدّام)، وسكّرنا فتحات المفاصل.
  - نزّلنا اليدين من الـ A-pose إلى 10° عن الوضع المستقيم لتحت، عشان يركب على أنميشن Roblox.
- **المنجل**: ما استخدمنا AI 3D له (الشفرة الرقيقة تطلع خربانة). تتبّعنا الصورة الجانبية بـ OpenCV وبنيناه في Blender: شفرة مسطحة، عصا مدوّرة، طوق برونزي، وخطوط بنفسجية تتحوّل Neon. وفّر علينا كريدت وطلع أنظف.
- **الكبّوس واللبس المحتشم** محفوظين مثل الكونسبت. ما فيه كتابة ولا رموز على المنجل، خطوط مجرّدة بس.

### الكريدت
| البند | الكريدت |
|---|---|
| صور (شيتين × 3.25) | 6.5 |
| 3D (Tripo H3.1 للجسم) | 18 |
| المنجل | 0 (Blender) |
| **المجموع** | **24.5** (3D صرفنا 18 من 60) |

### القديم مقابل الجديد
الصورة: `assets/export/previews/Hassad_v2_vs_v1.png` (القديم يسار، الجديد يمين).

| | القديم (v1) | الجديد (v2) |
|---|---|---|
| الشكل | بلوكات بسيطة | شخصية واقعية مع texture مرسوم وتفاصيل جلد وقماش |
| الوجه | مرسوم مسطح | وجه 3D كامل مع عيون بنفسجية مضيئة |
| المثلثات | قليلة | ~36.5 ألف إجمالي، أكبر قطعة الراس 8.5 ألف (تحت حد الـ 20 ألف) |
| الـ texture | ألوان سادة | atlas واحد 1024 للجسم + 512×1024 للمنجل (+ normal/ORM اختياري) |
| المنجل | 7.35 ستد، الشفرة توصل 3.9 لقدّام | 7.4 ستد، الشفرة توصل 2.7 لقدّام (TrailA/TrailB بنفس المعنى) |
| النظام | 15 R15 + rig JSON | نفس النظام بالضبط، يشتغل مع KafuSetup بدون أي تعديل في الكود |

**ليش R15 مقسّم مو skinned؟** لأن KafuSetup و`ReplaceBodyPartR15` وhitbox القطع و`MeleeSweep` كلها تشتغل على القطع زي ما هي. الـ skinned يحتاج تغيير في الكود والأنميشن، وهذا بعدين (Phase 7) لو بغينا.

### الملفات
- `assets/export/Hassad_v2/Hassad.fbx`: 19 mesh (15 R15 + Cloak + Flaps + Scythe + ScytheGlow)
- `assets/export/Hassad_v2/Hassad_rig.json`: rig v2 (القطع، الـ attachments، Grip، TrailA/TrailB)
- `assets/export/Hassad_v2/Hassad_color.png`, `Hassad_normal.png`, `Hassad_orm.png` (1024) و`Hassad_scythe.png`
- السكربتات: `tools/blender/heroes/hassad_v2.py` (التنظيف والتقسيم والمنجل والتصدير والمعاينات) و`hassad_v2_scythe_trace.py`
- **ملف `assets/export/Hassad.fbx` القديم ما انلمس.**

### خطوات الإدخال في Studio (للجلسة اللي ماسكة Studio، بعد موافقة المالك)
1. في Studio: **File → Import 3D** واختر `assets\export\Hassad_v2\Hassad.fbx`، بنفس إعدادات الأبطال الثانيين، عشان ينزل كـ `Workspace.Hassad`. شيل حصّاد القديم من Workspace قبلها أو سمّه باسم ثاني.
2. طلّع كود الـ rig:
   ```
   python tools/rig_to_lua.py assets/export/Hassad_v2/Hassad_rig.json
   ```
3. شغّل اللي يطلع في Command Bar:
   `require(game.ServerStorage.KafuSetup)(HERO, D, ROOT, WEAPON_MAIN, DEFAULT_FORM)`
   وتأكد إن `fitError` قريب من الصفر.
4. حط الـ textures: `Hassad_color.png` على قطع الجسم، و`Hassad_scythe.png` على Scythe. الـ ScytheGlow يصير Neon تلقائياً.
5. احفظ، بعدين `extract_assets.py` ← `build_place.py` (شغل الجلسة الرئيسية).
6. اختياري: SurfaceAppearance فيه `Hassad_normal.png` و`Hassad_orm.png` عشان يطلع أفخم.

### مشاكل مفتوحة
- **قطع ثابتة (rigid)**: مع المشي ممكن العباءة تدخل في الرجلين، وتبان فواصل خفيفة عند المفاصل. الحل الكامل skinned mesh بعدين.
- **اليدين مفتوحة**: ما فيه قبضة، فالمنجل ماسكه بالـ Grip بس. لازم نشيك عليه في اللعبة.
- **مدى الشفرة** صار 2.7 بدل 3.9. ما يأثر على الضرب (الـ Primary مقذوف والـ Secondary دائرة)، بس أثر الـ Trail بيطلع أقصر.
- **مقاسات الجسم واقعية**: الـ Root صار على 3.15 بدل 2.95، فلازم نشيك على HipHeight والأنميشن في Studio.
- **الوجه** حوالي 60 بكسل في texture الـ 1024. يبان زين من مسافة اللعب، بس مو close-up سينمائي.
- **صور المعاينة**: المنجل فيها ممسوك بوضعية عرض بس، والـ Grip الحقيقي في الـ rig.
- كل Import يرفع meshes جديدة لحساب Roblox.

---

## الإدخال في Studio والتجربة (2026-12-03)

**انسوّى:** File → Import 3D لـ `Hassad_v2/Hassad.fbx`، بعدها `KafuSetup` (fitError = 0.00075 ستد)، حفظ، `extract_assets.py`، `build_place.py`، وفتحت الـ place من جديد وجرّبته. حصّاد القديم انشال من `KafuAssets` بعد ما تأكدنا إن الجديد شغّال، ونسخته القديمة موجودة في تاريخ git.

**وش جرّبت في Play (ماب التدريب):**
| البند | النتيجة |
|---|---|
| شاشة اختيار البطل (معاينة 3D) | ✅ يطلع كامل مع المنجل |
| idle / مشي / جري / قفز | ✅ الأنميشن شغّال، والرجلين على الأرض (HipHeight 3.15، والقدم فوق الأرض بـ 0.03 ستد تقريباً) |
| المنجل في اليد (Grip) والـ Trail | ✅ ماسكه صح، والـ Trail يطلع مع كل ضربة |
| LMB (رميات) | ✅ تضرب الدمية (‎-200 / -300) |
| RMB (دوائر) | ✅ اندفاع ودائرة (‎-350) |
| Shift (ضربة الحاصد) | ✅ ظل وضربة (‎-550) |
| E (رمي المنجل + انتقال) | ✅ ضرب (‎-400) وانتقل للهدف |
| Q (انقضاض) | ✅ يطلع فوق، علامة الهبوط، ونزول مع غبار |
| Hitbox (الضرب عليه) | ✅ الراس والصدر والحوض والرجلين كلها تنضرب. العباءة والأطراف ما تصد الضرب (CanQuery off) |
| ارتفاع الـ nameplate | ✅ ما يحتاج تعديل، يطلع 2.2 فوق مركز الراس، يعني فوق الكبّوس |
| Output | ✅ ما فيه أخطاء |

الصور: `assets/export/previews/Hassad_v2_ingame_*.png` (hero_select, idle, walk, cloak_back, lmb_trail, q_plunge).

**ما انسوّى:** SurfaceAppearance (normal/ORM). يحتاج رفع صورتين كـ assets دائمة على الحساب، وشكله زين بدونها. لو بغيتوه، هو خطوة لحاله.

### وش تجرّبون أنتم (بالعين)
1. اختاروا حصّاد وامشوا واجروا شوي من **الجنب ومن ورا**: شوفوا إذا العباءة تدخل في الرجلين بشكل يضايق (القطع ثابتة، فالعباءة ما تتحرك مع الرجل).
2. شوفوا **اليد اليمين في الـ idle**: ذراعه ممدود لقدّام وماسك المنجل واقف (نفس وضعية الأدوات في Roblox). هل عاجبكم أو نبي أنميشن خاص؟
3. **الـ Trail** صار أقصر من قبل (الشفرة توصل 2.7 بدل 3.9). شوفوا إذا الضربة تبان كفاية.
4. **الوجه من قريب** في شاشة اختيار البطل: واضح ولا يبي texture أعلى؟
5. **في مباراة مع لاعب ثاني**: الـ nameplate والهيلث بار فوق راسه، وهل الطول الجديد (أطول شوي من حصّاد القديم) يفرق في التصويب؟
