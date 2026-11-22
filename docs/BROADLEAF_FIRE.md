# Approved broadleaf fire integration — 20 November 2026

The local effects-lab broadleaf treatment now renders through combat-fir-trees.mjs.
Existing ignition, two-round burn duration, burn-out, light, sound, snow heat and
shared combat scheduling remain authoritative. Visual embers do not spread fire.

Standing broadleaf seasonal models use Ground Fire 02 with independently phased,
camera-facing cards, tapered base pivots on outer wood vertices and whole-card
bounds fitting. No trunk/base emitters. Smoke rises and follows weather wind.
Embers originate throughout the crown, vary by lifecycle, fall with flutter and
slight wind drift. Firs and falling-tree fallback retain the previous renderer.

The 96-frame atlas is shared; no MP4 decoder or independent animation loop runs.
Geometry is prepared per seasonal model and reused between tree draws. Existing
per-fire particle budgets proportionally limit cards, smoke and embers. Particle
materials/geometry/textures dispose with the tree renderer. Fire bounds include
the smoke envelope. No GPU performance improvement is claimed.

Source: purchased Superhive Fire Pack, Fire_On_The_Planes/Ground_Fire_02.mp4.
Derived in the local lab: 96 frames at 24 fps, crop [312,344,3336,1676],
8×12 atlas (1536×3072), 0.25-second loop blend. Original archives remain in the
user's Downloads; only the runtime atlas/metadata are installed here.
Smoke atlas is procedural. Keep local; no publication requested.

Validation: 206/206 existing combat regressions passed. Real production tree
renderer exercised all six broadleaf specimens at six angles without shader
errors; full-game visual QA remains with the user. Reproduction browser harness:
scripts/check-broadleaf-fire.cjs (PLAYWRIGHT_MODULE points to installed Playwright).

Full battle startup check timed out at 120 seconds during unit-model preparation. The independent fixture imports and renders the actual combat tree module (36 specimen/view combinations), not the effects-lab implementation. No user game session was restarted.
