DIRT TRAIL EXPERIMENT - 2026-12-10
Test rig only. No main game or Proton changes.

Open Meshy Dirt Trails.lnk opens the retained stream test map with a 3-foot 4-inch trail
across its ramp and plateau. Choose Trail: click path, click hexes, then Finish.
Esc/Cancel discards the draft and exits placement; Undo/Redo edits draft points.
After Finish, normal Undo/Redo removes/restores placements. Multiple trails join.
Width uses feet/inches (1 to 20 feet); Apply width edits the most recent trail.
Clear trails is undoable. JSON maps store optional trails; old maps still load.

Trails shade existing grass-tagged ground/ramp surfaces. No terrain subdivision,
excavation, lighting change, rock repaint, or stream-bank material change.
Coverage is rasterized in a background worker; height detail is evaluated in the
shader. Grass and dirt heights select an opaque narrow fringe, with guaranteed
pure endpoints and derivative antialiasing. Grass roots use the same height rule.
No general grass density fade. No extra POM raymarching.

Both map sets repeat every 10 feet (1.5 world units), matching the grass 2x repeat.
Grass UVs retain existing slope correction. Dirt has albedo/normal/height/AO;
no roughness map was supplied, so dirt roughness is explicitly 0.95. AO strength
is 0.35. Scalar and normal maps use linear data; only albedo uses source_color.
All supplied PNGs were copied unchanged from H:/Downloads.

Path centerlines that leave the board, cross stream banks or jump cliffs are
rejected. This is not a bridge/ford tool. Stream banks keep their own material,
even where a wide trail edge reaches them. Rounded trail ends use coverage.
There is a limit of 32 paths and 64 control points per path. Coverage resolution
scales with board size (512-2048); a 64x64 map has less edge-position precision.
Height-selected fringe is surface appearance, not new overhanging geometry.

Validation and retained comparisons: reference/trail-validation-final.log,
trail-before.png, trail-after.png, trail-fringe-detail.png, trail-fringe-grass.png.

EDGE VARIATION PASS
Stable world-space noise supplies broad clump-scale edge displacement and smaller
breaks. A wider height-selection band strengthens vegetation intrusions; the
same height blend drives grass-root exclusion. The clear center is protected.
The nominal width remains 3 ft 4 in. Source textures and stream materials remain
unchanged. Prior smooth-edge captures are retained with -smooth-baseline suffix.

FINISH TRAIL / DRY BANK FIX
Dry stream-bank ground is now allowed. The trail material replaces only its
vegetation share and fades out as the existing wet-mud coverage takes over.
Submerged ground and water are excluded. Feedback appears beside Finish trail.
The full lower-ramp route is retained in the demo fixture and regression test.
