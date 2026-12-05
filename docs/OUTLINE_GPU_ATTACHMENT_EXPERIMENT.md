# GPU-transformed attachment silhouette experiment — 2026-12-01

Status: promising isolated result, not integrated into production. R238C500 remains unchanged.

## Design and correctness

Seven rigid production archer attachment meshes share one private geometry buffer. Each vertex retains its local position and has an attachment ID. Seven model-view matrices transform those vertices in the GPU vertex shader. The skinned body and ineligible meshes retain their separate draws. No skeleton, clip or animation timing is shared between units. Temporary material substitution is scoped to the private silhouette submission and restored in finally.

Five independently sampled walk poses across two production archers matched the original silhouette and outline pixel-for-pixel. Reference silhouette hashes differed across all samples, and body colors were unchanged after each probe. This is limited to those poses/type/equipment; it is not an all-clips, firing, death, water or production integration acceptance test. Each pose creates its own private test buffer, so long-lived topology/membership invalidation is not yet validated.

## Measurements

Final changing-matrix run, twenty alternating batches of fifty submissions per pose:

| Walk time | Existing CPU ms | GPU-combined CPU ms | All-position-refresh CPU ms |
| --- | ---: | ---: | ---: |
| 0 | 0.038 | 0.030 | 0.052 |
| 0.14 | 0.034 | 0.028 | 0.054 |
| 0.43 | 0.036 | 0.028 | 0.060 |
| 0.87 | 0.034 | 0.026 | 0.054 |
| 0.63, second archer | 0.034 | 0.028 | 0.054 |

Draws fall from 9 to 3. Candidate total includes matrix preparation, scene/material setup, renderer submission and uniform upload submission. During timing only, a tiny alternating matrix translation forces changed uniform values; pixel checks use the exact original transforms. The reference is a fixed-pose render, so this is not a full animated-frame benchmark. GPU execution time and whole-game FPS are not measured. Additional matrix preparation averaged roughly 0.0003–0.0008 ms; individual sub-microsecond samples are timer-limited, so prioritize aggregate total timings.

Transform payload is seven 4x4 float matrices, 448 bytes. Stable attachment position buffers do not need rewriting. Source position version changes trigger copying/uploading the combined 54,480-byte position buffer. The worst-case column forces all positions to refresh every iteration; it measures this cost but does not claim real firing changes all attachments. Topology setup measured approximately 0.1–0.7 ms, excluding shader compile/first upload. Extra arrays: 54,480 position bytes, 27,300 index bytes, 18,160 attachment-ID bytes, plus matrix data. Original source geometry stays resident.

## Decision

Keep as an experiment. A repeatable 0.006–0.008 ms isolated saving exists for transform-only refreshes, but dynamic position refresh can erase it. Do not claim a material FPS improvement or ship an incomplete lifetime cache for this saving. A production pilot would need per-owner bounded resources, topology/visibility/draw-range/material invalidation, dynamic geometry handling (ideally separate or partial updates), clip/attack/water tests, and whole-frame measurement before rollout. Existing stationary silhouette caching already skips these draws.

Reproduce scripts/check-combat-outline-attachments-gpu.cjs. Final raw data: outline-attachments-gpu-changing-matrices.json. Earlier unchanged-matrix timing: outline-attachments-gpu.json. Raw `reuseCopy` field denotes the combined attachment candidate, not a texture copy. Script syntax, runtime graph and diff whitespace checks passed. No runtime change or push; normal Firefox was untouched.
