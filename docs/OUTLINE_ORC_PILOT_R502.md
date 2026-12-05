# Orc Warrior attachment outline pilot — R238C502

Orc Warrior is enabled after opt-in production tests; Wood Elf Archer remains enabled. No batcher algorithm, authored assets, body materials, skeletons, clips or animation clocks changed. One existing asset-type allowlist was expanded. The same dynamic-geometry fallback, cache bounds and lifecycle cleanup apply.

## Correctness and isolation

Private headless Chrome fixture uses twelve actual production Orc Warriors, including axe/shield and flail/shield appearances. To ensure each produces a hidden-unit silhouette, the fixture places them at existing tree-occluded archer locations and grants friendly visibility. This is test-only, not a gameplay change. Only Orc asset eligibility changes between reference and candidate; the archer setting remains fixed.

Two walking times with different per-unit offsets, melee windup and two attack times compared actual body and silhouette targets: 24 targets and 1,026,048 channels per scenario, zero differences across all five scenarios. The original appearance and independently timed presentations therefore match within these fixtures. This does not assert every animation clip, equipment variation or environmental configuration is covered. Dead units are already excluded by drawHiddenUnitOutlines, so this optimization does not change corpse/flail-settling rendering.

## Performance before activation

Initial short comparisons were mixed (2.265/2.250 ms off versus 2.300/2.065 ms on), so they were not used alone to authorize activation. The longer repeat uses identical walk-time sequences and balanced ordering with 20 warmup and 80 measured frames per block:

| Mode | Block mean CPU ms |
| --- | --- |
| Off | 2.550, 2.483, 2.504 |
| On | 2.199, 2.315, 2.140 |

Mean across blocks: approximately 2.51 to 2.22 ms, around 0.29 ms (12%) lower in the full hidden-outline CPU category for this fixture. This includes preparation/masks/submission and other unchanged outlines; it is not total FPS or GPU execution time. Frame timings remain variable. Avoided attachment draws were 24 in the longer fixture (26 in the initial fixture with a different equipment mix). Final enabled-build repeat: outline-attachment-orc-final-r502.json.

The observed renderer cache remained below 0.5 MiB, including existing archer entries, versus the existing 2 MiB payload cap. Stable attachment matrices are updated per draw; no per-vertex CPU rebuild was introduced.

## Reproduction and rollout

scripts/check-combat-outline-attachment-orcs.cjs asserts production default eligibility, both axe and flail fixtures, nonblank targets and pixel parity. Reports: outline-attachment-orc-experiment.json, outline-attachment-orc-repeat.json and final enabled-build output. The shared adventurePartyOutlineAttachmentPilot=false comparison flag restores original submissions. This is local R238C502 work; no push requested this turn.

No artist creation/import workflow changes are required. Other types remain disabled pending their own appearance and measured performance checks. See UNIT_RENDER_OPTIMIZATION_PIPELINE.md.

Final enabled-build verification: default eligibility confirmed, all five pixel comparisons matched, 292/292 combat regressions passed, and runtime graph 141b7b80acca02c44fc1 verified. Final block means averaged 2.743 ms off versus 2.395 ms on (12.7% lower for this outline category); all three pairs favored batching. Equipment mix and scene generation vary between sessions, so compare within each run. No whole-game FPS claim.
