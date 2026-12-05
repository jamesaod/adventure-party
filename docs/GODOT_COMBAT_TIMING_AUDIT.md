# Native combat timing audit — current G049

Source-first audit. Current movement/audio status is recorded under G049; earlier entries below are historical. Corpse settling remains deferred.

## Corrected

- Movement: `js/combat-movement.js` `presentWalkTestStep` uses 650 ms per hex of path arc. Native used a fixed 220 ms per edge. Native now uses 650 ms per horizontal hex distance; ground slope does not change presentation speed. Tactical water costs and legal routes are unchanged. Actor animation continues throughout a multi-edge move at authored speed.
- Attack preparation: `js/workshop-animation-runtime.mjs` `workshopAttackTiming` uses authored bow release (relative to trim start and speed), otherwise min(250 ms, half the clip). Native previously used half the clip for every attack. `combat_timing.gd` now ports the browser calculation. Exported assignments already contain bowTiming.
- Recovery: native waits only the remaining animation time after impact/flight, rather than adding another half-clip after projectile travel. Core physical result holds were restored in G043. No generic hit/flinch animation migration is required by the inspected physical attack paths.

## Historical remaining-before-audio list (superseded by G044–G049)

1. Projectile core is implemented through G042: source release sockets, ballistics, arrow artwork, ordinary misses/static environment and posed body/shield embedding. Breakable windows and optional stray-arrow rules remain outside the current outdoor slice. Validate these separately when their systems are restored.
2. Movement-triggered attacks: restore combat-reactions.js leaving-reach free attacks and Guard. Do not invent generic hit/block/miss animations: flashAttack only changes the banner for 350 ms. Shield deflection is a separately deferred demo.
3. Turn/action budgets: native start_round assigns one melee attack and advances after melee; audit original multiple-attack/initiative scheduling before generalizing. Ranged rate/ammunition and exactly-once impact tests already exist.
4. Movement presentation: native uses straight edge tweens, immediate per-edge facing, and starts a fresh walking clock per command. Browser includes conservative rounded paths, turning interpolation, retained walk-cycle time and scheduler overshoot carry. Restore separately without altering legal paths or water costs.
5. Weapon/action selection: native selects bow or one-handed-swing and the exporter includes only five basic slots. Audit equipped-weapon locomotion and attack profiles before importing additional production unit types.
6. Shared semantic events: after the sequence owners are correct, expose ordered movement/footstep, windup, release, impact, reaction and completion events for audio. Require cancellation/teardown and exactly-once tests; do not add independent sound timers.

## Validation

`node scripts/build-godot-timing-fixtures.mjs` evaluates the actual browser timing function for the exported production assignments. `combat_timing_test.gd` compares native timing to all four cases, executes melee command/ranged regression suites (including 384 browser range cases), then runs a native one-hex move and verifies duration/busy cleanup. Real Vulkan pass: 629 ms measured around the tween (650 ms requested; frame scheduling tolerance), with no script errors. Visual acceptance remains with the user.

## G038 follow-up

Ported solveMissileFlight lower ballistic root, original bow/crossbow speed policy and gravity with an internal source-foot-to-native conversion (map positions remain hexes). Flight is no longer clamped to 0.12–0.8 seconds. Release/target height now uses the source 75%-of-authored-height fallback. Unreachable flight is rejected before begin_attack; trajectory and tangent use one tween and rule resolution remains at impact. Removed unconditional target rain splashes. Verified 36 source-generated cases and complete production bow attack. Actual release socket/arrow artwork, miss/environment paths, result holds and reactions remain pending.

## G039 release/miss/environment integration

Equipment export now provides versioned projectileSocket {schema,bone,position,source}, derived at authored release from the original procedural arrow logic. Combat consumes shared data with no unit-name branch. Cached attack outcome separates launch roll from impact mutation. Miss scatter ports resolveEnvironmentArrow ordinary policy in unsquashed native coordinates, with nearest immutable blocking wall and outdoor ground/water endpoints, 256 retained arrow limit. Native window destruction, optional stray-arrow house rule and mesh embedding remain separate unported systems. Reaction work has not begun.

## G040 original projectile visual

Replaced the cylinder with original arrow-runtime geometry/texture and ARROW_VISUAL length, exported offline. Shared ArrayMesh and material; independent tip-relative transforms. Retained wet arrows reuse water-contact material caching. Full-flight and water regression passed. Breakable windows, optional stray-arrow rule, and precise skinned-body embedding remain pending; reactions are not started.

## G042 successful model impacts

