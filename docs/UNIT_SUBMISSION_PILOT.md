# Production unit-submission pilot � 29 November 2026

Baseline: local R238C495. No runtime optimization or version change was shipped by this pilot.

Scope: Wood Elf Archer only. The production body is already one skinned mesh and one material. Equipment produces the remaining submissions. Existing independent animation sampling and prepared-pose ownership were not changed.

## Measured draw breakdown

At the tested walking pose and normal ammunition, one archer renders nine body draws and nine outline-mask draws. Its shadow snapshot contains nine mesh parts (this is not a measured shadow draw count per light). Three draws belong to visible spare quiver arrows. At 0/1/2/4/20 ammunition, visible spare meshes were 0/0/1/3/3. Bow pickup/release also controls their visibility and scale, so these are not static decoration that can be blindly merged.

The separate inventory script reports aggregate body counts across the roster, not counts per unit. It does not reliably identify cloned shadow attributes; absent shadow results there do not mean zero shadow draws.

## Upper-bound experiment

Isolated headless Chrome, warmed production materials, 256px offscreen target, 30 alternating batches of 100 renders per mode. Temporarily hide the spare-arrow bundle, then restore it. This is a diagnostic omission, NOT an acceptable optimization. Geometry, materials, rigs, and shipped visibility remain unchanged.

| CPU submission median per render | All arrows | Spare arrows omitted |
| --- | ---: | ---: |
| Body | 0.029 ms | 0.025 ms |
| Outline mask | 0.033 ms | 0.031 ms |

Both renders restored to exactly identical pixel buffers, with a nonblank baseline. Three submissions disappeared in each diagnostic mode. Results are isolated CPU elapsed timings; they exclude pose sampling and the complete game pipeline, do not measure GPU cost, and are not a whole-frame FPS prediction. Differences this small should not be treated as robust cross-device speedups.

## Decision

Do not introduce quiver batching or expand to other production units based on this result. Batching requires preserving dynamic ammunition visibility, pickup/scale, shadow skinning and per-actor prepared-pose restoration. Its extra state/geometry/palette machinery is not justified by the measured submission opportunity. The body is already a single draw; changing body topology or skeletal animation is not part of this pass.

Next useful investigation: measure time spent around each actual production body/shadow/outline pass, including preparation, render-target changes, uploads and compositing. The isolated draw loop does not explain the previously reported multi-millisecond Models/Outlines totals. Target that unexplained work before a broader batching rewrite.

Reproduce: scripts/check-combat-unit-submission-pilot.cjs. Raw results: unit-submission-pilot-r495.json. Use the established PLAYWRIGHT_MODULE and BROWSER_EXECUTABLE environment variables with the local game on port 8276. This opens only an isolated headless browser.


## Follow-up: production passes and R238C496 material-binding pilot

Measured 80 warmed production frames in isolated Chrome. This was the actual grass battlefield, not the earlier isolated nine-draw loop. Six production archers accounted for 0.615 ms/frame in body callbacks, including 0.386 ms/frame in renderer.render; queue preparation was 0.081 ms/frame and cached shadow preparation 0.065 ms/frame. These nested numbers must not be added together. The renderer-wide Models total was 2.206 ms/frame, including 1.877 ms/frame in submission callbacks for all units. The target pool held eight targets, approximately 10.6 MB, with eight cumulative allocations; warmed upload hooks saw no repeated target-storage allocations. These Chrome measurements do not reproduce the user's older Firefox stalls or measure GPU execution.

One redundant preparation step was confirmed: the archer has ten mesh/material visits but only five distinct materials. Its shared arrow and bowstring materials received identical lighting, water/snow, tint and opacity assignments repeatedly within each draw.

R238C496 enables draw-local material deduplication only for the stable Workshop package ID `wood-elf-archer`. It traverses current attachments each time, visits every distinct material once, and discards the visited set immediately. No state is cached between actors or frames. Other packages keep their existing repeated-visit behavior. Geometry, textures, body/shadow submissions, skeletons, clips, pose ownership and timing are unchanged. The diagnostic switch `adventurePartyDeduplicateMaterialBindings=false` restores the old binding loop for comparison.

