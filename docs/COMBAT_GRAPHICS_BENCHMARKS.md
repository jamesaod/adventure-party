# Combat graphics benchmarks

`scripts/benchmark-combat-graphics.cjs` runs five presentation workloads through the production game renderer, using the existing terrain-lab bridge. It creates fresh isolated browser contexts and never saves a game or changes the user's browser profile. This measures graphics presentation, not AI, combat rules, damage resolution, or end-to-end gameplay latency.

## Workloads

All cases use seed 238457, a 1600x1000 viewport, device scale factor 1, zoom 1, rotation 0, and the current terrain preset (recorded in the output). Turns are held. The player plus six Orc Warrior copies are used except in melee, which has 24 Orc copies plus the player.

- Forest: 40 production tree specimens at explicit positions in `scripts/combat-graphics-forest.json`, with ordinary ground cover and seven units. Explicit coordinates avoid dependence on asynchronous startup consuming random numbers.
- Melee: 25 units; the Orcs continuously exercise authored attack presentation with staggered, frame-indexed phases. Trees are removed in this isolated fixture.
- Snow: seven units and a six-unit snow-depth adjustment through the existing snow state; no ongoing snowfall, so accumulation does not depend on load duration. Coverage must be nonzero.
- Water: seven units with the preset stream enabled; the current production surface-wave setting remains authoritative. This is a stream rendering workload, not a claim that every unit is submerged.
- Effects: seven units with 70% rain, 50% cloudiness, 50% wind, and a repeatedly sampled radius-three production fireball explosion. No damage or spell mechanics run.

Each case has two repeats, each with 45 warmup frames, 90 stationary frames, and 90 frames following a fixed sinusoidal pan. Startup snow is explicitly cleared before applying the case's depth; dry cases must retain zero actual coat values at sampled visible ground positions. The coat-completion diagnostic counts fully sheltered texels as complete even with zero snow, so it is not used to assert dryness. Camera phase is based on sample index. Weather and tree animation retain real-time clocks, so the fixture is repeatable but not pixel-deterministic. Initial asset/shader loading is excluded; first-use/load-time benchmarking is separate work.

## Run

Serve the active repository at `http://127.0.0.1:8276/` or set `GAME_BASE_URL`. Install/use Playwright outside the repository, and supply its module path and Chrome executable if required:

```powershell
$env:PLAYWRIGHT_MODULE = '<absolute path to playwright module>'
$env:BROWSER_EXECUTABLE = '<absolute path to Chrome executable>'
node scripts/benchmark-combat-graphics.cjs '<absolute output path>.json'
```

`GAME_REPO_ROOT` can override the repository root when running a staged script. It must match the served repository. The script fingerprints index.html and top-level js/*.js and js/*.mjs before/after the run, and rejects source changes during measurement. This fingerprint does not cover all binary assets; model/texture changes must also be recorded when comparing results.

## Output and comparisons

The JSON records raw per-frame CPU samples and counters, mean/median/p95/max summaries, draw calls, triangles, geometry/texture counts, canvas size, browser version, renderer/driver details, effective settings, actor/tree layout, snow coverage, and reported target/cache memory estimates. The estimates are not total VRAM usage.

The harness resets GPU diagnostic query history between phases using a fresh sampler on the existing profiler object. It never substitutes a renderer. GPU results are asynchronous sampled pass timings; unready trailing queries are excluded. Unsupported timing is reported as unavailable, never as zero GPU cost. CPU phases overlap and must not be summed. Headless frame intervals are not a prediction of user-visible monitor FPS.

Compare the same browser, adapter/driver, viewport/canvas dimensions, model/texture assets, scenario settings, and instrumentation. Use both repeats; inspect frame-time p95/max as well as mean CPU cost. Expected source changes are shown by the fingerprint. Background GPU load and thermal state can still alter results. The two expected optional prepared-model cache misses are retained in the report; other HTTP failures and page errors fail the run.

No visual previews or screenshot acceptance are implied. User visual QA remains separate. Keep benchmark results local unless publication is requested.


## Baseline — 24 November 2026

Chrome 158.0.8127.89, headless, NVIDIA RTX 3070 through ANGLE/D3D11. Five scenarios, two repeats each, 1,800 measured frames plus 450 warmup frames. All workload checks passed, no page errors, and the fingerprint of 454 runtime source files remained unchanged. Only the two expected optional prepared-model cache misses occurred per case.

| Scenario | Stationary CPU mean (ms) | Panning CPU mean (ms) | Panning CPU p95 (ms) |
| --- | ---: | ---: | ---: |
| forest | 7.41 | 11.68 | 15.30 |
| melee | 12.23 | 13.80 | 17.50 |
| snow | 4.58 | 6.17 | 8.60 |
| water | 4.61 | 6.84 | 9.40 |
| effects | 8.08 | 9.65 | 12.50 |

CPU submission time is not FPS or whole-frame GPU time. GPU pass timings have five resolved samples per phase in this run; use them to select an investigation, not claim small percentage gains. The detailed baseline is `docs/benchmarks/combat-graphics-2026-11-24.json`; raw per-frame samples remain at the local path recorded there. Benchmark/script/fixture checks passed; production rendering code was not changed.

