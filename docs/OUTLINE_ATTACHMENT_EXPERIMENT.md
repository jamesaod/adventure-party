# Combined rigid attachment silhouette experiment — 2026-12-01

Status: tested, not enabled. Production remains R238C500.

## Method

Private Chrome experiment on production Wood Elf Archers, preserving the existing non-MSAA silhouette and edge shader. Keep skinned meshes separate. Combine seven visible rigid meshes into one position/index buffer; retain their current individual world transforms by CPU-transforming their positions into the silhouette scene coordinates each submission. Exclude skinned, instanced, morph-target and array-material meshes. Preserve draw ranges, camera layers and visibility. Original materials are restored in finally and temporary geometry/materials/targets disposed.

One-time topology assembly is measured separately. Position storage is reused; each timed candidate still refreshes every position and marks the buffer for upload. Timing includes preparation, material swaps, draw/clear and upload submission. It does not measure GPU execution or total game FPS. The reference includes its original silhouette draw. Twenty alternating batches of fifty submissions per path/pose reduce ordering bias. Already-prepared transforms are reused in the final version rather than redundantly updating the rig.

## Results

Five samples: first archer at walk times 0, 0.14, 0.43, 0.87; second archer at 0.63 while other archers retain different times. All five produced distinct reference silhouette hashes, zero silhouette/outline differences and zero body-color differences after restoration. This checks two independently timed instances of one production type, not all animation clips or equipment combinations.

- GPU draws: 9 to 3.
- Original CPU submission median: 0.034–0.036 ms per update.
- Combined total CPU median: 0.356–0.370 ms per update.
- Candidate preparation mean: 0.321–0.342 ms.
- Candidate draw/upload submission mean: 0.035–0.041 ms.
- One-time topology setup: approximately 0.1–0.3 ms in these runs.
- Combined data: 4,540 vertices, 6,825 32-bit indices; 54,480 position bytes refreshed per update plus 27,300 index bytes uploaded initially. About 80 KiB of additional CPU buffer storage and comparable GPU buffer storage, excluding driver overhead. Original geometry remains resident.

Mean components and median totals are different summaries and should not be added as exact identities. Raw reference report retains the historical `reuseCopy` field name for the combined candidate, not a texture copy.

## Decision

Do not adopt CPU-transformed attachment merging. It preserves tested appearance but is approximately ten times slower for this isolated silhouette update. Fewer draw calls alone are not a performance win. Existing held-silhouette caching remains in place, so this cost primarily matters when the silhouette must refresh.

A possible follow-up is keeping attachment vertices in their own local coordinates and applying a per-attachment matrix on the GPU, avoiding the per-vertex CPU rewrite. Dynamic bow/string geometry, independent unit ownership, matrix palette limits and setup/upload cost still require testing; this experiment does not establish that approach as a win.

Reproduction: scripts/check-combat-outline-attachments.cjs. Final data: outline-attachments-prepared-transforms.json. Earlier redundant-transform-update version: outline-attachments-experiment.json. Syntax, generated runtime graph and whitespace checks passed. No runtime edits, broad rollout or push. Visual coverage is automated pixel comparison of these fixtures; user gameplay QA remains separate.
