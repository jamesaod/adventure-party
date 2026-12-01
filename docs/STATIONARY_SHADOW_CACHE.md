# Stationary directional shadow reuse — R238C500

Enabled locally by default. Set `adventurePartyStationaryShadowCache=false` for the original full-mask path.

When a directional GPU shadow group contains both unchanged immutable captures and changed captures, retain the unchanged coverage separately. Copy that coverage into the normal mask and MAX-blend changing casters into it. The existing single final composite remains unchanged, so overlapping shadows do not darken twice. Fully unchanged frames retain the existing whole-mask shortcut. Local lights, fill lighting, canvas casters and WebGPU custom shadow materials retain their original path.

No animation state or timing is shared. Capture identity only identifies reusable presentation data; placement, geometry/part identity, opacity, light, receiver texture version and camera inputs remain in the cache key. Camera/light/receiver changes rebuild the cache. Removing casters changes the key; empty frames and explicit invalidation drop retained dependencies. Disposal releases the additional target and copy material/geometry.

Cost: one additional RGBA8 target, capped at 1024 pixels on its longest edge (at most 4 MiB, approximately 2.22 MiB at the tested 1024x569 size), plus one fullscreen coverage copy on mixed frames. No additional final shadow composite. Logical triangle statistics still describe the complete mask; `stationaryShadowPartsSkipped` reports avoided caster work.

## Verification

Production headless Chrome comparisons in `scripts/check-combat-stationary-shadows.cjs` compare the complete raw shadow mask with the original path. Moving, overlapping, camera-pan, zoom, caster-removal and stopped scenarios had zero differing channels. Camera scenarios are compared after warming the changed view; immediate invalidation is covered by the focused regression.

Initial alternating 35-sample runs measured original shadow submission means of 0.726/0.651 ms versus 0.249/0.229 ms with retention. One moving archer reduced caster mesh submissions from 110 to 9, skipping 101 unchanged parts. This measures CPU shadow submission, not GPU time or total FPS, and does not predict the benefit when most units animate simultaneously.

Raw latest measurements: `stationary-shadow-experiment-r500.json`. Focused test: `scripts/test-combat-stationary-shadows.mjs` (view/receiver/light invalidation, removal, local-fill fallback, empty frames, single composite, target disposal). Runtime graph and full combat regression checks accompany delivery. User visual QA remains separate.

Final enabled-build verification: 291/291 combat regressions passed, additional shared navigation tests passed, runtime graph `6089a543ce6f56d3bcaa` verified, and `git diff --check` passed. All six production mask comparisons again matched exactly. The regenerated battle had 108 parts (9 changing): alternating original submission means 1.129/0.726 ms versus retained 0.323/0.303 ms. Differences between runs reinforce that these are local pass timings, not an overall FPS guarantee.
