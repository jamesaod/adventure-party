# Corpse refinements — R238C466

Supersedes the R238C465 half-pixel/20% treatment and detached flail.

The corpse waterline is one display pixel, antialiased with analytic coverage in the existing body shader. It uses the water fringe RGB (.48,.53,.50) and adjusts for target resolution. Submerged-body water opacity starts at 40%, deepening with the existing exponential fade. Dry surfaces remain unchanged. Settled corpse images retain the result, with existing view/water/pose invalidation. No extra render pass or intersection scan.

The flail handle stays attached to the hand throughout death. Between 45% and 95% of the death clip, the ball blends from the baked motion toward a gravity-resting position constrained by the ground, body and chain length. A high handle lets the ball hang downward; a low one lets it rest. Slack chain geometry sags toward the ground rather than remaining a straight rod. Only the 480 chain vertices change during death sampling; the final geometry is captured with the corpse. No persistent physics loop or delayed corpse lifecycle is added. The original straight chain geometry is restored before living/shared-rig sampling.

Validation: 264/264 combat regressions. Tests cover attached handle, downward ball settling, slack deformation, deterministic sampling and living restoration. Headless Chrome verified actual water alpha (dry 255, submerged sample 112), production Orc attached-handle death sampling and restoration without shader/runtime errors. Visual acceptance remains with James.

## R238C467: neutral dark waterline

Replaces the fringe-colored line with 50% RGB darkening at full line coverage, after tone mapping/output conversion. Partial edge coverage scales the darkening for antialiasing. Width remains one display pixel; 40% initial submersion and retained corpse caching remain unchanged.

## R238C468: cached flail API compatibility

Refreshes the equipment-to-flail module version and gives the combat flail preparer a versioned direct visual import. If an older loaded equipment module supplies a visual missing restoreChain/showFlexible, rebuild only that visual on the existing fitted weapon before material registration. This preserves the revised behavior instead of skipping it. Browser regression supplies the old API intentionally and verifies production Orc loading, attached death settling and living restoration.

## R238C469: refresh the actual game entry dependency

Direct receiver evidence from Firefox session 1795951451003-m3q8bh showed build R238C468 executing combat-workshop-unit?v=spell-poses1 and combat-flail?v=death-settle466. The previously fixed child module was never reached. adventure-party.js now imports combat-prepared-assets?v=R238C469, bypassing the stale parent. Production browser regression blocks all three obsolete URLs and requires the new prepared-assets/flail request chain. Versioning only a child import is insufficient if its parent remains cached.
