# Persistent mud deformation

Mud tracks persist for the encounter: no time fading and no oldest-tile eviction.
CLEAR MUD FOOTPRINTS explicitly removes history; encounter teardown releases it.
The toggle hides deformed patches and restores original terrain without clearing
stored impressions. Reenabling restores them.

Only disturbed 4-world-unit tiles allocate a 128-square RG8 impression texture
and a 129-square-vertex terrain patch. A 32-square R8 occupancy texture lets the
original ground yield to those patches; it holds no footprint detail. The patch
uses the ordinary ground shader/material, soil, lighting, water and snow behavior.
Vertices depress by up to .020 world units with a .006 raised rim contribution.
Normals follow the height gradient. This is actual rendered geometry displacement,
not a dark decal. Tactical movement/collision elevations are unchanged.

Cached animated foot bounds drive rounded stamps. Existing pixels combine by
maximum coverage, so new steps do not erase old tracks or accumulate bottomless
holes. Dirty tiles alone upload. Ground material controls synchronize at 4 Hz;
there are no fading scans. Tiles stay sparse within the existing 128-unit map,
but memory grows with disturbed area rather than evicting history.

Validation: --mud-footprints-test checks unchanged history after 20 simulated
minutes, high-resolution patch configuration, sparse/dry allocation, bank/bed
stamps, controls, unchanged uploads and actual animated feet. User visual QA
is still needed for the final depth and rim appearance.

Visibility fix: the GodotJS integration owns an overriding outdoor ground shader.
It now carries the same mud displacement, replacement mask and shading as native
source. The runtime test requires the actual loaded shader to expose mud_patch
and compares rendered footprint centers against an undisturbed patch, in addition
to data persistence checks. Framebuffer inspection confirmed bank/bed marks.
