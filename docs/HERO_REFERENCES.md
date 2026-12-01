# صور مرجعية للأبطال (Turnaround Sheets)

صور مرجعية لكل بطل: 4 لقطات (من قدام، و3/4، ومن الجنب، ومن ورا). انولّدت بـ Higgsfield (GPT Image 2.6، بدقة 2K).
الغرض منها: نصمم الأبطال 3D في Blender على أساسها، وبعدها ندخلهم في Roblox Studio.

| البطل | الاسم | الدور | الصورة |
|---|---|---|---|
| طويق | Tuwaiq | تانك | [Tuwaiq.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132017_39bbe196-be0c-4546-92e8-3c7eb6427d1e.png) |
| صارم | Sarim | تانك | [Sarim.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132019_b3e567db-15de-4012-82e1-beb58edda347.png) |
| ضرغام | Dirgham | تانك | [Dirgham.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132016_03063109-9f90-499a-b395-c423aecd16f1.png) |
| صخر | Sakhr | تانك | [Sakhr.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132018_ebe470f4-8c8a-491c-93f2-89f82d67ade7.png) |
| حصّاد | Hassad | دمج | [Hassad.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132019_c23c82b5-7429-4964-b34c-8704464af710.png) |
| برق | Barq | دمج | [Barq.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132021_426eb122-416b-4093-8685-99f8c9af601e.png) |
| رعد | Raad | دمج | [Raad.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132017_2410c68a-29e6-45fe-b9f4-893ccdcaaa8f.png) |
| ذيب | Theeb | دمج | [Theeb.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132022_28999075-c203-4318-8eda-4e19ae93462e.png) |
| سراج | Siraj | هيلر | [Siraj.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132020_6f23d36a-46c3-4338-9631-2c9b44426370.png) |
| نجمة | Najma | هيلر | [Najma.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132018_f13e59ae-54fb-40c7-9a70-f7c58aa5d34d.png) |
| غيث | Ghaith | هيلر | [Ghaith.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132047_cbef9065-3faa-4338-a094-70d745110cb2.png) |
| ريم | Reem | هيلر | [Reem.png](https://d8j0ntlcm91z4.cloudfront.net/user_3KgOQaIlHF3AG6VqnrPAVMu8QRk/hf_20261130_132044_97d54523-a825-4329-86c8-a6d2f6dab4d6.png) |

## الخطوات الجاية (على جهازك)

1. افتح Blender، وشغّل اتصال Blender MCP من الشريط الجانبي (N ← BlenderMCP ← Connect).
2. افتح Claude Code في مجلد `mobablox` وقول له مثلاً:
   > صمم ضرغام في Blender على أساس صورته في `docs/HERO_REFERENCES.md` كمودل لـ Roblox: شخصية R15، وسلاحه قطعة لحاله، وأقل من 10 آلاف مضلع. بعدها صدّره FBX ودخّله في Studio.
3. ابدأ ببطل واحد لين يطلع الشكل زين، وبعدها كمل على الباقين.

البرومبتات اللي ولّدت الصور موجودة في `docs/hero_reference_prompts.json`.

## وين تنحط المودلات وكيف الكود يلقاها

الكود يدور على مودل البطل في `ReplicatedStorage/KafuAssets/<HeroId>`، وإذا ما لقاه يرجع للشكل المبني من القطع:

- `Body` (Model): قطع R15 بأسمائها (`Head` و`UpperTorso` و`LeftHand`...) مع الـ rig attachments، وأي Accessory (العباية، والشعر، والخوذة). لو فيه Humanoid بداخله ناخذ منه `HipHeight`.
- `Weapon` (Model أو قطعة وحدة): فيه Attachment اسمه `Grip` مكانه في قبضة اليد. اتجاه -Z لقدام، و+Y طالع من القبضة لفوق. ولو تبي أثر للضربة حط `TrailA` و`TrailB` على حافة السلاح.

ملف `KAFU.rbxlx` ينبني من `src` بس، فعشان المودلات ما تضيع:

1. افتح `KAFU.rbxlx` في Studio، وجهّز `ReplicatedStorage/KafuAssets`، واحفظ (Ctrl+S).
2. شغّل `python tools/extract_assets.py`، وهذا ينسخ المجلد لـ `assets/KafuAssets.rbxmx`.
3. شغّل `python tools/build_place.py`، وهذا يرجّع المجلد لـ `ReplicatedStorage` في الملف الجديد.
