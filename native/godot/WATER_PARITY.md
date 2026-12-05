# G021 correction: production sampling, mask and blending

The earlier G020 implementation was not a faithful contact-fringe port. It used native ribbons, the helper's 512-wide whole-map stream defaults, and excessive surface opacity. Those have been corrected:

- Export now uses the actual browser production constructor: size 1024, fit true, and the original ground-wear elevation callback for connected depressions. All native stream samplers use exported bounds and dimensions. Source terrain fields, vegetation placement and field probes regenerate together. Hex coordinates and movement rules are unchanged; their sampled water depths now use the corrected production field.
- Water vertices follow the source downstream level (settings.level minus along-distance times .0015), rather than the dry-bank bed heights. Terrain subdivisions are doubled on each axis to reduce shore triangulation artifacts. This increases ground triangle count and is included in the GPU test.
- Corpse contour ribbons are replaced by a shared 1024x1024 distance mask covering 128 render-coordinate units. It uses the original 12 round strokes (radius i*.015, rounded byte grayscale radius/.25), with 4x4 CPU coverage sampling. The browser uses Canvas2D antialiasing, so edge pixels are not claimed byte-identical. Exact settled mesh intersections feed the mask; records update only on insertion/removal, not camera rotation.
- The water shader now samples that mask and applies the original contact distance scaling, shore/contact minimum, two-band animation and contact-specific .30/.48 fringe strength. Foam opacity is composed separately so transparent water does not suppress the fringe.
- Surface opacity now follows the browser reflection-strength range (.10 to .28), rather than adding a .40-to-.85 veil on top of unit shading. Native unit tint and material lighting remain renderer-specific; no claim of exact browser compositing parity.
- Focused tests cover mask encoding, segment symmetry, retained revisions, removal and a deliberately partially submerged production corpse. The visual fixture raises that corpse by .35 solely to force a water intersection; live gameplay corpse placement is not shifted by that test.

## Historical G020 implementation (superseded where noted above)

# G020: native stream presentation

Reference: js/combat-webgl.mjs, combat-unit-snow-occlusion.mjs, combat-corpse-waterline.mjs, combat-puddle-effects.mjs, combat-puddle-preparation.mjs and stream-shore-distance.mjs. The accepted browser has WATER_WAVES_ENABLED=false. Native surface waves remain disabled.

## Implemented

- Source cached shoreline-distance field, two broken animated fringe bands, derivative antialiasing, depth tint, and view-angle sky tint/reflection.
- Submerged stream-bed shading: bright dry soil no longer leaks through the transparent surface.
- Depth-dependent submerged-unit darkening and a derivative-filtered, approximately one-pixel 50% dark contact line following actual rendered unit geometry. Original body/equipment materials remain intact; the additional material pass is enabled only near water.
- Actual settled-body/stream intersections produce retained narrow foam ribbons. They are prepared once after the death clip finishes, not recomputed when the camera changes. This native geometry/shader treatment is not a byte-for-byte copy of the browser distance-mask rasterization.
- Moving-foot and stationary-stance ripples, death/impact bursts, droplets and mist. Source effect lifetimes, reach and budgets guide the native effect pools. Contacts use the shared unit presentation path, not unit-name special cases.
- A bounded rain-impact input is implemented and tested. This does not enable the still-unmigrated rain/snow/weather simulation or its disabled UI controls; weather accumulation is a separate system.
- Production death poses now prepare reusable support points so bodies rest on the terrain/stream bed rather than intersect it. Independent skeletons, animations, clocks and equipment sockets are retained.

## Ownership and cost

Two MultiMesh pools own up to 96 rings and 384 particles. Idle empty pools do not upload transforms. Only moving or action-changing actors refresh proximity eligibility. Dry actors retain their original material and skip the contact pass. Settled contact ribbons belong to the encounter and are removed with their actor/encounter.

Resting-pose data is shared per source scene/height/bind-bounds/death assignment. Cache retention is capped at 64 records and a 16 MiB target; currently live actors may retain their referenced data. No GPU geometry readback or per-frame posed vertex scan is used. Terrain depth, movement cost and target selection authority are unchanged.

## Verification

- GPU water integration: moving/idle contacts, dry rejection, production corpse pose, resting support above terrain, camera-invariant settled state, bounded repeated impacts, expiry, rain input, complete teardown.
- Full GPU combat flow: 291 movement cases, deployment rosters, 2,500 physical hit cases, 384 ranged cases, 12 seeded AI battles, live melee/ranged UI and teardown.
- Production map checks: 62,001 sight/projectile pairs and 27,401 movement costs.
- Independent production-unit import checks: shared immutable mesh/clip resources with separate skeletons and death animation; 60 pose landmarks and equipment socket checks.
- Outdoor source field: 81 depth/elevation probes. Final recorded setup 1,594 ms. Fixed-camera uncapped median ground-only 0.615 ms, ground+water 0.673 ms, all layers 7.542 ms. These are whole-frame intervals on this machine, not isolated GPU timings or a same-content browser benchmark.
- Close-up GPU images inspected with moving, settled, and water-hidden views. Water-hidden inspection exposed and verified the resting-height fix.

The browser and native renderer have different lighting, transparency and tone response. This is functional restoration of stream effects, not a claim of pixel-identical output. Environmental snow, wet-basin accumulation and the broader weather migration remain outside this stream presentation pass.

Godot references consulted: https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html and https://docs.godotengine.org/en/stable/classes/class_material.html .
