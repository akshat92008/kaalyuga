# FZ Studios • Kaliyuga — The Last Bell
Technical playtest report • 25 December 2026

## Build and launch
Use LastBell.zip for the tested standalone project. Extract it, import LastBell/project.godot in Godot 4.8 stable, wait for import and press Command+B or F5. See bell/README.md for the full controls and test commands. The GitHub version lives in godot_kaliyuga on prototype/last-bell, branched from prototype/cinematic-sanctum. Main and the earlier implementations are preserved. The branch keeps the larger asset tree and bypasses campaign initialization for this scene. Only the standalone package went through a clean import and end-to-end test.

## Content and asset decisions
The original project combines campaign autoloads, gameplay scripts, rigs, material overrides and effects. The single-court build already had a manually advanced animation player, weapon socket sampling and a fixed combat loop. This slice expands that foundation with a separate scene director, four authored layouts, objective logic, timed bell deflections, dialogue, an adaptive score and a two-phase encounter. The four courts share stonework and load through brief darkened crossings. They are separate stage layouts.

Reused repository GLBs with their embedded paint, rigs and applicable animation clips — rudra_hero, npc_savitri, boss_vrikodara, enemy_ghoul, enemy_ironmaw_gladiator, enemy_bloodmaw_brute, parashu_weapon and mace_embermaw. Vrikodara doubles as the bronze guardians and scaled blood copies. Original ownership and commercial licensing of supplied models were not independently audited.

Replaced the campaign route and HUD for this build. Authored new sanctuary assembly, river, stone records, bronze ornament, effects, encounters and story. The perspective camera moves from a high oblique angle into portraits, shoulder shots, wide shots and low angles. The second capture pass added a far bank, brought Savitri into the furnace introduction and refined contrast. A final portrait test excluded the foreground axe where it covered Savitri.

Damage uses a swept horizontal blade test, single contact per target per strike and timed enemy reach and facing checks. Deflection lasts 167 ms. Ordinary wounds can form a new body after 1.85 seconds, with a 1.45-second creation cooldown and a shared cap of two pending or spawned copies. Fully charged blows, posture punishes, nearby deflection and Agni provide counterplay. At half health, faster attacks add staggered fissures and lateral eruptions.

Nine synthesized effects include the bell, room tone, guard and impacts. Five original PCM cues crossfade across exploration, combat, both boss phases and resolution. The separate generated orchestral track could not be transferred into the project. The shipped score uses the included synthesis source. Dialogue uses captions and optional OS speech. No recorded performances or lip animation. Narration quality and the final audio mix were not assessed by ear.

## Tests and timing
Godot 4.8 stable, Apple M3, Metal 4, Forward+, 1280 × 720. The exact chassis and memory were unverified. Timestamp samples measure engine frame callbacks at normal speed, not display presentation. Each revised window contains 519 intervals and omits screenshot writes.

| Encounter | Mean FPS | Median ms | p95 ms | p99 ms | Worst ms |
|---|---:|---:|---:|---:|---:|
| River Steps | 118.47 | 8.32 | 10.04 | 11.53 | 59.65 |
| The Watch | 59.90 | 16.66 | 19.51 | 31.35 | 38.53 |
| Blood Tide | 59.90 | 16.66 | 18.49 | 31.12 | 33.05 |

The first River sample with capture enabled averaged 57.83 FPS with a 293.91 ms worst interval. The tests had different capture loads and frame pacing. They cannot establish a sustained 60 FPS lock or a thermal result. Static geometry uses MultiMesh, debris is capped at 100 instances and one directional light casts shadows.

- The revised native run and clean ZIP headless replay reached the ending at 613.30 simulated seconds, with 310.52 seconds on the active clock, 134 strikes landed, 98 parries, 31 executions and 26 casts. The balance includes dialogue, transitions and hit pauses. Native QA accelerated sections outside the samples while preserving 60 simulation ticks per game second. The first accelerated run had coarser steps and took 722.10 simulated seconds. The bot knows attack timings. First-player duration and difficulty remain unmeasured.
- Independent headless starts from each remaining checkpoint reached the ending. Scripted input checks passed for pause, advancing lines, movement, dash, deflect, three lights and a charged release. Stress assertions passed for 16 attempted blood spawns, the two-copy limit, burning both, invulnerability, guard at 160 vs 180 ms and the half-health gate. No progression blocker observed on those paths.
- Headless macOS logged a system certificate lookup error. No network service is required to play. The native Metal log showed no script errors.
- Evidence.zip contains unedited frames, logs and microsecond arrays. Before.png is archival repository QA, not a fresh baseline. bench0, bench3 and bench4 correspond to the table. Vrikodara.mp4 is a silent 9.46-second phase-one capture reconstructed from 180 in-engine frames by file timestamp, verified by decoding 284 H.264 frames at 30 FPS.

## Remaining risks
The repeated pillar kit and geometric flames are most visible in close shots. The small clip library limits facial acting and sometimes leaves characters holding a combat pose during dialogue. The axe is hidden for selected inserts. Large enemies can obscure Rudra at close range. Cloth and hair follow the rigs. Mist uses transparent layers. Enemy contact is planar and time-based. Checkpoints are session-only. The run is dialogue-heavy, and skipping lines shortens it considerably. No human balance test, extended thermal test or full campaign regression was performed.
