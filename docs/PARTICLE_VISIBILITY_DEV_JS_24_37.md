# DEV-JS-24.37: restore visible combat effects

James reported no snow spray and missing blood in 24.36. Its isolated enlarged-particle tests were insufficient for gameplay visibility; do not treat that build as visual acceptance.

## Corrections

- Minimum projected billboard diameters (5 pixels snow, 6 blood) retain readable area under tactical zoom and temporal antialiasing. Lighting and depth testing remain enabled, with no emission.
- Snow fragments are larger, live longer and move farther forward/sideways so they clear the actor's legs. Snow pigment is slightly cooler/darker so moving fragments read against white terrain.
- Blood diffuse color and core coverage are strengthened. Original trajectories, arrow cone and corpse attachment remain unchanged.
- Animated foot-plant events remain primary. Actual travel can also emit from the lowest current foot brush when authored gaits do not produce reliable threshold crossings; rate and travel gates bound this fallback. It does not alter footsteps, movement, track brushes or accumulation. Hidden actors do not emit from the fallback.
- Direction follows the actor's +Z forward axis. GPU local snow masking remains authoritative for particle eligibility.

## Checks

- Production-scale gameplay fixture with actual baseline accumulation and animated walking: peak changed from zero in the reproduced gait to 12–13 particles. Screenshots at camera sizes 6 and 18 inspected for snow spray beyond feet and visible red droplets. Whole-frame difference counts include environmental variation and are not used as a visibility assertion.
- Rendered lighting fixture: blood noon/night 1858.33 / 123.85; snow 48420.22 / 7226.39. Bare-ground/exclusion masks and bounded pool expiry pass.
- Frame samples: 17.28 ms off / 18.83 ms repeated bursts on, local RTX 3070. This is a local diagnostic, not a hardware-independent performance guarantee.
- Original blood attachment, cone, visibility and expiry regression passes.
- Export completes without errors. A supported --combat-particles-smoke entry runs the gameplay fixture inside the shipped executable.

Package: C:/Users/james/Tools/GodotJS-development/dist-24.37/AdventureParty.exe. Earlier candidates preserved; no remote push.

Packaged gameplay smoke completed with no stderr errors: REAL_WALK_PARTICLES=12, both zoom captures produced, shutdown started=1/stopped=1/active=0. Inspected packaged snow and blood captures at normal production particle sizes.
