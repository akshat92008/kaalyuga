# Kaliyuga • The Last Bell
FZ Studios • A four-chamber playable story

## Start
Unzip the whole folder. In Godot 4.8 stable, import project.godot, allow the models to import and select Run Project (⌘B on Mac or F5). Use the standalone LastBell folder or godot_kaliyuga on prototype/last-bell. The standalone package has no external dependencies. Leave the window at 1280 × 720 for the tested framing. No Python is required to play.

## Controls

| Action | Key |
|---|---|
| Move relative to the screen | WASD or arrow keys |
| Light combo | Tap J or left mouse three times. A press buffers for 200 ms |
| Heavy | Hold K or right mouse. Release with the bar at least four-fifths full for a clean strike |
| Evade | Space with direction, or backstep when stationary. First 200 ms invulnerable |
| Deflect | Tap F or Shift just before contact. The bright diamond marks the timing |
| Execute | E near a broken opponent. This restores some health |
| Interact | E at a gold marker |
| Agni | Q with a full gold bar after Savitri's gift |
| Dialogue | Enter advances a line. V toggles optional system narration where English voices are installed |
| Pause or resume | Escape |
| Retry | R restores the current chamber or second boss phase. Shift+R starts over. Checkpoints last for the current session |

## Getting through the watch
Stop moving briefly to aim at the nearest enemy. A late light attack or a charge can be cancelled into a dodge or deflect. In the Court of Ash, press F just as each spark reaches Rudra. There is a longer pause before the last knock. Missed sequences repeat with more generous timing.

Read the three stones, then cross the northern threshold. Against Vrikodara, ordinary cuts feed blood pools. Stay near a wound and deflect a physical strike, burn it with Q, or land a charged heavy blow before it awakens. Posture breaks open a safer attack window. In Blood Tide, dodge across the line of eruptions.

## Verification
From the imported project directory with Godot on PATH, run these commands separately.

```sh
godot --headless --import
godot --headless --script bell/controls_test.gd
godot --headless --script bell/stress.gd
godot --headless --fixed-fps 60 --quit-after 69000 -- --spar
```

Add --stage=1 through --stage=4 after --spar to start from a checkpoint. The sparring driver reads enemy timing directly. Its completion time is a pacing reference only. The game normally starts with player control after the opening. Source for the five music cues is in compose.py. Rebuilding the audio requires NumPy.
