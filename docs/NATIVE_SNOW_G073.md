# G073 — immediate manual snow depth

The +/-3-inch controls now change a shader-global depth offset immediately. They do not enqueue full-field adjustment work, rewrite persistent grains, or rebuild missing-cell lists. Offset is expressed in existing six-inch layers, clamped to +/-3 layers; final local depth is clamped nonnegative and to shoreline limits. Clear resets the offset and persistent field. Natural snowfall remains the original three-stage persistent deposition system at 4096 squared.

A cached RGBA8 constraint texture stores shore cap, canopy exposure and eligible ground. Shader and worker effective-depth formulas combine the persistent coat depth with the same offset and masks. Rendering, cover tint, grass pressure and foot/body cuts therefore use the adjusted depth. The offset is a nondestructive test adjustment, not a baked replacement of natural accumulation history. Constraint textures rebuild for water/shelter changes, not button clicks. Shader cap quantization is at most half of 0.4572/255 in authored depth.

Worker results cannot overwrite newer UI offset values. Current offset travels with subsequent jobs. Unchanged results omit the 64 MiB coat upload. Recount uses typed loops and preallocated arrays; the obsolete full-field manual-height array is removed. There is no camera-following snow patch and no resolution reduction.

Original browser audit: combat-snow.mjs adjustDepth calls coats.adjustDepth and uploads the field; combat-snow-coats.mjs modifies texels. Thus the new uniform path is an intentional native improvement, not a claim of an exact browser implementation.

Validation:
- snow_latency_test: old 512 squared adjustment 236.226 ms; scalar path 0.004 ms.
- snow_kernel_test: natural layer gates, uniform offsets, water exclusion, shoreline cap, shelter core, airborne/planted feet, corpse triangle cuts, immutable grain channels, no unchanged-field uploads.
- snow_fall_test: water flakes, surface height, no water deposits.
- snow_depth_control_test: real 4096 squared GPU scene, control while busy, natural grain texture unchanged by manual edit, worker receives latest offset, ten edits during active snowfall. Control 0.015 ms; two-second active frame sample median 23.233 ms, p95 28.364 ms, max 30.764 ms. Sample worker 253.595 ms; apply 6.536 ms.
- Focused diff whitespace check passed.

Limits: active snowfall still has substantial worker/upload cost. Startup and environmental mask rebuilds still scan the grid. This pass does not claim to fix the separate corpse-settling integration timeout recorded in G071, nor establish visual snow parity.
