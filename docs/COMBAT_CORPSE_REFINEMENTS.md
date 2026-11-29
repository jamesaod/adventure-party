# Corpse refinements — R238C465

Water intersection: the existing unit material uses signed water depth to blend a half-display-pixel line with analytic pixel coverage. It uses the water fringe RGB (.48,.53,.50), applies only to dead actors, and adjusts for offscreen target resolution. No extra render pass or triangle intersection calculation is introduced. Settled corpse images retain the result; existing view, pose and water-state invalidation remains necessary for correctness.

Submerged-body fading starts at 20% water opacity rather than zero, then follows the existing exponential depth fade. The surface transition is antialiased; dry geometry remains opaque.

Flails: each authored death assignment prepares one release pose at 20% of its clip and one flat ground pose. Playback detaches the weapon visually and interpolates to rest by 80%; pose-only death assignments use the final rest pose. The handle, chain and head remain in the corpse model and its existing image cache, with no ongoing physics. Shared-rig reuse explicitly restores the original hand attachment before living or other actors sample. Inventory/gameplay ownership is unchanged.

Tests cover flat handle, ground clearance, deterministic sampling, hand independence, shared-rig restoration, antialiased pixel coverage, material reset and initial opacity. Headless Chrome verified actual shader pixels (dry alpha 255, submerged sample 150), real published Orc loading with a flail, death detachment and living restoration, with no shader/runtime errors. Visual acceptance remains with James.
