# Character Creator · FemaleBody 1.0

Main development package, 27 December 2026. The global development revision is unchanged. Hover the Stature readout on the female Body page to see the body revision. There is no separate preview flag.

## Controls

Each slider resets independently. Reset body returns the active body to neutral. Eight presets set starting proportions while retaining Overall Height.

| Group | Controls |
|---|---|
| Proportions | Overall Height, Leg Length, Torso Length, Hip Length |
| Chest | Bust, Bust Width, Breast Lift, Rib Cage Width |
| Arms and hands | Shoulder Width, Upper Arm Thickness, Forearm Thickness, Wrist Thickness, Hand Size |
| Waist and hips | Waist Width, Abdomen Scale, Hip Width, Glute Scale, Glute Height |
| Legs and feet | Thigh Width, Calf Size, Ankle Thickness, Foot Size |

Bust, Bust Width, Abdomen Scale, Glute Scale and Glute Height run from 0 to 100. Other controls run from −100 to +100. Bust Width is independent. Setting it equal to Bust follows the rounded progression. The lift affects the whole shape. Calf rounding eases in above zero. Overall Height spans 90–110% of neutral. Leg and torso length add about ±72 and ±44 mm at the reference height and remain independent of each other. Hip Length retains its internal height compensation. Stature is estimated from the fitted skull and the neutral foot plane. It excludes hairstyles and boots.

## Existing characters

The female settings live in zones[0] with morph_version 1. The character profile envelope and male zones[1] are unchanged. Reading older saves maps the old build, frame and composition settings into local proportions and splits the Leg / torso setting into two controls. The old Neck and Arm length controls have no direct replacements. Old heights outside the new range and negative values for positive-only controls are clamped. The old body silhouette cannot be reproduced exactly. Opening the creator does not rewrite a save. The integration test writes its own FemaleMorphTest.json.

## Runtime and source

- [Morph calculations](../native/godot/creator/female_body.gd) read FemaleBody.bin. The data contains 21,682 indexed positions, 42,594 triangles and 81 displacement fields. Separate base pieces share matching positions at their joins. Bind coordinates use metres before actor scaling. Pose offsets for the joints and corresponding inverse bind adjustments keep the mesh and skeleton together. The original toe and knee motion targets were transferred with barycentric weights.
- [Blender exporter](../scripts/build_female_body.py) consumes the local HoneyWidth study including series_model.py, calf_round.py and its source data. Run Blender 5.1 with -b --factory-startup --python-exit-code 1 -P scripts/build_female_body.py -- followed by the absolute HoneyWidth directory. The result is written there for review. The shipped file was regenerated and matched SHA-256 2075DA7F1D5778A5328DAF1DA43CF05B9F8324E88005523F7A73D530F2D5ACC4.
- Runtime clothing samples the fitted displacement using a 25 mm bind-space lattice. Material slots, motion shapes and original source meshes are retained. Kestrel and mail use undeformed topology for cut lines. The Sylvan collar and clasp follow the fitted tunic. Bodies and garments share the same skeleton changes in assembly.

## Review evidence

[Packaged creator](C:/Users/james/.codex/visualizations/2026/12/15/01a27b62-94c3-78a2-b2d3-90fd894c1026/HoneyWidth/live_honey_ui.png) · [Profile](C:/Users/james/.codex/visualizations/2026/12/15/01a27b62-94c3-78a2-b2d3-90fd894c1026/HoneyWidth/live_side_viewport.png) · [Rear](C:/Users/james/.codex/visualizations/2026/12/15/01a27b62-94c3-78a2-b2d3-90fd894c1026/HoneyWidth/live_back_viewport.png) · [Sylvan](C:/Users/james/.codex/visualizations/2026/12/15/01a27b62-94c3-78a2-b2d3-90fd894c1026/HoneyWidth/live_uniform_viewport.png) · [Scale mail](C:/Users/james/.codex/visualizations/2026/12/15/01a27b62-94c3-78a2-b2d3-90fd894c1026/HoneyWidth/live_armor_viewport.png)

Reopened James’s 80ba824a and 32243cc9 side views and 222ac4dd rear view. Those showed a sharp rear peak and heavy faceted shadows at the back of the legs. The fitted body uses the corrected glute contour and rounded calf data. The rear view shows a smoother transition into the thigh. The 14e74fc8, 924fe0ac, d1872fd0 and 3a6c3b3c chest and strap references identified the outside notch and fold at the neckline. Honey’s raised, rounded shape and fitted straps remain visible in the engine. The game uses the chosen dark jersey dye, live lighting and an animated stance. These differ from the original blue reference and static study. The source crops do not specify calf or foot dimensions.

The packaged PCK ran through the pinned Godot 4.7.2 engine. [Creator test](../scripts/check_female_morphs.gd) checked every control endpoint, preset selection, disk round trip, legacy migration, male switching, neutral reset, weights and animation samples. Sampled Base, Sylvan, Leather, Kestrel, both chainmail sets, Ashscale and Scale Mail. Character assembly and shared finishes passed, including 12 faces and 37 cuts. Refit time varied with the changed region, reaching about 73 ms in the base endpoint test. Dense outfits can take longer.

These are sampled motion and visual checks. Extreme combinations can stretch trim and armor and may clip. The tests do not establish clearance over complete animation cycles, weapon grip through every hand setting or live battlefield parity.
