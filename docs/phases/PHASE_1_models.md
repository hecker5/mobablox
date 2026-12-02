# Phase 1: hero models in game (done 2026-12-01)

Moved out of PROJECT_HANDOFF.md on 2026-12-02 to keep the handoff short. Read only when the current task needs it.

### 3D models
- **All 12 heroes are modeled in Blender** (stylized low-poly, built by code, 3.4k–7.4k triangles each), one FBX + rig JSON per hero in `assets/export/`, preview renders in `assets/export/previews/`.
- **All 12 heroes are in the game (Phase 1, done 2026-12-01, commit `f859fa5`).** `assets/KafuAssets.rbxmx` holds Dirgham, Tuwaiq, Sarim, Sakhr, Hassad, Barq, Raad, Theeb, Siraj, Najma, Ghaith, Reem, each with `Body` (15 R15 MeshParts + Accessories + Humanoid) and `Weapon` (Grip + markers). The 11 were re-imported in one clean Studio window (File → Import 3D batch), set up with `ServerStorage.KafuSetup` (fitError ≤ 0.0011 studs for every hero), saved, extracted and rebuilt. The rebuilt `KAFU.rbxlx` was reopened and every hero was spawned in Play mode with `PickHero`: each loads its model, accessories and weapon Tool (screenshots in the session notes folder `phase1_screenshots/`, not in the repo). Each Import 3D batch uploads new mesh assets to the owner's account, so do not re-import unless a model changes.
- `assets/export/<Hero>.fbm/` (importer side-folders with the palette PNG) are now tracked for all 12.
- **Dirgham** was also tested earlier (hitbox through cape/mane, swings, ult scaling).
