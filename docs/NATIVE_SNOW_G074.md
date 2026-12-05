# G074 — active snowfall deposit optimization

Retains 4096x4096 snow grid, all 16 source grain brushes/doses, random sequence, exposure probability, three global accumulation gates, shore/water limits and persistent foot/corpse cut channels.

Source review: js/combat-snow-deposit-worker.mjs returns sparse changed texels and brush positions/layers; combat-snow-deposits.mjs uses bounded typed batches. Native G073 still copied/uploaded its entire changed coat texture. This pass improves native CPU deposition, not the upload architecture.

Changes: flatten source brush dictionaries once into packed integer records; cache grid offsets and maximum brush extent. Deposit loop uses typed integer operations. Interior brushes omit redundant per-pixel boundary calculations; edge brushes retain exact bounds checks. Changed flag is only raised for real byte mutations, avoiding uploads for completely saturated unchanged deposits. No grain throttling, rate reduction, lower resolution or procedural substitution.

Validation:
- Controlled benchmark: five batches of 50000 deposits, fixed seed, 512 squared. Before ms [138.822,153.18,169.835,166.861,180.384]; optimized interior path [90.837,113.702,106.215,111.584,113.354]. Mean ~34% lower. Both hashes 88b04975b64160f82f7b6d902528c01d026471182960929c8f13886de2c5d737.
- snow_deposit_equivalence_test: 60000 deposits against frozen pre-G074 loop; exact byte and index equality across all three stages, water, shore caps, shelter, map edges and foot-track refill.
- snow_kernel_test: natural stages, scalar depth, feet/body cuts and idle upload suppression passed.
- Full 4096 GPU snow_depth_control_test passed. Final sample worker132.521 ms, apply6.398 ms, depthcontrol0.009 ms. Short active-frame sample median12.406/p9527.599/max36.331 ms.
- Prior G073 live sample worker253.595/apply6.536 ms. These are individual samples, not equal-work throughput averages; the deterministic benchmark above is the controlled comparison.

Remaining: 64 MiB whole-texture uploads remain on changing frames; next architecture step is sparse GPU updates like the browser implementation. No claim of stable target FPS or completed performance optimization. Prior corpse-settling timeout remains outside this pass. No assets or browser code changed.