Validation:
- 288/288 combat regression scripts passed, plus the separate universal navigation regression.
- Production body render targets: six archers, 98,304 pixels compared, zero differing channels, nonblank fixtures. Ten material visits reduced to five bindings per draw.
- Production prepared-pose isolation: 11 checks passed in this run, including restoring one actor's pose after another actor borrowed the rig.
- Runtime graph: `468331f436e6435b4a01`.

The material-update reduction is verified; an overall FPS improvement is not established. No batching expansion to other production units. Raw profiles and the parity result are saved alongside this document. The moving fixture animates one archer in place with a complete movement-presentation record; it does not issue movement commands or alter movement rules.

Moving scenario completed: 80 frames with one archer walking in place. Six archer body callbacks averaged 0.686 ms/frame, shadow preparation 0.405 ms/frame, outlines 0.309 ms/frame. The full-roster Models total was 2.201 ms/frame. This is a different workload from the standing baseline, not an A/B speed comparison. Final-frame counters confirmed one new shadow palette snapshot/upload, one prepared-body reuse and one prepared-outline reuse for the moving unit; the target pool remained eight allocations. No evidence of a per-frame target reallocation loop in either scenario. Further work should inspect animated shadow/outline preparation while preserving these verified reuse paths.


## R238C497 - frame-owned preparation pilot

Scope: the production Workshop package `wood-elf-archer` only, living units with the existing prepared-pose-safe rig. `combat-frame-pose.mjs` coordinates body, projected-shadow, GPU-outline and alternate-outline consumers. The first consumer prepares a pose and saves a per-actor snapshot; subsequent consumers borrow that snapshot synchronously and restore the shared rig afterward. It no longer requires the shadow pass to run first, and includes held poses as well as animated poses. The existing one-frame pose cache still owns transform, visibility and morph snapshots; skeletons/clips/assets are not duplicated or merged.

A single time is captured on the first coordinator use in a performance-frame epoch. Reuse checks actor identity, epoch, frame handle, width, walking seconds and a value key of clip-selection inputs, equipment state, ammunition, facing/view rotation and ranged-aim values. In-place input edits invalidate, rather than silently reuse an earlier state. Changed attachments fail the existing hierarchy check and prepare again. Input changes within a frame may legitimately require a new preparation. Width-specific preparation preserves the existing arrow display scaling.

The outline path releases its temporary pose borrow BEFORE flushing pending body commands. It reacquires inside the actual mask-render callback, preserving painter order and avoiding nested borrowers overwriting each other. Held outline-image caching remains in place. The coordinator has no animation loop, promises, worker synchronization or global actor references; actor records use WeakMaps and snapshots reuse their numeric buffers.

Dead units, embedded-arrow modifications, tree interactions and carried tree/boulder attachments retain the existing path. Other Workshop packages are unchanged. `adventurePartyFramePosePilot=false` provides the legacy comparison path; disabling prepared-pose reuse also bypasses the pilot. This is a deliberate first production-unit test, not completion of a renderer-wide migration.

Validation: 289/289 combat regressions passed. Coordinator tests cover first-pass ordering, shared frame time, interleaved independent actors, thrown render callbacks, new frames, changed width/frame handle, in-place aim/equipment edits and attachment changes. Production browser comparison uses six archers at distinct fixed walking times: body and outline targets are pixel-identical and all shadow matrices/palettes match the legacy path. Production prepared-pose isolation checks also passed. See `scripts/check-combat-frame-pose.cjs` and `docs/unit-frame-pose-parity-r497.json` for reproducible details.

Performance claim: the pilot guarantees one preparation per unchanged actor/input combination within a frame regardless of pass order. The former shadow-first animated path already reused poses, so this is not a claim that all animated sampling counts or whole-game frame times improve. No overall FPS gain established. Runtime graph: `22c6fb494f683ccd8c85`. Local only; no push or expansion.


