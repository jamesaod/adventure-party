# Combat camera restoration — JS-EVAL-11

Source: js/adventure-party.js updateComputerCameraFollow, frameRangedAction,
restoreRangedCameraForTurn, focusRangedAttacker, focusDamagedTargetIfOffscreen,
focusRangedMissTarget; combat-movement.js movement focus calls.

- Ranged framing defaults ON; live HUD toggle persists for this app session.
- 700 ms quintic easing fits attacker and target, never zooming in for the shot.
  Repeated shots already in frame skip the delay. Framing precedes authored windup.
- Prior zoom is retained for the shooting actor, then restored over 450 ms when
  the active actor changes. Hidden actors do not pull camera focus.
- Automated/Quick movement uses the original velocity-aware exponential follow
  integration (rate 12, dt capped at 0.1 seconds). Manual movement recenters at
  the edge rather than continuously tracking the unit.
- Disabled framing focuses the attacker, then offscreen hits or misses at impact.
- Wheel, pan and rotation cancel framing and discard automatic zoom restoration;
  toggling framing cancels the current transition while retaining turn restoration.

Godot adaptation: use orthographic camera axes and viewport aspect ratio rather
than browser canvas hex projection. Source padding ratios 2, 2.8 and 0.65 use the
native 1.5-world-unit hex width. The four-hex edge margin is projected into pixels
and capped at 45% per axis at extreme close zoom. No gameplay rules or damage,
release, flight, recovery, or hold timing changed.

Validation: editor and packaged release camera fixtures pass rotated-view fit,
repeat-shot no-op, next-actor zoom restore, live toggle, manual cancellation,
source follow equation and hidden-actor handling. Combat timing, 36 projectile
fixtures plus actual native flight, and Quick Command/Escape regression pass.
An initial regression invocation accidentally enabled the independent --flow-test
harness; those runs are excluded. An early fixture quit during worker teardown;
evaluation fixtures now use EvaluationShutdown and the timing rerun is clean.
Visual review remains with the user. Production deployment has not switched;
use the separate GodotJS evaluation executable, revision JS-EVAL-11.