Ported `js/combat-embedded-arrows.mjs` silhouette sampling, triangle-weight bone selection, 85% exterior shaft and per-unit limit of eight. Native BoneAttachment3D replaces the browser shared-rig resynchronization pool because each native actor owns its skeleton. No per-frame CPU mesh queries. Immutable per-Mesh CPU arrays are warmed at setup; main-thread transform snapshots feed a worker-only posed BVH and ray selection. Temporary posed geometry is released after selection, shared source arrays follow Mesh resource lifetime. Main thread waits asynchronously before flight; unit clocks continue. Browser camera fallback is adapted to native camera projection against the body/shield target set. No gameplay hit-roll changes.

Tests cover production body hits and animation following, independent units, front shield hits, bounded eviction, scene teardown, and a forced-hit complete flight. Existing ballistic, miss, exactly-once result and timing gates passed. Reactions, result holds, movement path/facing refinement, broader weapon slots and action scheduling still need their own source-first passes; do not describe the whole combat migration as finished.

## G043 result gates and friendly Quick Command

Source: adventure-party.js setCombatMessage, setCriticalRollNotification, deathPauseRemaining, activateQuickCommand and cancelAllQuickCommands; combat-melee-actions.js and combat-missile-actions.js result call sites. Normal hit hold 1000 ms, critical hold 1500 ms, normal miss no added message hold; death hold max(333 ms, authored clip duration). These overlap recovery rather than adding sequential pauses. Busy stays true through the hold, with results visible immediately at impact; final encounter completion waits too.

Quick membership persists per friendly ID and Escape invalidates all memberships/generation. Already accepted commands complete without a partial logical/visual move or skipped impact. No next Quick decision occurs after cancellation. Shift-click enables all living friendlies. Native bounded enemy_policy is reused universally; browser advanced target scoring, weapon selection and spell AI are still unmigrated. No hidden promise of full tactical parity.

GPU quick_timing_test validates policy gates, queued cancellation, active hold cancellation, no extra shot, cancellation during movement, control restoration, scene cleanup. Existing timing/melee/ranged gates passed. Reactions are the next separate stage; audio remains deferred.

## Verified remaining-work review (2026-12-01, after G043)

This source review corrects the earlier unsupported suggestion that generic hit/block/miss reaction animations needed restoration. adventure-party.js flashAttack (line 21166 at review) only replaces the turn-banner text for 350 ms. Physical melee/missile action owners call that helper; damage/death and special effects are separate. No new flinch/block animations are authorized.

Recommended dependency order:

1. **Per-step movement authority.** movement_rules.gd execute commits final x/y and total spent before hex_battlefield.gd animates all edges. Original combat-movement.js checks departure attacks, awaits the step, rechecks survival/footprint and then commits each hex/cost. Restore this transactional boundary before adding interruptions, hazards, or footstep events. Preserve water costs, collision, Quick cancellation and independent animation clocks.
2. **Leaving-reach free attacks.** combat-reactions.js unitCanMakeLeavingHexFreeAttack, movementLeavesMeleeReach and performLeavingHexFreeAttacks: eligible living hostile melee attackers, status exclusions, actual footprint/reach, departure outside reach (not merely moving adjacent); overlapping windups/movement with ordered damage and death cancellation. Native has no counterpart.
3. **Guard.** chooseGuard records already-adjacent enemies, requires no prior movement, ends the turn, and triggers only for newly entering eligible enemies. Guard is consumed on use and expires on the next action. Native HUD Guard is currently an unwired button.
4. **Action budgets and equipped action profiles.** Native turn_order.gd assigns one melee attack and finish_attack ends every melee turn. Browser finishPlayerAttackAction preserves remaining attacks; r226PreparePlayerAttackRate includes fighter rate, Haste/Slow and missile-rate adjustments. Native exporter only carries idle/move/one-handed-swing/bow/death, and battlefield selects bow or one-handed-swing. Restore relevant authored weapon/action selection before expanding unit types; spells/status systems remain a larger separate scope.
5. **Presentation refinements.** Restore source curved movement, smooth facing and walk-cycle continuity; retain current 650 ms/hex cadence. The original short hit/miss banner is also not reproduced exactly, although native result text is shown. These are not new reaction animations.
6. **Sound hooks.** Restore semantic release/impact/step/completion hooks after step authority and interruptions are reliable; use original Workshop audio/timing data and rebuild Workshop integration. No independent guessed sound timers.

