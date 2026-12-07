# Standalone Moebius-inspired terrain study

Run `Launch Moebius Terrain Lab.cmd` at the repository root. This opens an independent Godot project; it does not prepare, modify or launch the game project.

Pale sage/ochre terrain, turquoise stream, fine elevation contours, slope hatching, shoreline ink and small water highlights. This first art study uses a generated river landscape, not the combat map or its water simulation. No assets are imported or overwritten.

Right-drag to orbit, wheel to zoom, WASD to pan, R to reset. The ink slider compares flat colors with illustrated contours. The water is intentionally still.

Uses the existing hash-verified native toolchain. Compatibility rendering and 2x MSAA are local to this lab. Run `node scripts/run-moebius-lab.mjs --test` to render a preview and check geometry/river elevation. Native run passed without shader errors and preview was inspected. Final artistic acceptance is user QA.
