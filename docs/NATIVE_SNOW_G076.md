# G076 — local V8 snow helper experiment (2026-12-02)

## Result and scope

The original browser deposition module now runs in a local Node/V8 helper selected explicitly by `--snow-v8`. It imports `js/combat-snow-coats.mjs` directly; the browser source was not copied or rewritten. Godot still owns rendering, animated contacts, current track/refill/corpse processing, visible flakes, and elapsed-time accounting. The helper is an experiment, not a standalone exported-game dependency or a claim of complete snow migration.

Run `Launch Snow V8 Test.cmd` from the repository root. It resolves this machine's Node executable through `.local/snow-v8.json` and Godot through `.local/godot.json`. The HUD identifies `G076 / V8 TEST`. Existing launchers retain GDScript unless explicitly opted in. No remote service, network connection, or OneDrive output is used. Local Node 24 is currently supplied by the Codex runtime; packaging a supported independent runtime or a compiled Godot extension remains a separate decision.

## Architecture

- One persistent local helper per snow system, connected by binary-framed standard input/output. Only the background worker waits on it; UI and rendering never wait on a helper response.
- The original three-coat gates, brush doses, exposure rejection, gap filling, and visible-flake landing flag execute in the original module. Sampling continues the native eligible-texel policy; it is not claimed identical to the browser's area-weighted triangle sampling.
- Initialization transfers the existing 4096-square field once through temporary files in the game's local user-data directory. Files are removed after import. Water/shelter/local-melt revisions reinitialize the helper from the current field; they are not yet optimized into sparse helper-side changes.
- Ordinary results transfer sparse RGB changes. Native A is retained foot/corpse compaction, not the browser extra-height channel. Sparse RGB patches are mirrored into the native field; track/refill patches follow in a separate ordered GPU dispatch, avoiding overlapping writes within one dispatch.
- Earned deposition remains queued rather than discarded. Helper errors retain earned work and report an error. EOF closes the helper; normal scene teardown closes its pipes. No helper was left running after tests.
- The manual depth control remains an immediate shader scalar. It does not rewrite the displacement field.

## Measurements on this machine (RTX 3070)

Full battlefield, maximum snowfall, visible flakes enabled, 120 seconds, control edits every second:

| Measurement | Result |
|---|---:|
| Median frame | 11.856 ms |
| 95th percentile frame | 13.083 ms |
| 99th percentile frame | 13.642 ms |
| Worst frame | 22.759 ms |
| Worst direct control callback | 0.109 ms |
| Maximum queued deposition | <1 grain (fractional credit only) |
| Drain after stopping snowfall | 0.084 seconds |
| Visible flakes | approximately 8,300 |
| Cold field preparation | 30.582 seconds |
| Cached preparation, including helper startup | 1.603 seconds |
| Scripted mouse click during snowfall, including two input frames | 23.659 ms |

A 30-second initial test drained in 0.331 seconds, compared with 39.269 seconds for the earlier GDScript-only run. These are local measurements, not hardware-wide guarantees. A helper memory snapshot during integration was 396 MiB working set / 368 MiB private memory, in addition to Godot.

The controlled earlier same-field benchmark ran 131,072 original-source deposits with identical resulting SHA-256: V8 deposition/packing 112/45 ms versus GDScript 397/194 ms. GPU rendering was excluded. G076 also retains the prior compact bitset/Fenwick indexes, sparse GPU updates, and elapsed-time fixes; the native packed initial-state audit was 356.13 MiB versus G075's 655.45 MiB, excluding transient and GPU allocations.

## Checks completed

- `snow_v8_parity_test.gd`: 20,000 source-fixture deposits byte-identical through all three coats; missing counts; compaction alpha preservation; clear/reinitialize does not resurrect old snow.
- `snow_browser_accumulation_test.gd`: existing GDScript source parity and retained elapsed-time/backlog regression passed.
- `snow_source_parity_test.gd`: 16,384 footprint raster samples, curved sweep/MAX overlap/refill; zero byte error.
- `snow_gpu_patch_test.gd`: exact sparse bytes, edge indices, alpha, clear order, overlapping deposition/contact dispatch order, teardown.
- `snow_test.gd` with `--snow-v8`: full battlefield flakes, uniform depth, water exclusion, walking tracks, corpse settling/contact, clear and teardown. Final GPU field equals CPU field byte for byte.
- `snow_v8_sustained_test.gd`: 120-second full-map maximum snowfall and repeated controls passed.
- `snow_input_test.gd` with `--snow-v8`: actual Godot mouse-event dispatch to slider and add button during active work passed.
- Local PowerShell/Node launcher smoke test passed. Helper process inventory empty after teardown.

Logs: `.local/g077-v8-sustained.log`, `.local/g077-v8-parity.log`, `.local/g077-native-parity.log`, `.local/g076-foot-parity.log`, `.local/g076-gpu-ordered.log`, `.local/g076-v8-integration.log`, `.local/g076-v8-input.log`. The g077 filename prefix was an experiment label, not the delivered HUD revision.

## Remaining limits

Cold field construction still takes around 30 seconds; the existing PREPARING SNOW state remains until ready. Cached startup is fast. Rare water/shelter changes still rebuild substantial native state. The helper duplicates CPU resources and depends on the local Node runtime. Do not ship this as a finished packaging solution.

Tracks are preserved, not visually redesigned: internal walking/corpse screenshots still show angular close-up edges. Missing snow effects and the remaining geometry/shading differences listed in NATIVE_SNOW_G075.md remain outstanding. This work establishes that original-code deposition can keep up without reducing snow resolution or dropping elapsed snowfall.
