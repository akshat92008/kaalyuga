# Kaliyuga • Sun Court

One self-contained 3D encounter. The five GLBs in assets/models supply the meshes, textures, skeletons and clips. No campaign saves, score, progression or soundtrack are required.

## Play

Import godot_kaliyuga/project.godot into Godot 4.8, let it import the GLBs, then run the project. In the editor the stage is assembled at runtime. An empty viewport before Play is expected.

Use WASD to move. Stop moving to face the nearest opponent automatically. Tap J or left-click for a three-strike chain. Hold K or right-click for up to 0.87 s for maximum charge, then release. Space dodges with 0.20 s of invulnerability. F parries for the first 0.167 s. Watch the enemy's aim line turn gold. The thin gold meter below an enemy's health is posture. When full, approach and press E for an execution. R restarts and Escape pauses.

## Models

Rudra (rudra_hero), Parashu (parashu_weapon), Ghoul (enemy_ghoul), Ironmaw (enemy_ironmaw_gladiator) and Bloodmaw (enemy_bloodmaw_brute). The chamber, controller, strike checks, effects, sound synthesis, camera and overlay are separate from Act I.

## Smaller Mac download

Save Play-Mac.command to Downloads. Review it, then run `bash ~/Downloads/Play-Mac.command` in Terminal. This copies the five models and prototype files at revision 1056b45445 into a new SunCourt directory in Downloads, omits campaign autoloads, imports the project and starts Godot. It requires internet access and Godot 4.8 in Downloads or Applications. To replay, import the new project.godot in Godot Project Manager.

## Verification

Run `godot --headless --fixed-fps 60 -- --spar` inside the imported project for the automated encounter. For a rendered run, omit --headless and --fixed-fps 60. The rendered sparring mode saves PNGs in Godot's user data directory. Manual input is the default.

During development the first rendered build averaged 59.6 FPS on an Apple M3 at 1280 × 720, with a 95th percentile frame time of 18.02 ms over 15 seconds. This excludes the initial capture window. The later lighting, camera and tuning changes have not been benchmarked. The GitHub copy was reconstructed from the development session after losing the Mac connection. It needs another end-to-end test.

The repeated melee patterns, visibility near pillars, cloth motion, repeated use of the heavy clip for executions and synthetic impact audio need human playtesting. The 3–5 minute duration is a target.
