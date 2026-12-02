# Production archer outline attachment pilot — R238C501

Enabled only for Wood Elf Archer; other unit types retain their current rendering. A renderer-owned bounded cache combines stable rigid attachment geometry and applies per-part model-view matrices on the GPU. Skinned bodies and deforming pieces remain separate. No production geometry/material/animation content is rewritten.

The initial integrated experiment preserved pixels but added CPU overhead. Reusing the pose system's already-prepared world matrices eliminated a redundant hierarchy update. The refined alternating full-outline CPU comparison measured 1.0625/0.9750 ms off versus 0.9375/0.9575 ms on. These modest, variable local measurements include mask and submission work and do not establish a whole-game FPS gain. Final repeat results are in outline-attachment-pilot-final-r501.json.

The browser harness compares actual body and silhouette render targets on six archers with different timing, at two walking times, ranged windup/attack presentation times and empty-ammo state. Each scenario compared 12 nonblank targets (511,488 channels) with zero differences in the refined run. It exercises dynamic attachment fallback; caches shrink from about 100 KiB to about 60 KiB as changing geometry leaves the batch. It does not simulate every combat action, death animation or water configuration and does not claim exhaustive visual QA.

The cache reserves at most eight roots and 2 MiB of vertex/index/matrix payload per renderer (driver/program/object overhead excluded). First-needed-draw setup allocates the combined buffers. Entries own only derived geometry/materials. Source resources and actor timing remain untouched. Exception paths restore all substituted materials and the scene override. Scene changes, WebGL context loss and renderer disposal clear entries. Unsupported geometry and missed cache eligibility use the original silhouette pass.

Tests: scripts/test-combat-outline-attachments.mjs and scripts/check-combat-outline-attachment-pilot.cjs. Runtime graph generation and full combat regression checks accompany handoff. Compare with adventurePartyOutlineAttachmentPilot=false. The user-requested pre-pilot checkpoint 48337cc was pushed and locally verified in the Proton mirror; this pilot is subsequent local work.

See UNIT_RENDER_OPTIMIZATION_PIPELINE.md: no artist-side bake, equipment merge or pipeline re-export is required. New production types require their own validation before opting in.

Final enabled-build verification: 292/292 combat regressions passed, shared navigation checks passed, runtime graph 91a98ca8ef27e18c24b5 verified after preserving source line endings. Final actual-render comparisons again had zero differing channels in all five scenarios. Full-outline means were 1.0125/0.9500 ms off versus 0.9300/0.9475 ms on. The second difference is tiny; treat the overall benefit as modest and scene-dependent. No total-FPS improvement is claimed.
