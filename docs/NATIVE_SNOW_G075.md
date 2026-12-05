# G075 snow migration audit — checkpoint, NOT complete parity

The user requires source migration, not screenshot approximation. Browser sources remain unchanged. This checkpoint records both validated corrections and unresolved deltas; it is not a finished visual/performance handoff.

## Validated corrections

- Actor contacts use calibrated foot-joint clearance; projected boot bounds determine brush size/center only.
- Native swept capsule raster now matches actual browser createFootprintLayer geometry and its shader equation: 16,384 curved/overlapping samples, zero byte difference. Fixture generator imports the original module rather than a retyped substitute.
- Track records refill uniformly from deposition progress, separately from grain RGB. Source 4096-record cap retained. Original coat colors, powder composition, bounded slope and compacted tint calculations ported, but display/linear color-space parity remains unproven.
- Actual mouse input passed, including scroll-container hit testing: latest cached setup 760 ms, click observed after two frames in 37.9 ms. Cold setup still 27.24 seconds. Cache is mitigation, not elimination of initialization work. Controls explicitly show preparation; file reads happen on worker.
- Source-data builder now avoids rewriting identical data, preserving cache validity across unchanged builds.
- Full integration passed three coat gates, water exclusion, manual adjustments, foot sampling, corpse settling/impression, clearing and teardown. Movement regression passed eight original curve/arc fixtures; six ObjectDB objects leaked on that separate test's exit.

## Important remaining differences

| Area | Browser source | Current native implementation / consequence |
| --- | --- | --- |
| Uploads | Worker returns sparse indices/values and grain draw batches; dirty field rectangles for feathering | Changed frames duplicate/upload a full 4096-square RGBA field, 64 MiB. Not equivalent resource use. |
| Coverage indexes | Two bitsets plus Fenwick row counts | Missing lists plus reverse index arrays: 115.57 + 128 MiB in measured initialization. Equivalent browser bitsets at this size are about 4 MiB, excluding small row tables. |
| Other memory | Area-weighted ground-cell sampling; compact coat fields | Additional 59.88 MiB allowed-index array, dense depths/heights/masks. Measured packed initialized kernel arrays total 655.45 MiB; excludes GPU, inputs, transient copies, dictionaries and meshes. This is not a measured browser/native total-memory comparison. |
| Accumulation clock | Main-frame earnedSnow and retained pending grain credit while worker is busy | Native elapsed credit clamps to .25 seconds and grain credit is capped. Worker delays can discard elapsed accumulation/backlog. This is a behavior bug, not just optimization. |
| Storage | RGBA coat texture uses A for extra height; separate cut/rim textures | Native A is the footprint cut, manual depth is one global offset, rims sampled in ground shader. Manual mixed-depth/saturated histories are not proven equivalent. |
| Geometry | Shared instanced barycentric patch per clipped source triangle, subdivision 8 | Offline expanded meshes. 16/32 subdivision experiments did not establish parity; reverted to 8. 56 fixed chunks allow culling without a moving LOD square. Ground 1,092,096 triangles; separate water mesh same count. |
| Lighting | Original snow blending/compacted tint in browser display pipeline; authored lighting | Godot spatial material lighting/tone/color conversion. Reusing numeric RGB values in ALBEDO does not prove matching display colors. Native ground self-shadowing removed to match absence of that extra source effect; still receives tree/unit shadows. |
| Foot / corpse kick-up | combat-snow-kickup.mjs, bounded 256 particles | Not ported. Ground bank displacement is not a substitute for these particles. |
| Snow on corpses | Independent elapsed snowfall, top-surface mask, whitening, water exclusion, local melt | Ground corpse silhouette impression exists; separate corpse snow accumulation is absent. |
| Local melting / heat | Cell-scoped melt, feathering, heat stepper, warm grains/steam; retained footprint strengths updated | Basic radial native melt only. Retained native track records are not reconciled with local melt and could reappear on refill. Full heat/feather/steam path missing. |
| Trees | Separate shelter/deposition/exposure-history and branch snow mechanisms | Native canopy mask is simplified radial/season logic, not full tree snow migration. No native branch snowfall clock found. |
| Flakes | Original height/drift/rate and shared bounded kick-up stream | Native shader-clock flakes use different drift/height equations and physical/environment lighting. Smooth animation is useful, not trajectory parity. |

## Next implementation order

1. Port retained elapsed/backlog semantics and compact bitset/Fenwick indexes; replace full-field changed-frame uploads with sparse GPU updates. Cache alone is insufficient.
2. Compare original and native world/height scale, filtering and display-space shading on identical saved fields/camera. Do not use more tessellation as a substitute. Close-view faceting is unresolved.
3. Port remaining source kick-up, corpse accumulation and local melt/heat integrations; verify shelter and branch snow separately.
4. Require same-input field checks plus rendered tracks/corpses, real input latency, cold/warm startup and measured CPU/GPU/memory before calling the migration complete.

Short performance samples (RTX 3070): 16-way experiment active frame median15.482/p9517.337/max19.982 ms; 32-way fixed chunks median20.109/p9523.884/max25.089 ms. These do NOT describe the reverted final eight-way geometry or sustained whole-map performance. Worker samples ~300–415 ms; upload/apply ~6–7 ms. Do not claim completed optimization.
