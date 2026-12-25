# The Last Bell • Visual revision

Import godot_kaliyuga/project.godot with Godot 4.8 and run the project. See bell/README.md for controls. Use 1280 × 720 for the reference framing.

## Scope

The original Rudra, Savitri, Vrikodara, ghoul, gladiator, brute, axe and mace GLBs remain intact. The Blender source check used a temporary weld at 0.000001 units. For the eight meshes it found no non-manifold edges after that weld, inconsistent adjacent winding, zero-area UV triangles or short normals. The six rigged meshes passed the weight sum check. This does not certify facial quality, deformation or anatomy.

finish.gd rebuilds shading normals on a cached runtime copy with an angle cutoff. It preserves original positions, textures, UV cuts and skin weights. ink.gdshader uses the albedo, a softened light ramp, masked gold highlights and a rim. The red grade fades out for playable combat. The hero and enemy rigs use short transition blends and toe-height correction for running. The parashu and gada drive their own socket trails. Impacts add short, depth-tested curved strokes, warm for attacks and cold for deflections. Vrikodara has separate wrath and blood-copy treatments. The existing audio cues and level structure remain.

## Evidence and limitations

The local development build ran in Godot 4.8 Metal Forward+ on Apple M3 at 1280 × 720. A 419-interval normal-speed River Steps sample averaged 59.77 FPS, with a 16.65 ms median, 19.06 ms p95 and 69.28 ms maximum. Earlier iterations had first-use stalls up to 513 ms. The measurements include different cache states. Captures confirmed the restored original models in dialogue, a blue deflection and a gold execution. The connection dropped after the Court of Ash checkpoint. The GitHub version ports the character, grade and combat changes onto the prior level. Additional local environment art, warmup, profiling and capture changes are excluded. No performance or full playthrough result has been verified for this exact port.

No new face rigs, manual retopology, cloth simulation or texture repaints. Some close-range weapon overlap and coarse face detail remain possible. Automated timing does not establish human balance. Run the checks in README.md and play both boss phases before treating this as release-ready.