Quick Command membership/cancellation is restored, but native enemy_policy remains a bounded baseline, not the original tactical/weapon/spell selection. Full AI parity is a separate substantial task. Breakable windows/doors, optional stray-arrow rules, shield-deflection demo integration and corpse settling remain deferred. This review changes documentation only, not runtime behavior.

## G044 per-step movement authority — complete

Replaced mutating movement_rules.execute with read-only plan. CombatSession owns begin_movement_step/commit_movement_step plus explicit abort and complete gates. Destination/spent/full-move now commit per completed hex instead of before route animation. Live blocking, death, occupancy, budget and water checks run at departure and commit; rejected steps return the model to the last committed hex. Source reference: combat-movement.js movement owner sequence (departure attacks/presentation, survival/footprint check, x/y and cost commit). Native guards now support inserting that attack sequence without reserving or charging the whole route. A mid-animation changed water cost aborts explicitly; this is a defensive native adaptation.

Verified source fixtures (291 destinations), turn gates, 12 AI battles, live interrupted route, Quick cancellation and 645 ms measured step. No leaving-reach attacks, Guard or new hit animations introduced. Next: leaving-reach eligibility and ordered reaction resolution, then Guard.

## G045 leaving-reach attacks and closer zoom

Ported combat-reactions.js eligibility and leaving-reach behavior to reaction_rules.gd for current single-hex production units. Parallel attack windups overlap movement; ordered shared physical resolution occurs before step commit, with per-step duplicate/stale guards. Free attacks do not spend normal attack budgets. Movement/result/recovery/death waits complete before new actions. Lethal interruption returns to the last committed hex and CombatSession advances the dead turn or finishes the encounter. This last-committed visual placement is the explicit G044 native transaction policy, not a claim of full legacy corpse placement parity.

Focused GPU and pure gates verify eligibility, circling, wall/status exclusions, stable order, exactly once, unchanged attacker budget, lethal cancellation, dead-turn cleanup and 4..50 camera zoom. Existing movement, melee/ranged and Quick tests cover regression. Native multi-hex footprints, Guard, advanced statuses and equipped action profiles remain separate work. Next: Guard.

## G046 Guard — native melee scope restored

Source: combat-reactions.js chooseGuard, adjacentHostileIdsFor, maybeTriggerPlayerGuard, enterMobGuard and triggerMobGuardsAgainst; combat-turn-flow.js next-action expiry; combat-movement.js post-entry ordering and friendly 240 ms beat. Manual friendly Guard requires no movement; automatic hostile Guard may follow movement. Baseline enemy IDs persist until consumption/expiry. Entry is committed and paid before Guard, unlike departure free attacks. Shared physical attack calculation and per-step guard status prevent double resolution and advancing the route during a guard batch.

Native team/controller adaptation: friendlies use the first eligible player guard; hostile guards resolve in stable ID order. Equipped melee weapon required until equipment switching is migrated, so native bow-only archers cannot use Guard yet. No claim of full mixed-controller/charm/multi-hex/status parity.

Guard GPU/pure checks and Quick/leaving/movement/turn/AI regressions passed. Next audit/implementation priority: attack budgets and equipped action profiles, then movement presentation refinements and semantic audio hooks.

## G047 attack budgets and equipped actions

Source-evaluated repositoryAttacksThisRound/fighterAttacksThisRound fixtures cover 68 cases. turn_order consumes exported attackBudget; finish_attack preserves remaining melee attacks. Automation decision bound scales with budget and ends on critical miss without overriding Quick cancellation. Workshop current contract still exports rate 1 for the two production units.

The bridge invokes original createWorkshopAnimationSelector for held-weapon locomotion and resolveAssignment for the actual selected clip/fallback, rather than guessing native profiles. Orc axe-specific idle/move are now imported. Attack selection reads exported actionSlots.attack. Independent clocks/skeletons preserved; idle/pose held at authored start as in source. Source and generated geometry/texture/equipment comparisons plus GPU landmark/fit checks passed.

Still deferred: runtime inventory switching and matching alternate appearances; Haste/Slow lifecycle integration; multi-attack creature/spell feature families. Native fighter budget formulas are fixture-tested but not an expanded hero importer. Next priorities remain smooth movement/facing and event-driven original audio/Workshop integration.


## G048 — Runtime equipped weapons

Runtime main-hand weapon switching is available in Inventory for owned, exported weapons. The production Archer can switch between its composite longbow and long sword; the original autoEquipBestShield policy equips its carried shield with the sword and removes it for the bow. The fixed native Orc inventory still contains only its axe; no random loadout or new possessions are granted.

