# Idle playback and action transitions

Combat actors play their assigned idle animations instead of forcibly sampling
frame zero. Explicit authored pose assignments remain static. Workshop playback
is unchanged.

The action blend captures the outgoing displayed skeleton pose and blends it
into the live incoming pose: 100 ms for attacks/other actions, 160 ms for movement,
and 200 ms for idle. This snapshot-to-live approach evaluates only one animation
per frame. It does not advance the outgoing clip or implement foot-lock IK.
Interrupted transitions capture the currently blended pose, avoiding a snap back.
Unblended incoming bone poses are restored before sampling to prevent feedback
on tracks omitted by an animation.

The existing action clock, walk phase, attack windup and projectile release
remain authoritative. Blend elapsed time advances with normal unpaused actor
processing, not sample calls. The turn-leg layer applies afterward and keeps its
upper-body isolation. Death and death-support preparation bypass crossfades.
The shared actor implementation applies to all unit rigs.

Validation: --action-blend-test checks all native catalog actors for animated
idle, entry continuity, midpoint progression, completion, interruptions, repeated
sampling stability and actor-root/clock preservation. --turn-legs-test passes
26 action cases. combat_timing_test passes attack fixtures, 384 ranged cases,
melee rules and native movement cadence (665 ms observed for a 650 ms step).
Visual transition feel and foot sliding remain user QA.
