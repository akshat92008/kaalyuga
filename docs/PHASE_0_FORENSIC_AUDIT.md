# Phase 0 — Forensic Asset, Code & Provenance Audit

**Date:** 2026-12-08  
**Target Engine Decision:** **Godot 4.4+ (Standard / MIT)** for Act I Vertical Slice & Steam Demo  
**Target Hardware Ceiling:** MacBook Air M3 (8 GB unified RAM)  
**Scope Rule:** Keep 100% of original `v7` narrative (`engine/v7StoryEngine.ts`); migrate runtime gameplay out of the 13.5k-line Next.js/Three.js monolith (`components/game/KaliyugaArena.tsx`).

---

## 1. Environment & Tooling Status (Verified on Machine)

| Tool | Status | Action Required |
|---|---|---|
| `brew` (`/opt/homebrew/bin/brew`) | **Installed** | Ready to install Godot & Blender cleanly |
| `godot` / `godot4` | **Not Installed** | Install via `brew install --cask godot` (Godot 4.4+) |
| `blender` | **Not Installed** | Install via `brew install --cask blender` (needed for `.fbx` -> `.glb` decimation) |
| `python3` (`/usr/local/bin/python3`) | **Installed** | Ready for pipeline tooling |
| `node` / `npm` / `tsx` | **Installed** | Used to export `v7` story/boon TypeScript data into Godot JSON |

---

## 2. Raw Disk Footprint & Clutter Findings

- `public/` consumes **811 MB** across **434 media files**: `203 .fbx`, `102 .png`, `54 .mp3`, `28 .jpg`, `25 .mp4`, `16 .wav`, `6 .glb`.
- **Root-level unreferenced clutter (~1.2 GB+):** The workspace root currently holds duplicate `.zip` archives (`Meshy_AI_*.zip`, `Pro Melee Axe Pack (7).zip`, `Creature NPC Pack.zip`, `kaliyuga-repository-audit-&-engineering-workbench*.zip`, `untitled*.zip`), loose `Gemini_Generated_Image_*.png` files, and a nested `demon slayer/` Next.js copy. None of these root duplicates should ship into the Godot project; archive or remove them after verifying backups.

---

## 3. Asset Provenance & Action Matrix

### A. Character & Weapon 3D Models (`public/models/` & `public/kaalyuga/`)

