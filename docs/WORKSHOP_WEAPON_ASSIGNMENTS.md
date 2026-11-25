# Weapon animation assignments

Local update, 2026-11-23.

MOB Workshop > Model & animations > Animation assignments keeps base Idle and Move at the top. Open a weapon-type group to find its Idle, Move and Attack assignments. Each weapon Idle/Move falls back only to base Idle/Move; missing base motion shows the bind pose. Missing attacks retain the existing 1H Swing fallback. Bare Handed also has its own optional Idle/Move.

Two-Handed Spear and Polearm replace 2H Stab in Workshop. Cross Bow remains the stable direct-fire profile. Spear 1.0 and trident use Two-Handed Spear; Voulge-Guisarme 1.0 uses Polearm. Legacy Studio pose libraries retain their old profile ID and supply inherited pose captures for the new profiles.

On project/package validation, old Armed Idle and Armed Move assignments are copied independently into weapon-specific slots without replacing explicit new assignments. Bare Handed is excluded from that migration. Old 2H Stab is copied into Spear and Polearm, preserving explicit assignments. Legacy keys are then removed. Save the draft to retain this layout. Animation clips and ranges are not duplicated or rebaked.

Combat selects locomotion using equipped inventory, including shield/dual weapon context and tree pickup/disarm. Weapon movement loops and receives the same root-travel removal and ground alignment as base Move. Combat idles retain the existing frozen-frame cache behavior; Workshop can preview animated idles.

Validation: test-mob-workshop, test-workshop-armed-locomotion, test-workshop-import, test-workshop-animation-context, test-workshop-grounding, test-workshop-combat-contract and test-action-profiles. Browser smoke covers menu groups, assignment/removal, fallback and absence of page errors. Final motion aesthetics remain user visual QA. Local only.
