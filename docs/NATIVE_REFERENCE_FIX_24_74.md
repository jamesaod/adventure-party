# DEV-JS-24.74 — visible original reference mesh

The reference prop was marked visible but its metre-based geometry inherited the character skeleton's centimetre-scale import transform. It rendered approximately two orders of magnitude too small. The final attachment retains the animated hand position and orientation, but normalizes the basis and applies the engine's authored-metres-to-world conversion exactly once. Original mesh-local conversion transforms are preserved.

Kevin's exported prop has no source material. A neutral blue-gray, rough shaded material makes the original geometry legible in reference-only and overlapping modes.

The fitting test now checks actual world-space mesh dimensions and captures reference-only and overlapping screenshots for both the Orc Warrior and Wood Elf Archer. Saved equipment fits are unchanged by the comparison.
Validation: packaged DEV-JS-24.74 fitting suite PASS, exit 0, empty stderr; reference-only and overlapping captures visually checked for Orc Warrior and Wood Elf Archer. Export and staged whitespace checks passed.
