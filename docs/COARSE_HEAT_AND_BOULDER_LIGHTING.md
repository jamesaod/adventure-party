# Coarse continuous heat and boulder night lighting — 20 November 2026

Continuous ground heat uses a one-second per-hex clock and processes at most one
due hex per presentation frame. Overlapping heat rates combine per hex. Delayed
updates cap their elapsed contribution at two seconds to avoid catch-up bursts.
One-off spell melts remain immediate. No snowfall/snow-free ground means no
ground coat traversal, melt geometry upload or GPU melt pass; corpse snow still
receives the small coarse melt update. Heat gameplay lifetime remains unchanged.
The existing texture/depth representation remains authoritative when snow exists.

Validation: real WebGL snow module, seven heated hexes over 120 simulated 30-Hz
frames: dry ground 0 melt passes; filled ground 28 total, maximum 1 per frame.
This is a work-count check, not a measured end-to-end FPS claim.
207 combat regressions passed, including coarse cadence, overlap, expiry/reset.

Boulder renderer now follows solar direction, daylight, sky ambient/color and the
current hex's ambient level, replacing fixed daytime hemisphere/sun lights.
Rendered noon versus midnight mean opaque RGB: 84.66 versus 1.51.
User visual/performance QA remains pending. Local only.
