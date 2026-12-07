# Kaliyuga: The Bleeding Crown — Asset & Commercial Licensing Audit

This document tracks all third-party libraries, 3D models, skeletal animations, textures, audio assets, and typography used by the main game (`app/`, `components/`, `lib/`, `engine/`, `public/`) and verifies commercial readiness.

## 1. Engine, UI & Typography (Open-Source Licenses)
| Package / Asset | Version / Source | License | Commercial Use Status |
|---|---|---|---|
| `next`, `react`, `react-dom` | `15.5.x` / `19.2.x` | MIT | Permitted (retain license notice in distribution) |
| `three` & `three/addons/*` | `0.187.x` | MIT | Permitted |
| `lucide-react` | `1.16.x` | ISC | Permitted |
| `@fontsource/*` / Google Fonts (`Cinzel`, `Plus Jakarta Sans`, `JetBrains Mono`, `Noto Serif Devanagari`) | Google Fonts | SIL Open Font License 1.1 (OFL-1.1) | Permitted (embed/bundle freely; do not sell font files standalone) |

## 2. Original Code, Shaders & Hand-Crafted VFX
- All game simulation (`lib/game/rules.ts`, `combatPipeline.ts`, `boons.ts`, `modernCombat.ts`), custom WebGL/GLSL cel & VFX shaders (`lib/game/demonSlayerShader.ts`, `elementalCrestShaders.ts`, `agniPainterlyShaders.ts`, `webglDemonSlayerVfx.ts`, `painterlyVfxAtlas.ts`), art-direction profiles (`lib/game/artDirection.ts`), and React/Tailwind HUD components are original project code owned by the repository authors.
- Clean flipbook sprite sheets under `public/kaalyuga/vfx/` (`clean_*.png`, `telegraph_*.png`) are curated project combat VFX assets cleared from raw frames with transparent backgrounds for commercial builds.

## 3. 3D Character & Weapon Models (`public/models/`, `public/kaalyuga/`, `new_3d_assets/`)
- Meshes prefixed `Meshy_AI_*` (Rudra / Ashen Warborn, Dundubhi / Bellhorn Warlord, Vrikodara / Crimson Skull Warlord, Horned Warlord of the Bloodforge, Wardens, Embermaw Mace, Bloodforged Trident, Parashu, Crescent Reaver, Molten Oni Aegis) were generated via Meshy AI (`meshy.ai`).
  - **Commercial Requirement**: Commercial ownership and redistribution require generation under an active **Meshy Pro / Max / Enterprise** paid subscription tier (CC BY 4.0 attribution required only if exported under free tier — **no free-tier Meshy exports are permitted in commercial release**). Confirm subscription receipts before storefront launch.

## 4. Skeletal Animations (`public/kaalyuga/anims/`, `new_3d_assets/Animations/`)
- Retargeted FBX animation packs (`Great Sword Pack`, `Pro Melee Axe Pack`, `Pro Sword and Shield Pack`, `Pro Magic Pack`, `Creature Pack (4)` / `public/kaalyuga/anims/*`) originate from **Adobe Mixamo**.
  - **Commercial Requirement**: Adobe Mixamo grants a **royalty-free license for commercial games/film** when animations are embedded in compiled/packaged games; **standalone redistribution of raw FBX clips as asset packs is prohibited**. Keeping them served only for game runtime (and packaged bundles) complies with Mixamo terms.

## 5. Audio, Music, Voice & Video Environments (`public/audio/`, `public/kaalyuga/audio/`, `public/videos/`, `public/assets/`)
- **ElevenLabs Voice Clips** (`public/kaalyuga/audio/voice/ElevenLabs_*.mp3` — Savitri, Rudra, Dundubhi, Vrikodara, Lohakara): Generated via ElevenLabs v4. Commercial use requires generation under a paid **ElevenLabs Starter/Creator/Pro+** plan; verify commercial license coverage for synthesized voice IDs prior to release.
- **2D Arenas, Concept Art, Flipbooks & Ambient Videos** (`public/assets/aistudio/`, `public/arenas/`, `public/videos/`, `public/kaalyuga/arena/`): Generated via Google AI Studio / Imagen / Veo workflows. Permitted for commercial builds subject to Google AI / Gemini API Terms of Service compliance.
- **Soundtracks & SFX (`public/audio/repo/*`)**: Bespoke curated soundtrack & SFX assets bundled in the repository (`the_bleeding_crown.mp3`, `dundubhi_boss_theme.mp3`, `vrikodara_boss_theme.mp3`, `slash_fast.wav`, `war_drum.wav`, etc.). Verify track-by-track cue-sheet provenance for storefront release (`Steam` / `itch.io` / `Epic`).

## 6. Cleanliness & Runtime Hygiene Checklist
- Removed/isolated debug overlays behind explicit `?debug=1` query parameters (`DIVYA RADAR` minimap & `window.__kaliyugaPhaseQA`).
- Zero third-party copyrighted franchise assets (`Demon Slayer` anime/game branding strings in UI are cleanly decoupled; all in-game terminology uses original **Kaliyuga: The Bleeding Crown** / Indian mythological terms: *Parashu*, *Agneyastra*, *Vayavyastra*, *Vajrastra*, *Varuna*, *Kala-Bhairava*).
- Zero external unbundled CDN dependencies during gameplay loops (local `/kaalyuga/*` paths prioritized cleanly for core characters, animations, arenas, and VFX flipbooks).
