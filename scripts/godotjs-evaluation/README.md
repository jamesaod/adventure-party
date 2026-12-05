# GodotJS snow transport evaluation JS-EVAL-02

Isolated benchmarks; not a game migration or visual acceptance test. Uses the original snow-coat module through a CommonJS build with no algorithm edits. All modes use a 4096-square field and Vulkan Mobile, capped at120FPS.

- lab:120seconds, full RGBA upload, synthetic action events.
- sparse:120seconds, original sparse GPU patch implementation without the unrelated track-bank pass, synthetic mouse clicks on a Button.
- controls:60seconds, sparse uploads, mouse-driven HSlider and Button, fixed250ms job cadence, explicit cleanup.

Use the separate GodotJS4.6.1 editor, never the working game project. Build sustained.mjs with esbuild --bundle --platform=neutral --format=cjs --outfile=<isolated project>/sustained.js; copy the other mode files there. The mjs fixture must remain resolvable against the original repository for the build and Node verifier. Run with --rendering-method mobile --max-fps120 and a log file named sustained-results.log (separate the flag/value with a space). verify.mjs <project directory> replays the recorded workload in Node and compares every output byte.

The local executed fixtures and logs are under C:/Users/james/Tools/GodotJS-evaluation. A source-module absolute path is retained in those local copies for reproducibility. These repository copies use relative imports. No production launch path changed.

Limitations: eligibility is uniform; no battlefield drawing, moving units, snowflake rendering, water masks, real track/corpse stamping, or complete three-coat visual validation. Alpha uses a transport sentinel. Frame timing measures this diagnostic, not the game.
