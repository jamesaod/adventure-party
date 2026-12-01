# Outline submission grouping experiment — 2026-12-01

Status: tested and not enabled. Runtime remains R238C500.

The isolated Chrome harness captures seven real production outline quads, retaining their silhouette and occlusion textures and cloning their per-unit uniforms. It compares separate renderer submissions with one scene containing all seven quads in explicit original order. It does not change unit animation state or production rendering. Both original placement and forced overlap matched exactly across all RGBA channels, with nonblank output required.

Result: GPU draws remain 7 versus 7. Median CPU cost per seven-outline group was 0.018 ms individually versus 0.013 ms grouped (12 alternating batches of 100 submissions). The approximately 0.005 ms saving excludes queue management, silhouette preparation, mask preparation and texture uploads. Timing uses the forced-overlap fixture after pixel checks; it is an isolated renderer-call experiment, not a complete in-game frame comparison or GPU measurement.

Decision: do not implement production queue integration for this small best-case saving. The implementation would need ordering barriers for Canvas fallbacks, stable texture lifetimes through LRU eviction, per-frame uniform storage, and compatibility with the custom WebGPU material path. Those costs are absent from this result.

This does not rule out a real single-draw atlas/texture-array design, which would require packing separate silhouette and occlusion images and measuring upload/bandwidth costs. The more direct next investigation is generating dedicated silhouette coverage during body rendering using multiple render targets. That must first resolve the existing MSAA/non-MSAA coverage mismatch documented in BODY_SILHOUETTE_REUSE_EXPERIMENT.md; no appearance equivalence or performance gain is assumed.

Reproduce: scripts/check-combat-outline-batch.cjs with PLAYWRIGHT_MODULE and BROWSER_EXECUTABLE set to the established isolated Chrome environment. Raw results: outline-batch-experiment.json. No source or generated runtime changes, no push, no user Firefox access.
