# Rock Path Lab 08 - curved ramps and navigation

Standalone test, not integrated into combat. Original column geometry remains the source for exposed rocky walls. Path cells assemble unscaled copies, union them, and intersect with one continuous curved height field. Cut surfaces receive grass. Smooth height/normals through bends and flat endpoint landings; total rise is exactly one elevation (1 metre), not one per hex. Boolean cuts split triangles but do not reconstruct the exposed rock shape. Geometry/collision are cached after edits; no boolean work while tracing or navigating.

## Controls
- Select Draw ramp path. Left-click or left-drag through neighboring hexes, from the low end to the high end.
- Enter or Build commits. Backspace/Back removes the last point. Escape/Cancel abandons the draft.
- Paths support 2-24 hexes. No revisits, loops, or contact with nonconsecutive cells; leave space between separate sections.
- Right-drag pans, middle-drag orbits, wheel zooms around the cursor. WASD also pans.
- Left-click places columns or straight ramps with those brushes. R rotates a straight ramp 60 degrees; the direction dropdown also works. Drawn ramps follow their traced direction.
- Eraser brush + left-click, or Delete over terrain, removes a piece. Ctrl+Z undoes terrain edits.
- Shadows remain enabled and toggleable. Grass and crevice controls remain available.
- Save/load uses v4 with ordered path cells. Existing v3 straight layouts remain readable.

## Validation
Exported path test passed: endpoint elevations, sampled curved surface, cache, save/load, draft/back/cancel, actual mouse tracing + Enter commit, right-click non-erasure, cursor-anchored zoom, pan and orbit. Placement/shadow tests and nine straight/raised/rotated geometry fixtures passed in the editor runtime. Independent Blender BVH proof on the exported curved fixture: 14,432 exposed rock triangles, zero centroid mismatches over 0.1mm against assembled original surfaces; maximum error 0.0823mm. Final render inspected. Visual quality remains subject to user QA.

Executable: C:/Users/james/Tools/GodotJS-development/dist-rock-path-lab-08/RockColumnLab.exe
Prior build/source retained as Lab07 / straight_lab_07.gd. Production revision unchanged.

---
# Original Rock Lab 07 - placement and shadows

Left/right clicks now ray-pick from that event's position, instead of using a previous-frame hover. Switching to the column/platform brush enforces minimum level1; ramps still allow starting level0. This prevents the default ramp height from silently making column placement a no-op. UI clicks remain consumed by the menu.

Terrain shadows checkbox defaults ON. The prior light flag was already enabled; the sun direction is now adjusted to cast clearly visible foreground shadows, with lower bias and a bounded60m shadow range. The grass checkbox now correctly forwards its value to the cut-cap material. Original rock geometry/cutters are unchanged.

Exported checks: actual Input.parse_input_event mouse dispatch places a column and a ramp, removes a ramp, ignores menu clicks, and places correctly after resize from1280x800 to1440x900. Tests convert synthetic events to window coordinates before dispatch and choose unobstructed visible ground. Shadow on/off captures differ; visible cast shadow inspected. Nine original-rock geometry/cache/save tests also pass. No production combat changes.

Build: C:/Users/james/Tools/GodotJS-development/dist-original-rock-lab-07/RockColumnLab.exe

---
# Original Rock Lab 06

Restarted from column.glb, the original FBX runtime conversion used in the first accepted rig. No sampled wall profiles, height-map relief or procedural replacement sides are used. Original side vertices are translated into overlapping columns/courses; no side stretching or deformation. The earlier importer normalizes source height to1m, as in Lab01. Native FBX remains untouched.

Choose ramp length3/4/5/6 and starting elevation. Every ramp rises exactly1m. Original columns are unioned, intersected with the slope half-space and capped in grass. Platforms use the same columns with a horizontal cut. Receiving platform overlap is trimmed by the incoming plane to remove lips. Exposed original rock surfaces keep granite and their UV crevice bake; buried faces disappear. Taller terrain stacks overlapping original courses at0.85m stride. No reconstruction of the sculpt.

Cut caps use exact analytical plane normals. Diagnostic flat-color captures established that the jagged black patches were lighting artifacts, not open holes; analytical normals remove thin-triangle lighting errors while leaving rock geometry intact. Grass/world texture mapping, crevice slider, full-footprint placement, six orientations, undo and v3 save/load remain available.

Boolean operations occur only on edits; finished meshes/collision are cached. Complex edits can pause briefly (example cold bake about0.8s on this machine); this is not per-frame work. No combat integration or elevation pathfinding changes. Prior builds and source experiments preserved.

Validation: pinned engine; exported explicit tests for all four lengths and five additional rotated raised layouts, endpoints/upper joins/cache/save-load; inspected final render. Independent Blender BVH test checks every exposed rock triangle centroid in the exported four-hex fixture against the assembled original surfaces:18,331 triangles, zero mismatches above0.1mm, maximum error0.0932mm. This checks exposed surface preservation, not byte-identical topology: boolean cuts necessarily split intersected triangles. The original source assets remain unchanged.

Executable: C:/Users/james/Tools/GodotJS-development/dist-original-rock-lab-06/RockColumnLab.exe
Launch alongside its PCK. Scripts: original_rock_terrain.gd and scripts/check-original-rock-surfaces.py. Validation log and surface-proof.json included.
