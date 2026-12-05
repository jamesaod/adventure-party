# Manual input during automated turns — 20 November 2026

Quick mode retains player controller ownership so AI can reuse player actions.
Manual input must therefore use combatManualTurnActive, not merely
activePlayerControlledUnit. The existing manual-turn predicate also rejects
friendly NPC turns, wrong active IDs, ended combat and the Quick runner.

Canvas movement/aim clicks, keyboard commands and manual action buttons now use
that gate. Click-route and held-key movement recheck at each step, preventing
continued input after automation/control takeover. Quick cancellation, camera,
inspection and prebattle Start behavior remain available. AI action primitives
are unchanged.

Tests cover manual click success, queued/running Quick, friendly NPCs, wrong-turn
actors, direct movement calls, keyboard commands, toolbar capture and manual
restoration. Existing continuous-walk fixture now loads the real manual-turn
predicate. Local only; user visual QA pending.