The exporter uses original item catalogs, saved per-item grips, shield attachment defaults, animation selection and assignment resolution. Alternate held mounts and clips are prepared during setup. Runtime switching reuses the same actor, skeleton, AnimationPlayer and immutable body resources, changes meshes/profile together, and preserves all other actors' animation clocks. The body is never rebuilt. Each actor owns a bounded set of mounts; shared asset resources remain immutable. Hidden alternate mounts do not render or participate in projectile silhouettes. Water material registration covers the prepared mounts from setup.

Switching charges no extra movement/attack cost, matching toggleInventoryEquip. Busy, dead, finished, automated and unowned requests are rejected at the appropriate command boundary. HP, ammunition, location, spent movement and both attack counters survive switches. Round initialization preserves ranged capacity when starting with a melee weapon; switching cannot refill spent shots. Authoritative stats commit only after the prepared visual applies; rejection restores the previous visual. Inventory buttons intentionally switch among prepared weapons; unequipping to unarmed, arbitrary inventory editing and unsupported weapon families are not introduced.

Validation: actual original toggleInventoryEquip executed in a fixture harness (exclusive slot, shield policy, budget preservation and failed-load rollback); deterministic export and unchanged mesh/skin/texture bytes; native GPU switch test with eight bow/sword cycles, original alternate pose/fit comparisons (maximum mount error 0.00059 source units), independent neighboring actor, constant mount count, no ammo/action refill, inventory buttons, live sword attack then bow shot; Guard, Quick/timing, projectile and attack-budget regression gates; production import pose/resource gate. Visual user acceptance remains separate.



## G049 — Movement continuity and physical combat audio

Movement continuity and basic physical combat sound are restored for the current production Archer/Orc slice. Source combat-movement.js cubic paths, conservative smoothing strengths, 32-sample arc-length pacing, 650 ms/hex, 2.5 PI rad/s facing and the 80 ms scheduler carry threshold are ported. Each actor retains its walk clock across commands and Guard pauses. Native per-hex commits/costs/interruptions remain authoritative. Curve safety uses the native single-hex blocker/edge/water rules; legacy rotating multi-hex footprints and detailed debris geometry are still outside this slice.

The encounter emits bounded semantic movement-start/step/completion/cancellation, windup, roll, release, impact, death and footstep events. Guard and leaving-reach strikes share impact/death playback. Bow draw uses the exported Workshop draw/release/trim/speed markers; release follows actual native arrow creation and impact follows arrival. Original 25 ms flight cue offset is owned by encounter playback, not a separate combat timer. Critical roll cues occur at ranged result preparation or melee resolution. Scene teardown and mute stop voices and pending cues; event IDs suppress duplicates. SFX voice count is bounded at 12, with at most eight footsteps. SOUND ON/OFF is available in Environment/Test. Current audio is nonspatial, preserving the browser mixer behavior and 0.65 master SFX gain.

Original recordings are copied with provenance/source hashes. Non-audio WAV metadata is removed to avoid Godot importer errors; fmt/sample payloads are unchanged. Original generic impact/agony/death/critical Web Audio functions are executed in an offline browser and rendered to PCM (fixed noise seed), rather than approximated. Future Workshop integration has an exported per-definition audio profile contract linked to package hash; current runtime consumes its physical impact/death assignments and existing authored animation markers. A native sound-authoring Workshop UI is NOT implemented by this pass.

Foot plants use original calibrated sole clearance (.05 raised/.025 planted), increasing animation clock and .2-second continuity rule on each actor's own foot bones. Original .45 authored-distance/.25-second water fallback is retained. Ground surface selection samples original bilinear wear and water masks; 432 original surface-policy fixtures cover grass/dirt/mud/water/indoor/snow exclusions. Live mud/snow playback awaits their environmental systems; this pass does not invent wetness accumulation or add snow. No hex-boundary thump or generic flinch animation was introduced.

Validation: eight source-generated curve/arc cases; actual production foot plants; smooth departure facing and continuous gait; real mixer output capture (peak approximately .185 with original SFX gain); draw/release/flight/impact sequence; real water-pool selection; duplicate/mute/voice-bound/teardown tests. Per-step movement (291 source cases), leaving-reach lethal interruption, Guard, Quick cancellation, weapon switching and combat timing/range regression gates passed. Source cadence remained approximately 651 ms for a straight hex. User listening/visual acceptance is separate. Music, UI sounds, environmental ambience, spells and unimported creature-specific sounds remain separate migrations.

