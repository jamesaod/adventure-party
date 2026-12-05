# Snow fidelity corrections G069 — 2026-12-02

This supersedes the G068 ground-snow implementation notes where they conflict.

Confirmed first-pass defects: world texels were .125 units across, grass pressure included the footprint alpha, only B displaced terrain, contacts reused broad grass disks, and tree shelter was absent. G069 uses a 2048-square field fitted to the 72-by-72 battlefield: .03515625 units per texel (3.56 times finer linear sampling). The browser formula can reach 4096; this remains a deliberate native memory cap, not claimed pixel parity. Four-channel upload is now 16 MiB versus 4 MiB. Worker packed fields/indexes also grow; no full-map mesh density increase.

Source algorithms inspected: combat-snow-depth (all three coat contributions, five-tap physical-height bevel, cut and rim); combat-snow-shelter (irregular lobes/core and probabilistic interception); combat-foot-shape (>=50% skin ownership and cached bone-local bounds); combat-snow-footprints (oriented capsule, clearance, swept contacts, MAX union); combat-ground-cover (root pressure independent of footprints, shear and compression). Tree crowns are measured from the current imported models. Broadleaf winter disables incoming shelter without erasing accumulated history. Tree falling/burning invalidation and fir-specific crown rules remain for their migrations.

Grass now samples load at the clump root and stays compressed under tracks. Snow height includes thin coat and powder; footprints subtract physical depth rather than multiply opacity/grass load. Foot geometry is cached once per appearance (bounded 64 entries), transformed with each unit's independent current pose. Lifted contacts do not carve. Short sweeps join only contacting feet. No corpse circles masquerade as footprints.

A 4-by-4 close-camera patch (192 segments each axis) resolves physical depressions without globally increasing terrain polygons. Outside it, existing terrain displacement and fine normal shading remain. Patch material follows rain/profile changes; geometry is static, movement changes a uniform. This is a native rendering adaptation. It is not full-map fine displacement parity; patch transitions and very close track shape still merit user comparison. The alpha channel retains cuts rather than the original separate cut/rim target; rims are derived in the shader.

Validation: snow_test.gd checks coat gates, +/-depth, airborne/planted contacts, boot width, unchanged RGB under tracks, shelter removal/history, water exclusion, clear ordering, production mesh-derived contacts, and teardown. GPU full-map and close-view internal captures reviewed. grass_contact_test passed. Latest sampled heavy-snow update: 38.153 ms worker, 1.809 ms main-thread application, 8288 active flakes; this is a single job sample at roughly 10 Hz, not a benchmark average or guaranteed frame rate. Deposit budget raised to 32768 so finer sampling does not silently throttle the normal accumulation rate. Worker backlog remains bounded.

Still separate migration work: canopy surface snow, corpse surface accumulation/depression silhouettes, heat/runoff, and detailed kickup/audio integration. No claim of complete snow parity.

## G070 correction — 2026-12-02
At the user’s explicit request, removed the camera-following detail mesh, its global bounds, and the base-terrain rectangular fragment cutout. Snow now uses the same terrain mesh throughout the view. This removes the moving square; it does not claim to finish the separate snow/track fidelity and smooth-movement work.
