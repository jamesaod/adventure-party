STREAM EDITOR — TEST RIG ONLY

Approved visual baseline (user approved 2026-12-10):
reference/stream-approved-baseline.png
reference/stream-approved-baseline-map.json
The full path is row 2: (-7,2), (-3,2), (-1,2), (2,2), (4,2).
Original textures, original combat lighting. No Proton backup or main-game edits.

Editing:
Choose Stream, click downstream hexes, then Finish. Width and excavation depth use
feet and inches. Apply width / depth changes an existing stream. Ctrl+Z/Redo edit
draft points; Escape or Cancel exits placement. Clear removes the placed stream.
Completed changes support Undo and Save/Load. One path, up to 64 points.

Units:
10 feet = 1.5 rendered world units. UI conversion uses .15 world units per foot.
Existing map numeric data is preserved exactly; opening a map does not rescale it.
Depth is excavation below ground, not water-column depth. Water level also affects
visible depth. Shading converts world depth to the combat author's optical scale.

Repairs:
- Low ramp edges have a smooth bank support transition; excavated low grass/cut
  caps are masked so they do not form hanging shelves. Source top vertices stay fixed.
- Original rock feet extend down and authored lower rocks support overhangs.
- Low rock face footprints mask water; nearby recesses meet the bank. Local wall
  following shifts the channel as a whole instead of pinching it against the wall.
- Bank variation uses the original three combat harmonics at the correct scale.
  Bend-dependent shelf spikes are disabled for wall-following paths.
- Final shoreline distances are rebuilt AFTER terrain/rock adjustments.
- The Original grass and soil resources, wet-soil response and depth absorption
  are shared with the combat materials. Shallow surface opacity has a .35 floor
  so a thin water column retains its surface appearance. Palette unchanged.
- The added broad sinusoidal shiny bands are removed. Source foam and click
  impulses remain. No actors, so actor splashes/sediment are not simulated here.
- Full normal grass density continues to fully muddy soil. No probability fade.
  Grass roots are rejected in water, including at map exits, and follow dry banks.
- Channel data stays continuous at map exits; boundary triangles are clipped to
  hex polygons. Background masking respects the board shape.

Architecture:
streams/editor-stream-field.mjs adapts the preserved combat-stream-field.mjs.
256-square field, worker-built bed, exact boundary clipping, shader water surface.
Node runs locally via node_path.txt only during generation; exports do not need it.
Original source: C:/Users/james/Documents/Codex/2026-10-26/continue-development-of-adventure-party-using/work/repo

Validation entry points:
tests/stream_full_path.gd — geometry preservation, textures, grass roots, depth,
Undo, Clear, and retained close-ups on the approved path.
tests/stream_wide_shallow_visual.gd — wide shallow stream and boundary coverage.
tests/stream_units_and_bank.gd — imperial round trips and ramp-edge continuity.
tests/stream_input.gd — Undo/Redo, Escape, Cancel and pending-build cancellation.
tests/stream_route.mjs — wall contact and width preservation.
tests/stream_rock_boundary.mjs — solid rock exclusion and recess contact.
tests/combat_lighting.gd — 185 unchanged lighting/environment properties.

Limits: local wall following, not global pathfinding. Level/downhill connected
routes only; cliff jumps need waterfalls and are rejected. Terrain edits rebake.
