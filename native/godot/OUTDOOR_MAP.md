# G011 outdoor map: first native visual/performance pass

Choose **Outdoor stream — terrain, water, grass and trees** in encounter setup. Water, Grass and Trees switches in the combat sidebar toggle rendering while retaining resident resources, suitable for same-scene draw comparisons. These switches do not measure memory released by unloading a layer.

## Reused production content

- `createCombatTestMap('grass').streamSettings`, `COMBAT_STREAM_PATH`, and `createStreamField` generate the original 512x512 four-channel depth field. The native sampler matches 81 browser depth/elevation probes. Bank depression and wading share the same samples; animated movement grounds the unit at each interpolated position.
- Original short-grass and dirt-path textures, repeating every three native metres. Native texture import explicitly generates mipmaps, including tree textures. The first import without mipmaps produced severe grain and was corrected.
- Original canopy grass `templates(3, false, CANOPY_GRASS_DEFAULTS)` geometry, exported from the production function, rendered in 36 spatial MultiMesh chunks. Static seeded scatter excludes the stream. This is not yet the complete browser grass placement/pressure system.
- Current oak-raised-green, maple-green-balanced and fir-01 runtime models and their original texture dependencies. Native tree scale follows the documented .18 * 240/210 / (64/3.048) conversion. Six static sample sites exercise these three models; exact browser specimen distribution and other tree species remain to migrate.

## Native rendering and scope

Terrain is a 54x48m mesh with approximately 25cm spacing, including the actual streambed depression. Native transparent water follows the source water elevation and has an initial animated normal/color treatment. This first pass has no production foam, shoreline/contact ripples, depth-based unit tint, corpse waterlines, reflections, inlet ground-wear connectivity, or weather accumulation. It is not a finished visual match.

Tree materials have mipmapped anisotropic filtering, alpha-to-coverage for leaf cards, and native shadows. Grass shading is a simple native material and grass shadows are disabled. Wind and all other environmental effects are intentionally deferred until the outdoor appearance and baseline are checked. No original assets are edited.

The validation encounter's tactical disk and deployment remain in use. Vegetation is presentation-only in this pass: trunk collision, tree interaction/cutting, foliage occlusion outlines, litter and canopy grass pressure are not ported. The source outdoor map's complete boundaries, procedural ground wear and tree placement policy remain outstanding. Existing movement occupancy and water-depth costs are preserved for the two current single-hex units; this is not campaign/exploration parity.

## Verification and measurement

`outdoor_test.gd` checks 81 browser depth/elevation probes, six tree instances, 36 grass chunks, rendered layer combinations and teardown. It writes `g011-outdoor-performance.json` under the Godot user-data directory. It is now included in native test modes alongside existing combat/map tests.

Measurements are uncapped fixed-camera frame intervals synchronized with frame-post-draw, not isolated GPU timings, not an equal-content WebGL comparison and not a commercial performance guarantee. The first corrected local run was roughly 61 draw calls for terrain/UI/units, 62 with water, 99 with grass and 105 with trees; counts depend on camera and UI. All layers stay loaded, so reported resident video memory stays approximately 187MiB across stages. The JSON retains timings and setup duration for comparison; warm-cache startup differs from first import.

Next: match the old ground/vegetation distribution and water appearance, add tree movement obstacles from the same placement authority, then restore wind/rain/snow individually with measured costs. Do not treat the initial simple water shader as the completed browser water port.