## R238C498 - standard production-rig expansion

Expanded the frame-pose coordinator from Wood Elf Archer to Wood Elf Mage and standard Orc Warrior loadouts. Eligibility still requires `preparedPoseSafe`; the existing flail exclusion, giant/tree-hauler exclusion, embedded-arrow exclusion, corpse exclusion and carried-object exclusions remain authoritative. Carl and runtime test fixtures are not enabled. Per-draw material deduplication remains archer-only; this change expands pose ownership, not other experiments.

Why specialized rigs remain excluded: flail corpse presentation can rewrite chain vertex/normal arrays; tree/boulder controllers can alter attachment and capture state beyond the current transform/visibility/morph snapshot. Enabling these without extending and testing that ownership would risk visual regressions. They continue their existing rendering/animation path. The expansion is complete for the standard production rigs, not a claim of universal coverage.

Staged production validation in isolated Chrome:
- Orc Warrior + Wood Elf Archer: nine shadow poses matched; thirteen body/outline targets, 131,968 pixels, zero channel differences. Nine eligible actors prepared once each, at distinct fixed walking times.
- Orc Warrior + Wood Elf Mage: nine shadow poses matched; nine body/outline targets, 91,904 pixels, zero channel differences. Nine eligible actors prepared once each, at distinct fixed walking times.
- Production independent-pose restoration: ten checks passed.
- Full combat suite: 289/289 passed, including casting progression/release/death-priority tests; separate universal navigation checks also passed.
- Runtime graph and whitespace checks passed: `57a5937ff6e3e07515f7`.

Reproduce with `scripts/check-combat-frame-pose-expansion.cjs`, adding `--mage` for the second roster. Reports: `unit-frame-pose-expansion-r498.json` and `unit-frame-pose-mage-r498.json`. Browser fixtures are isolated; the user's live session is untouched. These are correctness and preparation-count checks, not evidence of an overall FPS improvement. Local only; no push.


## R238C499 - conservative outline early rejection

The renderer already rejected units with no overlapping occluder bounds, and WebGL already read/cached mask coverage to reject empty masks later. This pass does not claim to introduce those existing optimizations.

Added two earlier proofs of no contribution: reject a padded outline rectangle wholly outside `battlefieldViewportBounds()`, and mark a mask empty when no tree image, fallback decoration or wall polygon was drawn into it. Exact viewport boundary contact is retained; invalid bounds fail open. The rectangle uses rounded dimensions and existing padding. The empty-mask path avoids a readback; no new readback was introduced. Existing shader, radius, antialiasing, visibility rules, animation and pose reuse remain unchanged. A diagnostic comparison switch, `adventurePartySkipEmptyOutlines=false`, restores the old decisions and invalidates the covered cache appropriately.

The native GPU coverage shortcut is currently selected by renderDevice (the experimental backend), not ordinary WebGL. On WebGL the new no-draw proof can avoid an existing CPU mask read, while the viewport proof avoids mask construction/cache work. Do not describe this as a demonstrated reduction in final WebGL GPU passes.

Validation: 290/290 combat regressions plus the separate universal navigation checks passed. Focused tests cover cached empty masks, no-readback behavior, real coverage retained, padded edge crossings, exact boundaries, invalid coordinates and old/new switching. Actual GPU outline layers matched pixel-for-pixel at three camera positions in isolated Chrome (1620x900 each). When switching modes, observed mask builds were 14->12, 14->14, and 14->7 respectively. Final outline draws were 7->7 in all three scenes. This is verified preparation-work reduction in some views, not a measured whole-frame FPS improvement.

Reproduce: `scripts/check-combat-outline-safe-skips.cjs`; raw results in `docs/outline-safe-skips-r499.json`. Runtime graph `14a3a394ea7e63fe16fc`, syntax and whitespace checks verified. Local only.
