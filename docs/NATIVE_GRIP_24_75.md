# DEV-JS-24.75 — anatomical grip presets

The CC5 finger joints do not share identical local axes, particularly the middle finger. Applying the old uniform local-Z curl twists those joints. Anatomical mode builds the palm normal and each phalanx bend axis from the bind geometry, then expresses that axis in each joint's local rotation frame. Presets select anatomical mode; explicit X/Y/Z controls remain for saved/manual authoring. The browser and native baking paths use the same shared calculation.

The native live-pose RPC now receives bind transforms instead of a positionless skeleton. Quaternion differences are normalized so unchanged bones do not receive numerical corrections. Shaft and tight grips affect exactly the fifteen right-finger joints. Preset changes are one undo transaction, and the preset selector displays the selected preset rather than resetting its label to Authored.

Existing saved explicit-axis values are not silently changed. Reselect a grip preset to use anatomical bending. This corrects joint bending, not automatic collision fitting around arbitrary weapon dimensions.

Validation: original hand restoration and clip tests pass; new real-asset tests compare live and baked anatomical shaft/tight grips on Orc Warrior and Wood Elf Archer at repeated animation times. Close-up native captures inspected. Runtime revision R238C509.
Packaged UI validation: actual Grip dropdown selections passed for both units and both presets; exactly 15 finger deltas, exit 0, empty stderr. Final close-up captures inspected. Runtime manifest check and staged whitespace check passed.
