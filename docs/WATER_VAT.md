# Combined water effects — DEV-JS-24.77

User explicitly requested game integration after viewing the combined standalone rig. Local development only, 6 December 2026. Main-game source is `native/godot`; launch normally through `Launch Adventure Party.cmd`. The test rig remains available independently.

This integrates the exact original running-actor VAT splash from the rig (frames 9–31), refractive large droplets with edge highlights, whitish fine spray, and finite circular surface-normal waves. It does not substitute the five experimental v2 fluid bakes. One shared half-float position/normal pair uses 3.5 MiB; its original full-float source hashes and converted hashes are recorded in `native/godot/generated/water-vat/provenance.json`.

The existing posed-foot tracking supplies downward surface crossings for VAT/impact spray/waves and upward crossings for kicked spray. VAT stays anchored in world space and oriented with motion; the cached posed foot area determines scale. Existing wet/dry clipping, teleport rejection, sediment, corpse/body fall effects, shoreline foam, rain and contact masks remain. Kicked drops have a minimum upward component; all drops remain ballistic with the existing scaled gravity. Their low-resolution 3D ellipsoid meshes align with velocity. Particle size selects the blend from white spray to clear, edge-lit droplets.

Budgets: 48 pooled VAT instances, 24 surface wave pulses, and the existing 768 droplet cap. VAT rejects distances above 100 world units and orthographic sizes above 60. Completed pools stop processing. Variable fluid topology uses nearest-frame sampling rather than invalid vertex interpolation.

The game stream remains transparent. Refraction follows Godot's screen-space method and captures opaque background geometry, not other transparent droplets, splash sheets or the stream's transparent overlay. This can make it differ from the opaque comparison surface in the rig. A depth guard avoids pulling foreground geometry into background droplets; edge highlights and natural transparency retain readability. No extra scene-rendering viewport or fluid solver is introduced. Reference: https://docs.godotengine.org/en/4.6/tutorials/shaders/screen-reading_shaders.html

Circular wave direction/analytic normals follow the GPU Gems chapter 1 concept, extended with a finite packet and decay. The surface is not geometrically displaced and does not simulate wave reflection at banks. Reference: https://developer.nvidia.com/gpugems/gpugems/part-i-natural-effects/chapter-1-effective-water-simulation-physical-models

## Verification

`node scripts/run-godot.mjs script res://water_vat_test.gd` passed: dry rejection; entry VAT and withdrawal spray; teleport guard; 3D droplet geometry and explicit refraction enable; 40 animated actors; distance LOD; fixed pool capacities; expiry; idle processing shutdown; teardown. The fixture uses the real actor process, including action blending, and production asset resolution.

The shared-Orc, 40-actor battlefield presentation fixture produced 189 entries and 132 exits. On this RTX 3070 run, median frame interval was 28.091 ms and p95 was 42.617 ms. These are total presentation-frame measurements with diagnostic overhead, not isolated effect costs, 40 unique models, or AI/combat-throughput claims. Internal captures were inspected; final artistic acceptance remains with the user.

Existing `water_mask_test.gd` and `water_effects_test.gd` passed, including contact masks, independent corpse poses, movement, rain, limits, and teardown. Generated build metadata reports DEV-JS-24.77. Published release unchanged.

Original fluid sources and conversion recipe were copied to `Current Source Assets/water-splash-vat/game-combination-20261206` in the existing Proton archive. SHA-256 copies verified locally; cloud synchronization unverified. Simulation caches are not archived; the Blender source scripts and foot path reproduce them. Logs remain in the standalone lab work folder as `game-combined-test-2.log`, `game-combined-mask.log`, and `game-combined-regression.log`.


## DEV-JS-24.78: verify operation before appearance tuning

User reported intermittent splash/spray, no expanding rings, excessive white droplets and a legacy crescent. Inspection found that grounded/submerged contacts still went through the procedural crescent, whereas VAT/waves required a downward surface crossing. Wet ground contacts now use the new VAT/spray/waves path, deduplicated per foot over 220 ms against surface crossings. Recent IDs expire after two seconds. Procedural sheets remain only for body impacts, not feet.

A controlled current-game footstep contained 27 droplets below the old 12–18 mm authored-radius refraction transition: all used white spray. The game's smaller droplets now use a 7.5–10.5 mm transition. A seeded equivalent fixture produced 5 fine spray, 14 partially refracting, and 8 fully refracting droplets. Colors, opacity, emission, highlights and wave appearance were restored to DEV-JS-24.77 values following the user's request to diagnose operation first. The proposed visual tuning was not retained.

New `water_wave_render_test.gd` verifies uniform propagation and frozen-scene pixel differences using the actual game water shader. It restricts measurement to a central 440-pixel square, excluding animated shoreline foam. At ages 0.15/0.45/0.75 seconds the difference-weighted ring radii were 36.36/76.90/122.71 pixels: existing rings genuinely render and expand without appearance changes. This is a close-up functional check, not proof of readability at every combat zoom.

The 40-actor contact test passed with the grounded-step fallback, no foot crescents, duplicate rejection, both droplet shading classes and existing lifetime/teardown checks. Existing water-effects regression passed. The packaged stream-sediment runner was updated to test VAT instead of expecting the removed foot sheet. The normal desktop executable is rebuilt in Tools/GodotJS-development/dist; no .cmd launcher is required. Original fluid asset source/archive and published release remain unchanged.

Release verification: the actual AdventureParty.exe passed --stream-sediment-test with exit 0: body water, size scaling, foot crossing, movement splash, sediment, and clean worker shutdown. This runner now measures VAT/spray (not removed foot-sheet counts) and uses a fresh animated walker for the mud-disabled check. Log: water-release-verified.log in the lab folder.
