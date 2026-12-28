# Ivory tunic motion study

This opt-in Character Creator test fits Austrian and Honey in long and rolled sleeves. It leaves the equipped game wardrobe unchanged. The upper pieces are articulated. A Godot shader rounds the intersection of chest and sleeve in both local spaces, using the actual fitted surfaces at 5 mm resolution. The blend writes its own depth and normals only in the orthographic review view. It has no collision surface or shadow caster of its own. A warm fill on folded linen keeps the reverse of the cuffs visible. The forearm can still show an elbow overlap.

The lower panels use the GodotJS cloth solver with a fixed waist and reversible skin masks. Preserve the source body and its visible openings. The run still shows local compression and this solver is too costly for crowds. These are two measured fits only. No production approval is implied.

## Reproduce

1. With Adventure Party closed, prepare the normal runner from the repository root with `node scripts/run-godot.mjs prepare`. Use the pinned development engine.
2. Run Blender 5.1 in background with `--factory-startup -b --python-exit-code 1 -P shoulder_maps.py` from this directory. This reads the four fitted Runtime binaries and creates Finish distance fields. It does no simulation.
3. Stage the supplied ivory_cloth.js in the prepared project root, keeping unrelated modules intact. Set ADVENTURE_SNOW_NODE from the local Godot configuration. Run the prepared executable with `--path <prepared-project> --rendering-method forward_plus --windowed --resolution 1280x800 --script <absolute-path-to-take.gd> -- <absolute-study-directory> record`. A fresh take replaces test captures in this study. Check for LIVE_DONE 1024, four removals and no script or shader errors. Use finish.gd with the same arguments to redraw saved takes after visual-only changes.
4. With FFmpeg installed at the path in the scripts, run Combat.ps1, Overview.ps1 and Video.ps1. Review the full 45° orbit, waist and side vents, the shoulder slope from all sides, cuffs and elbow in motion. Check material lengths separately from mask visibility.

Git holds the reproducible test. Authoring projects, original references, recorded buffers, measurements and review media are under Current Source Assets/character-authoring/Rowan/EverydayLinen/Tunics/Live in the registered project archive.
