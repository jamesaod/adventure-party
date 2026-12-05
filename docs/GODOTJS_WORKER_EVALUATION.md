# GodotJS worker and texture evaluation — JS-EVAL-02

2026-12-02. Isolated diagnostic; production game and launch paths unchanged.

## Tested configuration

GodotJS v1.1.0.beta1-4.6.1, embedded V8, Windows, Vulkan Mobile, RTX3070, 640x480 diagnostic viewport,120FPS cap. Original `combat-snow-coats.mjs` plus dependencies, bundled to CommonJS without algorithm edits.4096x4096 uniformly eligible field. Seed8276.131072 deposits per requested batch. These are synthetic workload rates, not a calibrated reproduction of the production snowfall slider.

The worker owns the original snow simulation. Main-thread controls never wait for it. ArrayBuffer passed directly into a Godot PackedByteArray argument uses the binding's bulk conversion; a Uint8Array passed to the PackedByteArray constructor does not. Message data is cloned; this test does not assume zero-copy transfers.

## Results

| Test | Duration | Deposits | Frame p99 / max | Main-thread upload submission median | Input-to-handler max |
|---|---:|---:|---:|---:|---:|
| Full64MiB ImageTexture uploads |120s|61,079,552|39.65 /52.86ms|22.95ms|44.69ms, synthetic action|
| Sparse resident GPU texture |120s|61,210,624|8.61 /9.02ms|2.55ms|8.83ms, mouse Button|
| Sparse with slider/depth control |60s|15,802,040|8.65 /9.28ms|1.99ms|9.11ms Button;8.83ms slider|

All three end-of-run GPU readbacks matched every worker-output byte: zero mismatches across67,108,864bytes. The60second control run processed240 scheduled jobs,235button events and59slider changes. Slider clicks alternated14%/86% and changed subsequent worker batch sizes. Button toggled a0.0762 depth scalar, applied immediately as a shader uniform; it did not rebuild the field. This verifies control/transport mechanics, not production snow-displacement appearance.120second runs used a minimum250ms submission spacing with one job in flight; they do not demonstrate unlimited fixed-rate backlog recovery.

Sparse worker median96ms/p99 153ms; roundtrip median161.92ms. First/cold worker batch reached559ms; the main thread remained responsive. Sparse process snapshot: approximately746MiB working set/1003MiB private memory. Not a peak-memory measurement or direct comparison against production.

## Reuse and adaptations

Sparse texture writes reuse `native/godot/snow_gpu_field.gd` compute-patch mechanism. Diagnostic excludes its separate track-bank pass and adds an ArrayBuffer-facing method. This tests the migration's existing GPU bridge rather than substituting a new snow model. The retained alpha sentinel checks data transport, not real footprint generation.

Full-texture uploads have clear stalls; use sparse patches if proceeding. There is no demonstrated overall game-speed advantage over the Node helper yet. Different engine versions and isolated scene workloads prevent that conclusion.

## Cleanup and limits

The first sparse harness omitted GPU disposal and logged leaked RIDs. The final control harness explicitly disposes GPU resources; those warnings are absent. GodotJS still prints `worker is not explicitly terminated before garbage collected` despite explicit terminate and500ms shutdown allowance. Source indicates asynchronous termination/worker bookkeeping; treat lifecycle behavior as unresolved, not proof of a persistent leaked process. Test processes exited.

No battlefield scene, snowflake rendering, water/tree masks, animated foot/corpse brushes, visual tracks, or full seasonal regression tested. Uniform eligibility is deliberate. This is evidence for simulation/transport feasibility, not acceptance of the snow migration. Keep the working4.7.2 game unchanged until a separate battlefield integration validates those features and engine compatibility.

## Reproduction

`node scripts/godotjs-evaluation/run.mjs controls` builds into the separate local tools directory, runs the diagnostic, then replays its recorded workload through Node's original ESM source. Modes `lab` and `sparse` are also available. Requires the downloaded GodotJS editor and esbuild under C:/Users/james/Tools/GodotJS-evaluation. Raw logs, machine-readable results, and source SHA256 hashes are under scripts/godotjs-evaluation. Node parity results are stored separately alongside results.

Sources: https://github.com/godotjs/GodotJS/releases/tag/v1.1.0.beta1-4.6.1 and https://godotjs.github.io/documentation/experimental/worker/ . Downloaded release source was inspected for ArrayBuffer conversion and termination behavior.

## Original-source replay verification
Both sparse (467 batches) and controls (240 batches with recorded slider-dependent counts) were replayed in Node24 using the original ESM modules. Each compared67,108,864bytes against embedded-V8 output, with zero differing bytes. GPU readback separately matched that output. This establishes deterministic parity for these fixtures only.

