# Outline cache and animated-shadow audit - 30 November 2026

Baseline: local R238C499. No runtime change from this audit. Reproduce with `scripts/profile-combat-outline-cache.cjs`; results in `outline-cache-audit-r499.json`.

Isolated headless Chrome, real production grass battlefield, 20 warmup frames, five scenarios of 30 measured frames each. Seven outline requests per frame. Scenarios are sequential, so CPU times are diagnostic observations, not a controlled optimization A/B or GPU execution timings. The lighting test changes outline tint, selection state and daylight opacity only; it does not assert every environmental lighting path was tested.

## Outline-cache result

- Stationary: 210 requests, 210 hits, zero silhouette builds.
- Outline lighting/color: 210 requests, 210 hits, zero builds.
- Small continuous camera pan: 210 requests, 210 hits, zero builds. Occlusion-mask work may still change; this measures unit silhouettes.
- One archer walking in place: 210 requests, 180 hits, 30 builds, all classified animated/uncacheable.
- Stopped again: 210 requests, 209 hits, one expected owner-change rebuild as the moving frame returns to the held presentation.

No unnecessary held-silhouette invalidation was found. Leave this cache unchanged. Animated silhouettes must continue reflecting their current poses.

## Shadow finding

Stationary frames reused the retained directional shadow mask: 30 mask hits, no caster mesh submissions, palette snapshots or uploads. A camera pan necessarily changed the screen-space mask: 29 rebuilds, 3,132 shadow mesh-part submissions, no palette uploads.

One walking archer caused 30 mask rebuilds and 3,240 shadow mesh-part submissions (108/frame), but only 30 palette snapshots and uploads (one/frame). Thus existing pose/palette reuse works; the broad invalidation is in the accumulated mask. `combat-projected-shadows.mjs` retains one mask keyed by every captured part/transform; changing one capture invalidates the group. The mesh-part counter is not a precise driver draw-call count.

Measured CPU shadow submission (`shadowDraw`) averaged 0.103 ms/frame stationary and 0.580 ms/frame with one walking archer. The encompassing `unitShadows` measurement was approximately 1.35 vs 2.09 ms; categories overlap and must not be summed. Neither difference is a demonstrated recoverable speedup.

## Recommended next controlled experiment

Cache the stationary directional-light caster mask separately and redraw moving casters against it. Combine coverage with the current maximum blending semantics, then perform the final shadow composite once; compositing two translucent shadow layers independently would darken overlaps incorrectly. Begin with the supported single-directional-light/no-local-fill path. Preserve the existing fallback for local lights, canvas casters, changed receiver/camera/light/materials, changing caster membership and environmental mask effects. Validate overlap, movement start/stop, disappearance/death, camera/zoom and lighting changes, then measure CPU/GPU cost and bounded extra target memory before adoption.

Syntax, runtime graph and whitespace checks passed. Production remains R238C499, graph `14a3a394ea7e63fe16fc`; no new FPS claim, push or deployment.
