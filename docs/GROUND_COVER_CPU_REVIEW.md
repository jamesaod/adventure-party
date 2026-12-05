# Ground-cover CPU review and optional hybrid mode — 20 November 2026

Current cover is dense instanced blade geometry, not a flat grass image.
Layout and packed records are retained in steady state, but actor painter-order
boundaries subdivide grass/debris into many draws. drawUntil also flushes preceding
queued objects; its CPU timer includes that work. Cover timer rows overlap.
Do not sum them or attribute all queued work to grass geometry.

Fast ground layer is an optional Terrain Lab checkbox under Grass & ground cover.
It uses the existing textured floor for continuity, spaced canopy clumps (0.26
world units versus 0.065), and drains cover once in the first ground-cover interval.
Later actors render above cover, so grass no longer overlays their feet. Existing
dense rendering remains the default. Snow burial, wind, mover deformation, water
exclusion, terrain lighting/scorch and deterministic placements remain supported.
This is a deliberate ordering/appearance tradeoff, not identical visual output.

Controlled real-cover-module benchmark: 1600x1000, 216 fixed grass faces,
40 ordering intervals and 32 movers, 30 warm-up + 60 measured frames.
No production actors or queued-composite cost is included in this fixture.

| Metric | Dense | Hybrid |
|---|---:|---:|
| CPU cover frame submission | 0.783 ms | 0.165 ms |
| Cover draws | 102 | 3 |
| Instances | 335975 | 21243 |
| Submitted triangles | 6778184 | 483544 |

Approximately 79% lower CPU submission in this isolated test, not a whole-game FPS
claim. No GPU elapsed-time result was collected. Both cases reused layout.
Original screenshot's Ground cover CPU cost was 2.56 ms, below Unit outlines
4.36 ms and Snow 6.00 ms; nested cover timings must not be added together.

The zoom-detail condition also now includes kind 3 (the active canopy grass),
which previously only reduced detail while the camera was moving.
User visual QA is pending; local only.
