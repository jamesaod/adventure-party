> Historical G023 browser-match implementation. Superseded by G053 SpeedTree material correction; see TREE_SPEEDTREE_MATCH.md.

# G023 tree material pass

Implemented source 16-band radial canopy exposure in the outdoor asset exporter. Exposure is baked into COLOR_0 on generated alpha-masked primitives; source tree assets, positions, normals, UVs, triangle indices, scale and placements are unchanged. Godot loads one prepared imported mesh rather than generating duplicate meshes during encounter preparation.

Native foliage uses source exposure-dependent ambient attenuation (.16..55) and fill (.025..08), matte specular response, original diffuse/normal textures, and .10 alpha cutoff with MSAA coverage. Bark uses source .45 darkening, or .30 for textured beech, with color-space conversion. Materials are shared within the encounter by original material and specimen; no imported source resource is mutated.

Verified: 40 trees, 58 foliage surface instances, 14 shared surface/material variants; exposure values in [0,1]; identical mesh surfaces reuse identical material resources. GPU outdoor test passed source depth, placement, tree scale, blockers, rendering and teardown checks. Fixed-camera final setup: 2,601 ms; all-layer median 7.623 ms / p95 8.161 ms; renderer video allocation 434,529,824 bytes. Whole-frame intervals are not isolated GPU measurements or browser A/B results. Initial discarded runtime mesh baking allocated about 68 MB more; it is not the shipped path.

Still different: browser filled-card green canopy shadow coverage vs native alpha-card shadows; solar/hemisphere scene illumination vs fixed native lighting. Wind, seasons, snow and environmental tree interactions are separate migrations. This pass is ready for visual comparison, not a claim of complete tree parity.

Godot shader reference used for ambient-only AO and alpha coverage: https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html