| Model Directory / Asset | Verified Role Assignment (Fixes Clones) | Condition / Action Needed | License Status (`docs/ASSET_LICENSING.md`) |
|---|---|---|---|
| `public/kaalyuga/rudra/rigged.fbx` (`Meshy_AI_Ashen_Warborn`) | **Rudra (Player)** | **Partial — Heavy Mesh (`493,632 verts`):** Decimate to 15k–25k tris in Blender, attach `blade_root`/`blade_tip` weapon sockets, export `.glb`. | Meshy paid tier receipt required for Steam commercial build |
| `public/kaalyuga/parashu/weapon.fbx` + `Bloodforged_Trident_A` | **Rudra Weapons** (`Parashu` / `Vajra-Shula`) | **Working (Needs `.glb` export):** Align grip origin + `blade_root` / `blade_tip` sockets. | Meshy paid tier check |
| `public/models/Meshy_AI_Skullclad_Warlord_20261031_texture_fbx` | **Kala-Bhairava Susanoo (Spectral Armor Frame)** | **Replaces Rudra-Cloned Susanoo:** Do **not** clone Rudra's rig (`SkeletonUtils.clone`). Render as distinct spectral armored silhouette. | Meshy paid tier check |
| `public/models/Meshy_AI_Crimson_Skull_Warlord_biped` | **Asura / Rakshasa Vanguard Enemy** | **Replaces Rudra-Cloned Enemy Variant 0:** Eliminates enemy looking like blue-tinted Rudra. | Meshy paid tier check |
| `public/models/Meshy_AI_Infernal_Maw_Sovereign_20261025_texture_fbx` + `Infernal_Maw_biped` | **Elite / Vrikodara Sovereign** | **Working (Convert `.fbx -> .glb` + decimate).** | Meshy paid tier check |
| `public/models/Meshy_AI_Horned_Warlord_of_the_Bloodforge_20261031_texture_fbx` | **Lohakara / Bloodforge Warden** | **Working (Convert `.fbx -> .glb` + decimate).** | Meshy paid tier check |
| `public/models/Meshy_AI_Runebound_Minotaur_Warlord_20261025_texture_fbx` + `public/kaalyuga/dundubhi/` + `bellhorn/` | **Dundubhi (Region 1 Vanguard Boss)** | **Working:** Has native `mutant_*.fbx` & `bellhorn` clips; export clean `.glb`. | Meshy + Mixamo |
| `public/models/Meshy_AI_Molten_Warlord_20261031_texture_fbx` | **Elite Ash-Brute / Sanctuary Guardian** | **Working (Convert `.fbx -> .glb` + decimate).** | Meshy paid tier check |
| `public/models/Meshy_AI_Sovereign_of_the_Eternal_Wheel_20261031_texture_fbx` | **King Mahabali / Later Boss Reserve** | **Keep for Region 3.** | Meshy paid tier check |
| `public/models/Meshy_AI_Bloodbound_Titan_1025042731_texture_fbx` & `Bloodbound_Warlord` | **Brute / Shielded Warden Variants** | **Working (Do NOT apply `Bloodbound_Warlord` skin onto Rudra's `Ashen_Warborn` mesh).** | Meshy paid tier check |

### B. Environment, Animations, VFX & Audio

| Category | Workspace Source | Phase 0 Verdict | Action Plan |
|---|---|---|---|
| **Modular 3D Temple Pieces** | `public/kaalyuga/env3d/*.glb` (`temple_pillar`, `sanctum_arch`, `war_dais`, `brass_brazier`, `kurukshetra_obelisk`, `shrine_lantern`) + stone/brass maps | **WORKING — Keep 100%** | Import directly into Godot `assets/env3d/` to build true 2.5D *Hades* isometric dioramas. |
| **Mixamo Animation Packs** | `public/animations/` (`pro_melee_axe`, `creature_pack`, `lite_magic`, `longbow_*`) & `public/kaalyuga/anims/` | **WORKING — Keep** | Royalty-free for compiled commercial games per Mixamo terms. Trim windups in Blender (`60%` Mixamo + `30%` custom + `10%` procedural). |
| **Combat VFX Flipbooks** | `public/kaalyuga/vfx/clean_*.png`, `telegraph_*.png`, `ds_*` | **PARTIAL / KEEP SELECTIVELY** | Keep clean transparent telegraphs (`telegraph_cone/slam/roar/charge`) and ink sparks (`clean_parry_sparks_4x2.png`). Replace generic floating ring crescents with Godot socket-bound 4-layer ribbon trails. |
| **MP4 Video Arenas (`25 mp4`)** | `public/videos/*.mp4`, `public/kaalyuga/arena/dundubhi_chamber.mp4` | **RETIRE FROM GAMEPLAY** | Drop video backgrounds completely from combat rooms; they break isometric depth, camera follow, shadows, and Godot video compatibility. |
| **Audio & Voice (`54 mp3`, `16 wav`)** | `public/audio/*`, `public/kaalyuga/audio/voice/ElevenLabs_*.mp3` | **PLACEHOLDER ONLY FOR PROTOTYPE** | Keep SFX (`mixkit-*`, `drum.wav`, `hit.wav`) only during Act I vertical-slice dev. **Rule:** Zero Suno/AI music & zero unverified voice tracks in public Steam demo/1.0; replace with original DAW multi-stem tracks + verified CC0 SFX. |
| **Narrative Data** | `engine/v7StoryEngine.ts`, `lib/game/boons.ts`, `lib/game/hubDialogues.ts` | **CANONICAL TRUTH** | Exported straight to `godot_kaliyuga/data/` JSON (`story_v7.json`, `boons_v7.json`, `hub_dialogues.json`). |
