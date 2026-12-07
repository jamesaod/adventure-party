# Procedural meadow rules — standalone study

This codifies the approved reference analysis. All changes belong to this standalone lab; no combat terrain, materials, assets or launch defaults are changed.

## Implemented rules
- Broad smooth hills; no high-frequency terrain noise.
- Three meadow hues with broad patches and cooler shaded slopes.
- No continuous elevation contours. Broken bands bias grass placement using elevation and a warped phase.
- Seeded groups of 2–5 strokes, with local length and lean variation. World-space shader marks never re-seed on camera movement.
- Meadow interiors remain mostly unmarked. The 75–85% quiet-area target is an artistic assessment, not a measured coverage guarantee.
- A bare-earth path has soft irregular edges; grass excludes the center and is favored around its margins.
- A small baked mesh adds upright silhouette tufts. Both ground marks and upright tufts fade smoothly as orthographic view size increases.
- Related rock/shrub clusters are partially buried, with selective edge strokes and blue-green contact patches conforming to the ground.
- Shoreline ink and still turquoise water remain. Water highlights are sparse.

`meadow_rules.gd` owns the seed, base mark density and scenery budgets; `land.gdshader` implements ground marks and palette. `main.gd` generates the static geometry once.

## Controls and validation
Right-drag orbit, wheel zoom, WASD pan, R reset. Sliders adjust ink and ground-mark density; they do not regenerate the landscape. Upright tufts and prop edges currently keep their own fixed ink strength.

Run the repository's `Launch Moebius Terrain Lab.cmd`. Run `node scripts/run-moebius-lab.mjs --test` for native rendering, geometry/river/camera checks and `preview.png`. Preview was inspected. No performance equivalence to combat is claimed.

## Still approximate
Bushes are clustered low-poly masses with sparse strokes, not the reference's individually drawn leaves. Rocks use a small subset of mesh edges, not a view-dependent silhouette extractor. Distance simplification currently follows orthographic zoom, not full perspective distance. These are first-pass art-study choices for review.
