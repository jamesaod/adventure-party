# Gentle stream-bank terrain trial

Launch **Launch Gentle Terrain Trial.cmd** to opt in. Close it and use **Launch Adventure Party.cmd** to return to the established flat-land baseline. The trial environment variable is scoped to its launcher; it does not save a preference, rewrite assets, change game defaults or modify map/gameplay data. Existing packaged executables remain unchanged.

Implementation: `terrain_contours.gd` builds a 256-square distance field from the existing stream once when the map loads. A broad smooth rise reaches 0.28 world units (about 57 cm authored) over roughly 12 world units, with at most 0.05 world units of long-wavelength variation. The near-bank margin stays level; both banks use the same distance rule. No camera-dependent noise or per-frame mesh reconstruction.

Terrain chunk meshes are copied and deformed at preparation time, with corrected normals. Original mesh resources remain untouched. Grass root transforms, tree positions, actor/corpse grounding and particle placement share the same visual offset. Pointer rays refine against the presentation surface while selection/navigation remain hex-based. Rain basin depth calculations subtract the visual lift so authored puddle rules remain unchanged; rendered rings follow the lift. Stream water elevation/depth and fringe are unchanged.

This is a presentation experiment, not tactical elevation: no uphill movement penalty, high-ground combat modifier, or new drainage simulation. Existing optional cover trials are not the visual acceptance target; original grass remains the default.

Validation: terrain unit regression checks both banks, unchanged stream, mesh-copy safety, exact disabled fallback and unchanged map data. Native scene test checks grounded units/trees and screen-to-ground picking, and captures the actual combat view. Final visual acceptance belongs to user QA.

Verified: TERRAIN_CONTOURS_PASS and TERRAIN_CONTOURS_VISUAL_PASS. With the trial enabled, native baseline snow/movement regression retained 2,854 track texels, completed accumulation and depth controls, and shut its worker down cleanly. Targeted diff whitespace check passed. No performance comparison against flat terrain was made. No publish or packaged-executable replacement.

Executable delivery: C:/Users/james/Tools/GodotJS-development/dist-gentle-terrain-01/AdventureParty.exe. Its exported project embeds terrain_trial/gentle_contours=true, so double-click enables the experiment without environment variables. Keep its PCK and sibling folders together. The packager restores the normal generated project configuration in a finally block; older builds are preserved. Reproduce with node scripts/godotjs-battlefield/package.mjs --development --gentle-terrain --output-dir C:/Users/james/Tools/GodotJS-development/dist-gentle-terrain-01 (close this package first).

Packaged release test passed: TERRAIN_PACKAGE_PASS enabled=true max_lift=0.32184206023412; worker shutdown reported active=0, stderr empty. Export completed without errors. Use -- --terrain-contours-test for the release smoke test, not the editor-only --script route.
