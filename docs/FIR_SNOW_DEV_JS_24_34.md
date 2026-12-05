# DEV-JS-24.34: restored firs and selectable snow

Local review build, December 4, 2026. Parent: approved-looking DEV-JS-24.33 tree-snow refinements. DEV-JS-24.32 remains the user-designated main candidate; its package and the 24.33 package are preserved. No remote push.

Ten of the existing forty forest sites now use the five original SpeedTree fir variants (two of each); thirty retain the maples. Site coordinates, yaw and collision cells are unchanged. The importer preserves authored proportions and 4,268 / 2,950 / 3,024 / 3,366 / 3,808 source triangles. Only runtime units and the established foliage tint are adapted. Original assets are unchanged.

Both existing Fearing and Hinks/Museth selectors apply to the mixed forest, with shared incident snowfall history and separate retained-volume calibration. Fir foliage support samples the original alpha artwork: transparent card pixels contribute no support. Hinks/Museth receives finite, grid-scale needle-cluster support slabs, an explicit rendering adaptation for non-solid foliage cards, not a physically resolved needle simulation. Maple snow resources are unchanged.

Firs remain evergreen in every season. Winter shelter now includes the fir crowns; bare maples remain unsheltered. ObjectSnow geometry is excluded from canopy bounds. This feeds the existing accumulation-history mechanism, not a visual hidden-snow mask.

Visual inspection: fir snow currently reads as light needle dusting at gameplay zoom. Neither method yet produces broad, thick bough pillows. This is a fir integration for user comparison, not a claim of final snow appearance.

## Checks

- Five source variants: original triangle counts, both transparent and covered alpha samples, nonzero meshes at all five snow depths, monotonic retained mass and incident-volume bounds passed.
- Native integration: 40 snow records, 10 firs / 5 variants; both selectors preserve history; winter shelters 10, hiding one fir gives 9, restoring gives 10; summer shelter count 40 and 10 evergreen snow meshes; clear and seasonal rebind passed.
- Sustained 300% snowfall: 0.30007 inches in approximately 10 seconds; all workers drained.
- Surface reconstruction and volume solver fixtures passed.
- Ground baseline: rate, coverage, shelter history, 4,200 persistent tracks, refill, saturation, water history, melt and clear passed.
- Movement: 64 distinct deterministic routes, endpoints, obstacle sweep and bounds passed.
- RTX 3070, 1280x720, widest camera size 80: median frame time hidden / Fearing / Hinks = 40.805 / 41.030 / 42.030 ms. Size 30: 39.812 / 39.912 / 40.314 ms. Cold depth command 52.6 ms, first method switch 43.6 ms. Measurements are whole-frame timings, not isolated GPU timings.
- Exported executable: ordinary baseline selection, gauge, both methods and two scene transitions passed; workers started 2, stopped 2, active 0.
- Package comparison against 24.33: no removed resources, 27 ground/movement resources and 105 maple-snow resources byte-identical. Expected changes are mixed forest catalog, object snow key handling, evergreen shelter integration and version metadata.

Review executable: C:/Users/james/Tools/GodotJS-development/dist-24.34/AdventureParty.exe
Logs: .local/fir-*.log and .local/fir-package-audit.json.

## Reproduction

Run node scripts/build-godot-firs.mjs, then OBJECT_SNOW_KIND=fir node scripts/build-object-snow.mjs with OBJECT_SNOW_OUTPUT pointing to an isolated staging folder. Bake all 50 completed binaries with object_snow_bake.gd; copy only fir-* resources and reports into generated/object-snow. Prepare using scripts/run-godot.mjs; do not edit the generated battlefield or regenerate approved maples. Test fir_snow_test.gd, object_snow_performance_test.gd, snow_baseline_test.gd and walk_variation_test.gd. Package into a new revision directory.
