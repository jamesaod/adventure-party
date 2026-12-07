# Grass contact coverage

Feet use cached skin-owned foot bounds transformed by the current skeleton.
Fallen/prone actors use the existing articulated body bounds, including torso,
head and limbs. Projected oriented bounds produce overlapping compact contact
brushes; dimensions follow model scale rather than fixed human-sized radii.
Ground clearance uses the bottom of each bound instead of the bone pivot.
Raised feet release the grass mask; unchanged records skip texture uploads.
No additional mesh scans or animation evaluations occur in the contact loop.
The mask retains its existing resolution and update cadence. Full contact has
an 80% solid core with a soft perimeter. This is bounds-based coverage rather
than exact skinned-triangle collision; visual QA is still required.

Validation: --grass-shapes-test covers production native feet/corpses, synthetic
4x giant-sized bounds, lifted feet, corpse center/length coverage, stable mask
revision and removal. The original grass_contact_test covers legacy fallback.

Weapons and shields now contribute cached, segmented mesh-local bounds, transformed
by current equipment nodes. Hidden/inactive equipment and raised sections do not
flatten grass. Long items use eight sections so a touching tip does not flatten
the whole projected weapon. Bounds are gathered once during equipment creation.

## Persistent directional trails (2026-12-06)
The contact texture is now RGBA8: R retains live clearance, G stores permanent compression, BA encodes travel direction. Grounded feet, bodies and equipment use the existing scale-aware articulated bounds. Live contact clears on removal, but history never fades or evicts during an encounter. Repeated visits increase compression, capped at .92. Overlapping contact brushes are unioned per update to avoid repeated strengthening inside a single footprint. Small footprints receive half-texel raster coverage to avoid vanishing between texels.

Persistent CPU history uses lazy 32x32 RGB tiles (4 world units each). A fixed 1024-square RGBA staging/GPU texture costs 4 MiB. Only old/new contact rectangles and changed history pixels are rasterized, but Godot ImageTexture.update uploads the full packed texture on changed updates; this is not a partial GPU upload implementation. Unchanged contact sets skip uploads; there is no time-based history update or per-blade CPU work. Encounter teardown owns disposal.

Grass shaders bend anchored blades along stored direction and reduce their height, retaining flattened blades after feet leave. Immediate contact still suppresses grass underneath bodies/equipment. Original, card, blade, shell, restored-cover and fresh-grass shader paths consume the packed mask. Trails remain available when switching grass modes within the encounter.

Validation: native and packaged --grass-shapes-test checks existing units, 4x scaled contacts, persistent giant coverage, repeated traffic, directional changes, sparse allocation and 1200 unchanged updates without history loss/uploads. --grass-trails-test renders a real-actor trail and compiles modified shader variants. Visual QA remains appropriate for appearance and crowded-scene performance.

## Trail visual correction
Reduced first-pass foot compression from .48 to .28 and repeat accumulation from .12 to .045 (cap .75). Corpse history floor .65; live clearance remains unchanged. Fixed a local/world scale mismatch in bend displacement: lean now uses transformed blade height, at .08 of height times compression instead of .9 of unscaled local height. A length cap prevents the deformation from extending the original root-to-vertex distance. Shell grass uses similarly reduced lateral lean. Persistence remains unchanged.

## Visibility retune
User found corrected trails too subtle. Foot history floor is now .55 and downward compression multiplier .85, leaving roughly 53% blade height after one strong contact. Repeat accumulation .075, cap .88; corpse history floor .72. The corrected scale-aware .08 lateral lean and length cap remain unchanged. No fading introduced.

Small follow-up tuning: first-pass foot compression .55 → .60; downward multiplier, color contrast and lateral lean unchanged.
