# Standalone cloud-shadow lab

Separate from Adventure Party; no game lighting or map changes. Inspired by the published Perlin-Worley approach in Guerrilla's 2015 cloudscapes presentation, not an exact implementation of Nubis or a meteorological simulation.

Generation: `node scripts/build-cloud-shadow-lab.mjs`. Seeded periodic gradient Perlin and inverted Worley noise form a 64 cubed RGB8 volume: base shape, fine erosion, broad weather variation. A height profile creates flat lower bases and tapered tops. Coverage thresholds the density. A 256 squared GPU map integrates 32 samples along the sun direction and applies Beer-Lambert extinction. The sky inspection preview ray marches the same volume with a simplified six-sample sunlight approximation. This is an artistic approximation; no multiple scattering or atmospheric model.

The cached sunlight map modulates direct lighting only. Ambient remains. Terrain and test objects sample the same map, with height-dependent sun projection. Coverage, discrete pattern scale and sun elevation rebuild the map and cloud preview after a short debounce. Wind shifts cached texture coordinates; clouds in the inspection panel and the mask thumbnail are snapshots. The 32/64/128-unit pattern scales divide the 128-unit shadow-map span, maintaining periodic wrapping. Larger worlds can reuse periodic textures at the cost of visible repetition; this test does not claim unlimited unique cloud cover.

Cloud coverage is an artistic density control, not an exact measured percentage of sky obscured. Stronger coverage means less transmission; full overcast retains ambient illumination. No CPU volume evaluation or ray marching occurs per frame after baking. Source volume is 768 KiB; two render targets and ordinary landscape rendering add GPU cost. Timings not yet benchmarked.

Run the project using the pinned engine in `.local/godot.json`. `-- --verify` checks volume upload, shader compilation, coverage/transmission endpoints and saves a screenshot in the Godot user-data folder. Export preset Windows Cloud Lab uses the existing verified custom release template. Runtime prototype assets and generator remain in the repository.

Reference: https://www.guerrilla-games.com/read/the-real-time-volumetric-cloudscapes-of-horizon-zero-dawn

## Revision 2: remove visible tiling

Supersedes the single-volume sampling and looping-mask description above. The spatial hash now uses separately mixed coordinate bits and two avalanche stages; generator checks neighbor correlation on all axes. Runtime density combines warped, rotated volume samples at different scales plus nonperiodic hashed weather noise. A New weather pattern button changes shared sampling offsets. Wind scrolls within the cache's margin; before reaching its boundary, the 128-world-unit cache recenters onto the same continuing density field, instead of wrapping a completed shadow image. The inspection preview refreshes at recenter/settings changes; it remains a snapshot between them. Additional samples increase bake cost, not ordinary per-pixel landscape rendering cost. The noise field is deterministic and procedural, not a fluid simulation or guaranteed infinite statistical uniqueness.

The verification checks half-map repetition difference at 39% coverage, different weather formations, and matching overlap across an 8-unit cache shift. Visual inspection confirms the previous repeated rows are gone in the revised default view. Final appearance remains subject to user review.
