# DEV-JS-24.39 — weapon-driven blood particles

The user rejected the 24.38 procedural splash. Its active fan/ribbon is removed. Discrete lit droplets now emit briefly, travel independently and fall under gravity. No persistent stains.

Melee samples the selected saved attack clip at 49 times, comparing distal vertices of the visible held weapon against posed torso/head/upper-arm bone proxies. The closest moving sample supplies impact time, wound anchor and weapon tangent. This is bounded contact estimation, not triangle-level collision. Combat rules still decide damage and misses. Missing weapon trajectories retain fallback timing without inventing a victim-facing spray.

Ordinary, guard and leaving-reach attacks use these contacts. Leaving attacks resolve in individual contact-time order. Bow release timing and arrow direction remain unchanged. Wounds stay in bone space; newly emitted drops follow a falling body until release, then keep independent trajectories. Capacity evicts only the oldest burst.

Samples cache per actor/equipment/assignment (eight entries). World-dependent articulated flails resample. Saved-orc measurement: approximately 25 ms cold and 0.5 ms warm. No sustained-battle FPS claim. Snow, movement, tree accumulation, Workshop data and environment lighting policy are unchanged.

## Validation

- combat_blood_test passed: wound origin, arrow cone, fall attachment, translation, airborne independence, visibility, expiry.
- weapon_particles_test passed in development: actual saved animation, clock/pose restoration, rotated-world direction invariance, cached equivalence, actual melee damage and daylight/moonlight particle captures.
- Old attack_budget_test failed its hard-coded attack slot assertion. A temporary compatibility adjustment reached its final turn-advancement assertion and failed; fixture was restored unchanged.
- Old guard_test failed at choose_guard before presentation; leaving_reach_test failed at its hard-coded camera-size assertion before presentation. Neither is counted as passing reaction presentation QA.
- Pinned-toolchain verification passed.
- Standalone export reached packaging, but copying Workshop assets failed with ENOSPC. The incomplete new dist-24.39 directory was removed; all previous builds remain. No packaged smoke result or executable delivery is claimed.

Use the repository's Launch Adventure Party.cmd to run the changed source. User visual acceptance remains pending. Daylight droplets are visible in real combat captures; moonlight makes them dark with the environment. This remains a reviewable particle prototype.

Final lighting fixture passed: blood noon/night difference 3529.9/341.3, with snow lighting/local-mask and particle-pool expiry checks also passing. These isolated lighting checks are not a battle performance benchmark. Final real-melee fixture explicitly rejects ranged events and passed.
