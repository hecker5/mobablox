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
| 3c | Scythe weapon | ⏳ | next |
| 4 | Previews + FBX export | — | |

Credits so far: images 6.5, 3D 18 (budget 60 for 3D).
