# DEV-JS-24.73 — fitting controls

Equipment Fitting now provides Rotate / Move / None buttons, local/world handles, axis and screen rotation rings, free rotation, axis/plane/free translation, and the existing 5-degree / 0.005 translation snap. Undo and Redo cover fit transforms, size, arrow bundle settings, and automatic reference fitting. Escape cancels an active drag. Starting a new fit edit clears redo.

The preview renders at twice its panel dimensions with 4x MSAA. Middle-button dragging pans the preview without editing the fit.

Show Reference Item cycles Equipped, Kevin's original prop, and Both overlapping. Original source FBX files and converted GLB files are preserved under assets/models/kevin-reference with source archive and SHA provenance. The reference follows the animated hand frame and does not modify the draft or fit. An axe uses Kevin's original one-hand Warhammer prop and is labeled accordingly; no original axe prop was present. Unmapped props report that no reference is available.

Validation: source fitting behavior suite passed on Orc Warrior and Wood Elf Archer, including full-resolution preview, ring drag, undo/redo, pan, None mode, reference-only/overlap/equipped modes, unchanged draft during comparison, original reference fitting, per-item fit persistence, off-hand binding, save/reopen, hand editor, and panel lifecycle. Export completed without errors. Packaged suite result is recorded in the handoff.

Runtime source graph remains R238C508. This change does not intentionally alter combat, terrain, snow, or saved unit defaults.
`nPackaged validation: dist-24.73 reported GRAPH_FITTING_RESULT PASS; stderr was empty. Source runtime verification and staged whitespace checks also passed.
