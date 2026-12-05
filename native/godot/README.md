# Local G058: shared sun and sky lighting

Combat, encounter preview, original model preview and foliage comparison scenes use daylight.gd. Time and Cloudiness controls now work; Season also changes solar declination. Rain, snow and wind simulation controls remain disabled until those systems migrate.

The controller uses a 40-degree northern latitude convention, representative Summer/Fall/Winter declinations, hour angle, and solar elevation/azimuth. Direct sun is attenuated at low elevations and by clouds, and warms near the horizon. Diffuse sky persists through twilight and becomes a larger share under overcast. A ProceduralSkyMaterial provides sky-colored ambient/reflected illumination plus a dim ground hemisphere. These are explicit artistic energy curves, not calibrated lux, atmospheric transport, computed GI or PhysicalSkyMaterial. Ground bounce is an approximation; snow albedo/wet-ground changes must be supplied when migrated. No authored canopy AO or leaf transmission was added.

Exposure stays fixed. A single 128px incremental sky resource is reused per scene; no processing callback or per-frame input polling. Identical condition setters do nothing. Environment inputs are finite-checked/clamped and owned by the disposable encounter. Map coordinates and combat rules are unchanged. Shared entry point: lighting.set_conditions(hour, cloud_fraction, season).

Vulkan daylight gate passed clear/overcast/twilight/night, seasonal sun elevation, live sliders, unchanged-state reuse and teardown. Internal captures inspected. Shadow regression passed at zoom 15/50 (113 unit, 3678 tree, 69 wide shadow pixels); the test now measures luminance differences rather than demanding neutral-white illumination. Logs: .local/g058-daylight.log and .local/g058-shadow.log. No claim of measured performance improvement or completed nighttime/weather presentation.

# Local G057: beech material refinement

Summer beech now uses the matching Clearance03 2048px foliage color/normal exports instead of the previous 1024px maps. Normal strength is 1 instead of .45 and leaf roughness .8 instead of .9. Bark uses the matching full-resolution color with a restrained .94 neutral tint. Its actual exported normal is flat (4px); this pass does not invent bark grooves or claim new scar detail. Original textures and SpeedTree sources remain intact. Fir and other specimens are unchanged.

No geometry, scale, branch clearance, animation, scene lighting or additional draw passes changed. Larger leaf maps have four times the pixel count; their resources are shared between trees, not allocated per specimen. This is an appearance improvement with a texture-memory tradeoff, not a performance improvement.

Reproduce with tools/tree-production/american-beech/apply-material-r04.cjs and the isolated .local/beech-clearance-r03 export directory, then scripts/build-godot-outdoor.mjs. Historical SugarMaple/Maple material filenames belong to this isolated beech export and are not substituted from another specimen. Close-up paired Vulkan renders inspected internally; final visual acceptance remains with the user. Material gate and nine seasonal switches passed; logs and comparisons in .local/beech-material-r04. The current source bark artwork is soft; more pronounced scars would require a separate artwork revision.
# Local G056: cover-specific outlines and closer zoom

Colored occlusion outlines now compare against an explicit tree/wall cover-depth viewport, not the main scene depth containing grass. Cover proxies share source meshes, inherit source transforms/visibility and preserve foliage alpha cutouts; no duplicate animation players. Grass, water and terrain are not registered as cover. Normal dark silhouette edges remain. Minimum orthographic size is 2 (previously 4); maximum remains 50, allowing twice the previous maximum magnification.

Cost: one additional unshaded cover pass and viewport texture. F2 Outline CPU/GPU includes both silhouette and cover passes. Cover materials are shared across specimens and retained in the encounter's tree helper through season changes; releasing them during rapid forest replacement caused renderer dependency warnings, now resolved. No tree art replacements in this change.

Validation: Vulkan presentation test verifies colored wall occlusion, non-cover foreground exclusion, visible-unit exclusion, independent animations, teardown and both zoom limits. Nine Summer/Fall/Winter switches across 40 trees passed with no renderer errors. Outdoor gate passed depth/placement/navigation and teardown. Logs: .local/g056-presentation.log, .local/g056-seasons.log, .local/g056-outdoor.log. Whole-frame timing is not a controlled before/after performance comparison.

# Local G055: beech branch clearance

Reworked summer beech uses the preserved Clearance03 SpeedTree source. Minimum woody branch clearance is 10.19 feet in full export and 10.83 feet in runtime LOD1 at unchanged game scale. Runtime mesh has 21,254 triangles; original textures and materials retained. Three-angle Vulkan battlefield import test passed. Other specimens and seasonal source revisions remain to audit. See ../../docs/TREE_FOLIAGE_AUDIT_2026_12_01.md.

# Local G054: restore combat cast shadows

Reproduction: a solid box, production units and trees received sunlight but no discernible cast shadow. Disabling the silhouette viewport did not restore it. Limiting the orthographic combat camera far plane to 100 restored shadows immediately; the old default far plane spread the shadow depth range over far more space than the battlefield needs. Retain the existing sun, shadow opacity and corrected G053 materials rather than reintroducing synthetic darkening. Maximum zoom is 50 and the camera remains at its existing viewing elevation/orbit distance.

Added shadow_render_test.gd to the launcher: Vulkan compares shadows enabled/disabled on a neutral receiving plane with production actors/trees and the live outline viewport. It measured 73 unit-shadow pixels, 2522 tree-shadow pixels and 51 at zoom 50, above the test's meaningful contrast threshold. Headless mode only checks the camera contract and explicitly reports that pixel validation requires GPU. Presentation/occlusion, rotation during movement and tree-material GPU gates passed. Logs: .local/g054-shadow.log and .local/g054-check.log. Restored real shadow rendering has its intended GPU cost; this is a correctness fix, not a speedup claim.

# Local G053: SpeedTree tree materials

Removed the browser-specific tree darkening, synthetic canopy AO and emissive fill; preserve exported material values across all seasons. Shared materials, source scale and geometry are retained. Material, seasonal and outdoor GPU gates passed. See TREE_SPEEDTREE_MATCH.md for evidence and remaining high-detail/lighting differences.

# Local G052: completed production combat presentation queue

Ordinary corpses now follow the original landing/spacing rules, terrain slope and final-pose ground support. Placement is reserved once; completed corpses stop animation and flail preparation. Each unit retains its own skeleton, animation clock and equipment. The source's additional skeletal relaxation is gated to large bodies; ordinary Orcs and Archers retain authored death clips rather than gaining an invented ragdoll.

Physical hits and deaths emit the original bounded blood bursts (8–12 drops, four times that on death, maximum 16 bursts). Drops expire on landing; no permanent blood pools were added. Native rendering projects ballistic drops into the combat view. Detailed architectural ray clipping and night-light adaptation remain outside this current outdoor/daylight port.

A separate Orc Warrior — Flail encounter choice preserves the existing axe Orc. The original contact solver and 60 Hz animation bake prepare ball motion outside combat. Runtime interpolation preserves the grip, settles the ball during the death clip, and deforms the original ten-link chain against terrain. Settled corpses do no continuing flail work. This is bounded presentation, not continuous rigid-body simulation.

Normal dark edges and friendly-blue/enemy-red occluded outlines use one shared antialiased silhouette viewport. Proxies reuse each actor's mesh, skin and live skeleton without a second animation player. Visibility follows the source actor and equipment. F2 reports the extra silhouette viewport's CPU/GPU time. Native limitation: touching silhouettes can merge at their interior boundary; this is not pixel-identical to the browser's per-unit masks.

Validation: Vulkan presentation tests cover independent animation clocks, attached grip, finite flexible-chain vertices, slope contact, settled-pose reuse, bounded blood expiry, occluded versus visible outline pixels, an actual flail attack and teardown. Original-source corpse fixtures, seasonal switching, arrow trails, water contact and combat regression gates are also retained. Visual acceptance remains separate from automated verification.

Source references: combat-environment-state.js, combat-direct-units.mjs, workshop-grounding.mjs, giant-corpse-settle.mjs, combat-flail-settle.mjs, flail-loop.mjs, flail-contact.mjs, flail-visual.mjs, combat-render-units.js and combat-gpu-outline.mjs. Giant-specific landing/pushing/relaxation remains a separate unit-family migration; no giant is present in the current native catalog.

Final G052 verification: all 25 registered production gates passed on Vulkan, followed by the import and complete title/setup/combat/teardown flow gates. The deterministic bridge test passed after the final exporter changes. Two stale test fixtures were corrected: grass contacts now use the current authored-to-world scale and texel centers; inventory verification reads the actual weapon controls. The longer full-flow test has a 6,000-frame safety limit while retaining the launcher's 180-second process timeout. Logs: .local/g052-regressions.log (first eleven gates), .local/g052-remaining.log (remaining fourteen and import), .local/g052-flow-final.log, and .local/g052-bridge-final.log. Earlier failed attempts are retained for diagnosis.

# Local G051: ordinary corpse landing

Ported sampleCorpseOffset/corpseRestingRadius from combat-environment-state.js and the ordinary random death rotation from triggerDeathFx. The original projected-map coordinate calculation is preserved internally, then converted back to native hex/world coordinates. Twelve half-hex candidates are followed by twelve rings of 24 candidates with original spacing/radius rules. Final positions are reserved immediately, including bodies still falling. Placement runs once per death and uses a separate presentation RNG so combat rolls are unaffected.

Ordinary deaths interpolate position and yaw over their assigned death clip using the original smoothstep progression. Existing final-pose ground support is evaluated at the chosen landing transform. Combat coordinates, occupancy, attack budgets and neighboring animations are unchanged. Normal, Guard and leaving-reach deaths share the idempotent entry point. Scene teardown owns reservations and actors.

Native adaptation: path validity sweeps the existing map domain/tree blockers/blocked edges at bounded intervals. This is not the legacy detailed architectural ray intersection system. Detailed slope alignment, blood and flail settling were subsequently completed in G052. Giant-specific landing/push/skeletal relaxation remains a separate unit-family migration. No always-running ragdoll physics was added. The original separate ragdoll lab is not assumed to be the ordinary production death implementation.

Validation: twelve original-source generated open/crowded/half-blocked/confined fixtures; native and Vulkan actor tests confirm one reservation, unchanged combat hex/neighbor and final placement/teardown. Guard and leaving-reach lethal interruptions pass, checking both the committed gameplay cell and separate corpse landing. User visual acceptance remains separate.

# Local G050: seasonal trees, arrow trails and Quick shortcuts

Environment / Test now offers Summer, Fall and Winter. All six specimens use the first three assets from the original BROADLEAF_FAMILIES registry, including the fine-branch winter oak. Seasonal exports retain source coordinates, textures and the existing shared source-to-hex scale; runtime switches preserve all 40 tree transforms and navigation blockers. Only the active forest and its material cache are retained. Winter cutout thresholds come from the original materials and affect native shadows as well as visible branches. Snow, rainfall, falling leaves and seasonal ground litter are separate migrations; selecting Winter does not enable them.

Arrow trails reuse the original 24 backward samples, 16 screen-pixel arrow gap, 96-pixel maximum tail, tan color and half-opacity fading to zero. Native adaptation: project ballistic samples through the Godot camera and draw antialiased one-pixel segments; segment alpha samples the original linear-gradient direction. Trails belong to each flight and are released on impact/scene teardown. This verifies source path geometry, not pixel-identical Canvas/Godot rasterization.

Q enables the selected friendly unit; Ctrl+Q enables all living friendlies; Escape cancels every Quick enrollment. Auto-repeat, Ctrl+Shift+Q and text entry do not activate the shortcut. Existing movement/action completion and each unit's animations remain independent.

Validation: 24 source-generated arrow clipping fixtures; headless and Vulkan Quick timing/cancellation/one-shot tests; seasonal cycles across all six specimens (nine switches), unchanged transforms/blockers, winter cutouts and bounded material-cache counts. User visual acceptance remains separate.

## Presentation follow-through

The ordinary production presentation queue listed here was completed in G051–G052; see the current entry above for source scope, adaptations and tests.

# Current application: G049

Movement continuity and basic physical combat sound are restored for the current production Archer/Orc slice. Source combat-movement.js cubic paths, conservative smoothing strengths, 32-sample arc-length pacing, 650 ms/hex, 2.5 PI rad/s facing and the 80 ms scheduler carry threshold are ported. Each actor retains its walk clock across commands and Guard pauses. Native per-hex commits/costs/interruptions remain authoritative. Curve safety uses the native single-hex blocker/edge/water rules; legacy rotating multi-hex footprints and detailed debris geometry are still outside this slice.

The encounter emits bounded semantic movement-start/step/completion/cancellation, windup, roll, release, impact, death and footstep events. Guard and leaving-reach strikes share impact/death playback. Bow draw uses the exported Workshop draw/release/trim/speed markers; release follows actual native arrow creation and impact follows arrival. Original 25 ms flight cue offset is owned by encounter playback, not a separate combat timer. Critical roll cues occur at ranged result preparation or melee resolution. Scene teardown and mute stop voices and pending cues; event IDs suppress duplicates. SFX voice count is bounded at 12, with at most eight footsteps. SOUND ON/OFF is available in Environment/Test. Current audio is nonspatial, preserving the browser mixer behavior and 0.65 master SFX gain.

Original recordings are copied with provenance/source hashes. Non-audio WAV metadata is removed to avoid Godot importer errors; fmt/sample payloads are unchanged. Original generic impact/agony/death/critical Web Audio functions are executed in an offline browser and rendered to PCM (fixed noise seed), rather than approximated. Future Workshop integration has an exported per-definition audio profile contract linked to package hash; current runtime consumes its physical impact/death assignments and existing authored animation markers. A native sound-authoring Workshop UI is NOT implemented by this pass.

Foot plants use original calibrated sole clearance (.05 raised/.025 planted), increasing animation clock and .2-second continuity rule on each actor's own foot bones. Original .45 authored-distance/.25-second water fallback is retained. Ground surface selection samples original bilinear wear and water masks; 432 original surface-policy fixtures cover grass/dirt/mud/water/indoor/snow exclusions. Live mud/snow playback awaits their environmental systems; this pass does not invent wetness accumulation or add snow. No hex-boundary thump or generic flinch animation was introduced.

Validation: eight source-generated curve/arc cases; actual production foot plants; smooth departure facing and continuous gait; real mixer output capture (peak approximately .185 with original SFX gain); draw/release/flight/impact sequence; real water-pool selection; duplicate/mute/voice-bound/teardown tests. Per-step movement (291 source cases), leaving-reach lethal interruption, Guard, Quick cancellation, weapon switching and combat timing/range regression gates passed. Source cadence remained approximately 651 ms for a straight hex. User listening/visual acceptance is separate. Music, UI sounds, environmental ambience, spells and unimported creature-specific sounds remain separate migrations.

# Previous application: G048

Runtime main-hand weapon switching is available in Inventory for owned, exported weapons. The production Archer can switch between its composite longbow and long sword; the original autoEquipBestShield policy equips its carried shield with the sword and removes it for the bow. The fixed native Orc inventory still contains only its axe; no random loadout or new possessions are granted.

The exporter uses original item catalogs, saved per-item grips, shield attachment defaults, animation selection and assignment resolution. Alternate held mounts and clips are prepared during setup. Runtime switching reuses the same actor, skeleton, AnimationPlayer and immutable body resources, changes meshes/profile together, and preserves all other actors' animation clocks. The body is never rebuilt. Each actor owns a bounded set of mounts; shared asset resources remain immutable. Hidden alternate mounts do not render or participate in projectile silhouettes. Water material registration covers the prepared mounts from setup.

Switching charges no extra movement/attack cost, matching toggleInventoryEquip. Busy, dead, finished, automated and unowned requests are rejected at the appropriate command boundary. HP, ammunition, location, spent movement and both attack counters survive switches. Round initialization preserves ranged capacity when starting with a melee weapon; switching cannot refill spent shots. Authoritative stats commit only after the prepared visual applies; rejection restores the previous visual. Inventory buttons intentionally switch among prepared weapons; unequipping to unarmed, arbitrary inventory editing and unsupported weapon families are not introduced.

Validation: actual original toggleInventoryEquip executed in a fixture harness (exclusive slot, shield policy, budget preservation and failed-load rollback); deterministic export and unchanged mesh/skin/texture bytes; native GPU switch test with eight bow/sword cycles, original alternate pose/fit comparisons (maximum mount error 0.00059 source units), independent neighboring actor, constant mount count, no ammo/action refill, inventory buttons, live sword attack then bow shot; Guard, Quick/timing, projectile and attack-budget regression gates; production import pose/resource gate. Visual user acceptance remains separate.

# Previous application: G047

Native round budgets use source repository/fighter attack-rate rules, including alternating fractional rounds and fighter specialization. Exported production units retain the original Workshop contract's one melee attack; no arbitrary rate increase. Melee turn completion now checks remaining attacks. Native automation's bounded decision count scales with its action budget, and automated critical misses stop further attacks as in the source. Melee HUD shows attacks remaining.

Equipped idle/move selection is evaluated by the actual createWorkshopAnimationSelector and resolveAssignment during export. The Orc now uses its authored one-handed axe idle/move assignments; the Archer uses the original bow-profile fallbacks. Attack/Guard/free-strike presentation reads the exported weapon action profile. Idle/pose assignments hold at the authored start, matching original combat behavior. Body/equipment bytes remain unchanged; each actor retains its skeleton, player and clock.

Validation: 68 fixtures evaluated from original repository/fighter functions; alternating round reset; real GPU two-attack turn; deterministic bridge and source-resolver comparisons; 60 production pose landmarks and equipment transforms; independent animation/death and shared immutable resources; Guard and Quick/timing regression gates.

Scope: fixed imported loadouts remain. Inventory weapon switching, alternate held meshes, Haste/Slow status lifecycle and broader creature/spell attacks are not implemented by this pass. The fighter policy is tested infrastructure; current imported Workshop units use repository rates. No blanket claim of full combat parity.

# Previous application: G046

Guard is wired to the command bar. A stationary friendly with a native equipped melee weapon can Guard, recording already-adjacent enemies and ending its turn. Only a newly eligible enemy triggers it; the stance is consumed before windup and expires at the guarder's next action. Enemy native automation can enter Guard when ending without an attack, including after movement, matching the original MOB guard distinction.

After each movement step commits, one eligible friendly guard (stable ID order), or the ordered hostile guard set, resolves through the shared physical damage/timing owner. Normal attack budgets are untouched. The original friendly 240 ms minimum beat and enemy miss 160 ms beat are preserved within the overlapping result/recovery waits. A lethal entry strike leaves the paid entering hex committed, stops the remaining route, and advances/finishes combat after death presentation. Later unused guards retain their stance.

Scope: native team mapping treats friendlies as player guards and hostiles as MOB guards. Equipment switching is not yet ported, so bow-only native units cannot Guard; no invented melee bow attack. Full multi-hex and status/spell systems remain separate migration work.

Validation: pure and GPU Guard tests (movement restriction, baseline and wall exclusion, first friendly guard, MOB ordering, consume once, stale/duplicate guards, no normal budget debit, expiry, lethal entry, wired UI/scene cleanup); Quick Command cancellation/holds, leaving-reach, movement/turn fixtures and 12 seeded AI regression battles passed.

# Previous application: G045

Close-up orthographic zoom minimum is now 4 instead of 10 (2.5x prior maximum magnification); zoom-out limit remains 50.

Leaving-melee-reach free attacks restored for native single-hex production units, based on combat-reactions.js. Living hostile melee attackers can strike a mover leaving their current reach; circling inside reach does not provoke. Walls at ordinary adjacent reach, fleeing/ranged attackers and sleep/unconscious/stunned statuses exclude eligibility. Stable ID order, parallel windup/movement and ordered results preserve deterministic bookkeeping. Free strikes do not consume normal attacks or movement. All impacts use the same physical roll/damage functions as normal attacks, with per-step exactly-once records.

The move waits for reaction recovery/result/death gates. A lethal strike cancels later strikes and uncommitted travel, leaving the corpse at the last committed hex and advancing/completing combat under CombatSession authority. No flinch/block animations added. Guard remains pending; multi-hex footprints and broader status/weapon systems are not yet native capabilities.

Validation: focused eligibility/wall/status/circling/order/duplicate/stale/budget tests, real GPU lethal movement interruption and dead-turn cleanup, zoom limits, existing melee/ranged/timing and Quick cancellation gates. Measured unchanged one-hex cadence: 654 ms. Movement transaction regression also run after ownership cleanup.

# Previous application: G044

Movement planning is now read-only. CombatSession owns ordered begin/commit steps: positions and spent movement change only when each hex animation completes. Each step revalidates survival, current position, adjacency, occupancy, blocking edges, water cost and remaining budget. Stale, duplicate, out-of-order and premature completion callbacks cannot advance/unlock the action. An invalid step aborts at the last committed hex with visual position restored and no charge for the failed step. Changed water costs during an active step abort instead of silently charging a different cost.

650 ms/hex cadence, walking animation continuity within a command, tactical water costs and existing Quick cancellation behavior are preserved. Escape clears all Quick memberships; the accepted route finishes safely, with no subsequent Quick action. Leaving-reach and Guard attacks remain the next stage; this establishes the per-step state boundary they require.

Validation: 291 browser movement destinations/costs/routes, three deployment rosters, initiative/turn regression, 12 seeded AI battles, focused step transaction failures (water/occupancy/death/budget/obstacle), real GPU mid-route blocking and visual/logical agreement, Quick cancellation/holds/cleanup, melee/ranged regression and native cadence (645 ms measured). No renderer or asset changes.

# Previous application: G043

Result sequencing now preserves browser hit (1 second), natural 1/20 (1.5 seconds), ordinary miss (no additional hold), and death (max of 333 ms and authored death duration) gates. Result messages refresh at impact. Recovery and result/death holds overlap; the attacker returns to idle when its clip finishes. The session stays busy until the longest remaining gate completes, including the last killing blow, before advancing or declaring the encounter finished.

Quick Command button enables the selected friendly unit persistently across turns; Shift-click enables all living friendlies. Escape (and the Escape button) clears every Quick flag before aim/menu handling, including during an action. Accepted movement/flight completes safely; no further Quick action or forced turn completion follows cancellation. Per-unit membership plus generation invalidation follows the original activateQuickCommand/cancelAllQuickCommands design. Friendly automation shares the existing bounded native policy; the full browser tactical/weapon/spell scoring is NOT yet migrated. Enemy automation remains enabled independently.

Validation: real GPU quick/timing gate covers queued cancellation, multi-unit flags, active critical-impact cancellation, exactly one shot, one-second/critical/death hold policy, melee-profile movement cancellation, visual/logical position agreement, manual control and teardown. Existing melee/ranged/movement timing suite passed. Reactions/audio remain deferred.

# Previous application: G042

Successful arrows now select the posed body/shield silhouette using the original combat-embedded-arrows.mjs policy: up to 24 incoming rays, nearest surface, strongest summed triangle bone, 85% shaft outside, eight retained arrows per unit. Native BoneAttachment3D follows each actor's own skeleton; shield hits follow their mesh. Shared arrow artwork and water tint remain unchanged.

Geometry arrays are retained once on their shared Mesh resource during actor setup, not read back at each shot. The main thread snapshots bone/world transforms; WorkerThreadPool skins the immutable snapshot and builds/queries a temporary TriangleMesh BVH. The worker never accesses the scene tree. Flight waits asynchronously for this result before launching; damage remains exactly once at impact. This introduces a short preparation latency rather than blocking a render frame. GPU test archer measured 0.16 ms main-thread snapshot / 11.4 ms worker work, versus 41 ms synchronous cold preparation (local samples, not a general benchmark).

Validation: production animated-bone attachment, independent neighbor, front-shield attachment, eight-arrow eviction and encounter cleanup; forced successful full bow flight with damage/embedded arrow and single ammo debit; 36 ballistic fixtures; environment/idempotency tests; existing melee/ranged/timing gates (642 ms step). Reactions are not enabled. See docs/GODOT_COMBAT_TIMING_AUDIT.md for remaining scope.

# Previous application: G041

Corrected overly solid fringe introduced by G040. Restored the original browser ripple-strength attenuation and shoreline/contact blend coefficients (0.30/0.48); the 0.50 opacity setting now scales that established effect rather than replacing it with 50% absolute coverage. At default ripple 0.37, theoretical peak shoreline contribution is 11.1%, corpse contact 17.76%, before filtering/coverage. This intentionally interprets the requested translucency relative to the original effect, as clarified by the browser comparison. Water depth shading and combat behavior unchanged.

# Previous application: G040

Fringe verification found a second legacy strength multiplier: 0.50 opacity times min(1,ripple*2), making the default 0.37 setting cap at 0.37 before filtering. Opacity is now explicitly 0.50 on the runtime material; positive ripple enables the pattern without reducing its opacity, while zero still disables it. Full-coverage foam reaches 50%; anti-aliasing, procedural gaps and wet-edge coverage still fade below that. Combined water+foam alpha is not the foam alpha.

Projectile visual now uses the original arrow-runtime mesh/texture and arrow-visual-profile length, prepared offline and shared across instances. Tip-relative geometry aligns release/impact with the arrow tip rather than a centered cylinder. Retained environmental arrows receive the same shared depth tint as units. Existing static wall/ground/water scope remains; reactions have not begun.

Validation: real GPU flight test (36 browser fixtures, production attack, shared mesh, texture, tip origin, ammo and cleanup) and water test including runtime 0.50 opacity assertion passed.

# Previous application: G039

Workshop-compatible projectile socket schema added to equipment exports: bone plus bone-local arrow-tip position at the authored bow release marker. Uses the original procedural bow nock-to-grip arrow-tip formula when headless equipment lacks procedural metadata. Native launch samples that authored instant and resolves the socket on each independent skeleton. Future Workshop edits regenerate the same contract.

Attack rolls/damage values are prepared once at release, ammo debited once, and damage applied once at impact. Misses use the original ordinary short/overshoot/side-scatter policy, nearest exported blocking wall, and ground/water endpoints. Environmental arrows are retained in a bounded 256-node encounter-owned pool; water contacts splash only for water landings. Unavailable/impossible flight cancels without hanging busy state.

Validation: production bow flight and socket, 36 browser ballistic cases, scatter/nearest-wall checks, prepared-result idempotency/no early damage, ammo once, impact once, teardown, and existing melee/ranged/timing tests.

Scope: outdoor ground/water and existing immutable wall segments. Breakable windows, optional stray-arrow house rules, precise model hit embedding and final arrow artwork remain unmigrated; no claim of parity for these systems. Combat reactions remain deferred.

# Previous application: G038

Water fringe peak opacity is 50%; procedural breakup and antialiased edges remain. Continued combat timing: native arrow flight now uses the original low-angle ballistic solver, source bow speed/gravity converted internally to native coordinates, continuous trajectory/tangent orientation, and no arbitrary flight-duration clamp. Rejected unreachable flights before spending an action. Removed unconditional target-position water splashes on every bow shot.

Validation: 36 browser-derived ballistic reference cases including unreachable shots, native production bow launch-to-impact with one ammo/shot debit and projectile cleanup, melee/ranged/timing suites, and water regression passed.

Remaining: actual bow release socket/arrow asset, misses and environmental collision, result holds/reactions and broader turn budgets; sound remains deferred.

# Previous application: G037

Corrected inconsistent underwater shading: streambed and actor contact materials now share a linear depth multiplier (40% initial tint, full tint at authored depth 1.8). Replaced exponential streambed flattening with retained, subdued wet-soil detail. Strengthened underwater model darkening and restrained surface transparency to preserve a watery overlay. Surface foam, model contact line and gameplay depths are unchanged; standing foam remains removed. This is an intentional requested visual revision, not claimed browser parity.

Validation: real Vulkan water scene and existing movement/contact/corpse-cache/pool/teardown checks pass. Inspected the rendered streambed and submerged actors.

# Previous application: G036

Restored browser movement cadence (650 ms per hex, previously 220 ms). Ported Workshop attack windup and authored bow-release timing; recovery waits only the remaining clip time. Movement rules, independent animation clocks and damage resolution ownership are unchanged. Sound remains deferred. See ../../docs/GODOT_COMBAT_TIMING_AUDIT.md for remaining projectile, reaction, turn-budget and animation-selection gaps.

Validation: browser-derived production timing fixtures, melee/ranged rule suites, and real GPU native movement duration/busy-state test passed.

# Previous application: G035

Removed the rejected continuous standing-leg foam fringe, its material and instance batch. Retained transient contact ripples, submerged tint/waterline and the original two-sheet shoreline/corpse shader.

# Previous application: G034

Source-first foam port: js/combat-webgl.mjs lines 189–222 explicitly implements two virtual foam sheets in one shader pass, not two separate tilted mesh planes. Godot shoreline/corpse already used the same equations. Extracted these into water_foam.gdshaderinc and replaced the one-band standing-leg effect with the same two angled world-space patterns, independent 1.13/.797 sine frequencies, phase, amplitudes, breakup and derivative filtering. All consumers share configured flow speed and ripple strength. Native blue-gray palette, lighting/color-space conversion and leg contact-radius approximation remain explicit adaptations. Water geometry and gameplay remain unchanged.

Verified real Vulkan water regression: standing/moving contacts, airborne rejection, cached corpse contours, independent pose, pool bounds and teardown.

# Previous application: G033

Standing water contacts now intersect each animated ankle/knee/hip chain with the local water level. Small blue-gray surface fringes and emitted ripples follow those contact points instead of fixed unit-center offsets. Airborne legs and dry positions produce no contacts. A bounded 128-instance surface batch adds no skinned-mesh CPU scans. Existing geometry-based antialiased waterline darkening, 40%-minimum submerged depth tint, shoreline bands, and cached settled-corpse contours remain in place. Leg fringe radius approximates limb thickness; the model waterline shader follows actual rendered geometry.

Validation: production water test covers surface heights, raised-leg rejection, movement, independent corpse pose, cached contour across camera changes, pool limits, expiry and teardown.

# Previous application: G032

Hold F2 for the CPU/GPU diagnostic overlay; release or lose focus to hide it. Measures battlefield and window viewport render CPU/GPU milliseconds, engine process/physics monitors, render setup, frame interval/p95, visible draw/primitive counts and engine memory allocations. Timings overlap and are not CPU percentages; Performance process monitors update at engine cadence and can retain startup costs briefly. GPU timestamps are enabled only while held, with a 120-sample bounded window and text refreshed four times per second. Unsupported GPU timing is labeled unavailable/waiting. UI is drawn over combat without changing its resolution or capturing input.

Validation: real Vulkan combat test checks positive GPU measurements, bounded samples, release/reset, unchanged battlefield size and scene teardown.

# Previous application: G031

Corrected production actors to the browser body-to-hex ratio using a shared rendering conversion (1.5 / 3.048). Equipment and cached corpse geometry follow the same model transform; gameplay heights, depth values, hex positions and movement rules are unchanged. Outdoor bed/water heights, water-contact tint/intersections and grass root placement use the corresponding vertical presentation conversion. Tree sizes remain unchanged, including the seasonal scale contract.

Hold F1 to show an antialiased 0.5-render-pixel hex inspection grid; release F1 or lose window focus to hide it. One cached mesh follows terrain/water and a derivative shader maintains thin lines across zoom/rotation. The diagnostic overlay intentionally draws over scenery and units. No filled hexes, input blocking, or per-frame CPU projection of the map.

Validation: native GPU scale/grid/rotation/teardown gate; all production animation and equipment reference checks; 291 movement fixture routes/costs plus three deployment rosters; water effects/settled corpse contact gate. User visual acceptance pending.

# Previous application: G030

The proposed 1.35 tree enlargement was rejected and removed; TREE_PRESENTATION_SCALE is 1.0. Original hex conversion remains unchanged. Six current outdoor specimens have now been opened and measured in SpeedTree. Browser/native tree vertex positions match; the audit found actors are 2.032 times too tall per hex relative to browser calibration. See ../../docs/GODOT_TREE_SCALE_AUDIT.md. No source assets or gameplay sizes modified by the audit.

# Previous application: G029

Removed Enemy AI toggle from environment controls; enemy turn behavior remains unchanged. Time label has a nonwrapping reserved column. Weather rows use aligned fixed label/value columns with flexible sliders and percentages on the right. HUD tests at 720p/1080p/1440p now explicitly reject wrapped or squeezed time text, in addition to stable summary/command layout.

# Previous application: G028

Replaced actor-centered grass clearing with current skeleton foot/toe contacts, fading by height above sampled terrain. Death also permits grounded hand/hips/spine contacts. Bone indices discovered once; existing animation poses reused. Contact radii 0.18 (feet) / 0.25 (body), replacing 0.8 / 2.0 circles. Mask resolution 1024 R8 for smaller footprints. No exact skinned-mesh collision guarantee; future rigs need recognizable foot/toe bone names. Reduced compounded root darkness and AO, and blended blade normals toward world-up for less black vertical faces. Lower grass height retained.

Synthetic animated skeleton tests passed for compact coverage, lifted feet, movement, corpse-only body contacts, unchanged reuse and removal. Outdoor GPU and movement/rotation gates passed. Local full-scene median 14.535 ms, p95 16.28 ms; not a controlled improvement claim against previous runs. Visual acceptance pending.

# Previous application: G027

Fixed unit information above an independently scrolling environment panel. Compact environment row spacing, button sizing, and inline time/weather sliders. Long combat result text is limited to four visible lines with ellipsis to prevent layout expansion. Selection, command handling, and disabled unmigrated controls unchanged. HUD resize checks cover 1280x720, 1920x1080 and 2560x1440, long results, aim toggling, and fixed summary position while the lower panel scrolls.

# Previous application: G026

Grass height multiplier reduced 0.34 to 0.22 (~35%). Removed the solid selected-unit hex while retaining HUD selection and commands. Encounter-owned 512x512 R8 grass clearance mask follows all unit positions; full suppression near bodies and smooth edge flattening, with larger corpse footprint. No unit cap and no per-blade CPU work. Stationary positions/actions reuse the mask; moving units trigger a small texture upload. Conservative footprints are presentation clearance, not exact animated mesh collision.

Standing/moving/death/removal mask checks, outdoor GPU integration and live-movement camera rotation passed. Rotation test sampled 23 frames, largest interval 19.3 ms. Outdoor median 17.327 ms in this run; even ground-only increased to 1.889 ms versus the previous 0.829 ms, so the earlier 8.017 ms total is not a controlled performance comparison. Mask allocation adds ~0.5 MiB reported video memory. Visual acceptance of foot clearance and corpse footprint remains pending.

# Previous application: G025

Grass appearance pass: preserve source curved blade geometry and 721,372 clump roots, restore exported field/seed variation via immutable MultiMesh custom data, vary height independently of footprint, and add source-inspired dry tint, root shading, central ridge and tip color with native linear albedo. Two-sided lighting and matte specular response. No additional draws or per-frame CPU grass updates. Wind, distance LOD, interaction and additional density are not enabled by this pass.

Fixed-camera local comparison: G024 full scene median 7.821 ms, initial G025 7.955 ms. Custom data increased reported video allocation by 23,076,288 bytes (~22 MiB); setup increased from 2.628 to 3.397 seconds in these individual runs. These are whole-frame measurements, not isolated GPU timings. Logs in .local/g025-before.log, g025-after.log and g025-final.log; final color-space refinement validated separately. Outdoor test now checks custom-data ranges as well as source counts and placement. Visual acceptance pending.

# Previous application: G024

Camera-only 0.4-second eased 60-degree rotation; repeated clicks preserve requested steps, middle-button panning cancels the orbit, and scene teardown kills it. Combat movement and animation clocks remain live. GPU regression passed with 27 rendered process frames during the turn, largest measured interval 16.78 ms (single local RTX 3070 run, not a hardware-wide guarantee).

Sun shadows retain the existing four-split directional shadow maps and atlas resolution. Shadow blur is reduced from default 1.0 to 0.5; ambient energy from 0.65 to 0.45 for stronger shadow contrast. This also darkens other indirectly lit surfaces; visual acceptance remains pending. No expensive contact-hardening shadows or extra passes added.

# Previous application: G023

Source canopy shading, matte foliage and species-specific bark darkening; shared native materials and offline-baked canopy exposure. See [tree material verification and remaining differences](TREE_MATERIALS.md).

# Previous application: G022

Cooler blue-gray water fringe and permanent wet-bank soil darkening using the existing source bank mask. No rainfall is needed and no CPU update loop is added. GPU water integration passed. Tree rendering differences are recorded in [tree audit](TREE_RENDER_AUDIT.md); tree assets and scale are unchanged.

# Previous application: G021

Corrected stream sampling to the production fitted 1024 field, replaced corpse fringe ribbons with the source distance-mask algorithm, reduced doubled opacity, and refined shoreline geometry. See [water parity details](WATER_PARITY.md).

# Previous application: G020

Restored native stream contact effects, depth/bed shading, reflections, settled-body fringes, ripples, splashes and mist. Fixed corpse resting height and retained independent animations. See [water implementation and verification](WATER_PARITY.md). Weather simulation remains a separate migration.

# Previous application: G019

Removed prototype red valid-attack hex fills and the corresponding red-hex instruction. Target eligibility, clicking enemies and attack rules remain unchanged.

# Previous application: G018

Water reference pass: removed prototype waves, restored browser-derived shoreline bands and depth tint. See [water parity and remaining work](WATER_PARITY.md).

# Previous application: G017

Restored browser-style compact command strip, battlefield status overlays, unit summary and environment panel arrangement. Native diagnostic layer switches are collapsible. Unmigrated environmental and combat actions remain disabled rather than simulating unsupported behavior. Layout checks cover 1280x720, 1920x1080 and 2560x1440; combat flow and outdoor rendering gates pass.

# Previous application: G016

Removed the prototype full movement-range fill. Selected-unit and attack-target cues remain; legal movement and visibility checks are unchanged.

# Previous application: G015

Browser hex-domain and tree-to-hex scale correction. See [hex comparison contract](HEX_SCALE.md).

# Previous application: G014

Production wear/depressions and canopy placement, plus seeded forest placement with shared movement blockers. See [ground and vegetation changes](GROUND_VEGETATION.md) for measurements and remaining differences.

# Previous application: G013

Stable two-row combat controls, scrollable sidebar and reserved banner/stats space prevent dynamic text from clipping buttons or resizing the battlefield. Verified at 1280x720, 1920x1080 and 2560x1440 with repeated aim changes and long results (hud_layout_test.gd).

# Previous application: G012

Outdoor stream is now the default encounter map. Validation fixtures select their map explicitly; the outdoor integration test verifies the real default.

# Previous application: G011

First outdoor visual/performance pass: original terrain textures, stream depth, production grass geometry and oak/maple/fir models, with layer switches. See [outdoor scope and measurements](OUTDOOR_MAP.md).

# Previous application: G010

Old Tollhouse closed-door encounter is selectable in setup. Production wall, movement and architectural visibility rules are compared against browser fixtures. See [production map scope and verification](PRODUCTION_MAP.md).

# Previous application: G009

Corrected battlefield resolution at enlarged window sizes and restored prototype antialiasing. See [resolution diagnosis and verification](RESOLUTION.md).

# Previous application: G008

Familiar combat layout and native controls, plus automated hostile turns. Friendly units remain manual. See [UI, AI ownership and verification](UI_AND_AI.md).

# Previous application: G007

Archer bow attacks now join Orc melee, with ammunition, range penalties and two shots per round. Both sides remain manual. See [ranged implementation and limits](RANGED.md).

# Previous application: G006

Manual melee, HP, individual death animations and action ownership are connected. See [melee scope, equipment policy and verification](MELEE.md). Choose Orc Warrior on both sides for a complete melee test. Ranged attacks and AI remain pending.

# Previous application: G005

Active-unit initiative, End Turn and round movement reset are connected. See [turn ownership and validation](TURNS.md). Both sides remain manually controlled for testing; targeting and attacks are next. The [physical attack rules foundation](PHYSICAL_ATTACKS.md) now has browser-parity tests; it is not yet wired to playable attacks.

# Previous application: G004

Hex deployment, selection, legal-move highlighting and animated movement are connected. See [movement implementation, parity tests and limits](MOVEMENT.md). Launch via Run Local.cmd; wheel zooms and middle-drag pans.

# Previous application: G003

Normal launch now opens the title screen and encounter setup. See [application architecture and validation](ARCHITECTURE.md). The G002 asset bridge below remains the rendering foundation.

# Current build: G002 — production rigid equipment (2026-12-01)

G002 adds the Archer's saved composite-longbow and elf-quiver mounts, plus the Orc's saved axe-1 mount. The published Orc loadout specifies no shield. `scripts/godot-equipment-bridge.mjs` calls existing production fitting helpers, including semantic hand selection, physical scaling and saved item-specific fits. Native actors have private attachment nodes and share immutable imported equipment meshes. Body animation resources remain independent in timing.

Validation: deterministic rebuilds; body and equipment binary geometry/texture data preserved; only embedded equipment image labels shortened to avoid Windows import path limits. Headless and Vulkan Mobile checks pass. Three equipment mounts across five action samples each are compared to production transforms using origin and three basis points. Maximum observed error: 0.002561 source-world units (tolerance 0.003). Neighbor death leaves equipment transforms unchanged. Independent nodes and shared equipment meshes are asserted. Native GPU smoke frame submits 12 draws; this is not a combat performance benchmark.

This is a rigid-mount milestone, not full weapon behavior parity. Still pending: bow draw morphs/variants and release, arrow pickup/quiver bundle, hand-pose corrections, production material overrides, shield/flail variants, and all battlefield/gameplay work. Original equipment GLBs are unchanged. Derived GLBs and extracted textures are ignored; import settings are retained. Run and test commands below remain the same. Engine logs and import-gate-results.json are directly accessible in the documented user directory.

## G001 foundation and workflow
# Adventure Party / Elemental Plane Engine — Godot migration G001

Local native import gate, alongside the production WebGL game. This is **not yet a combat port** or a performance comparison. G001 establishes the production asset bridge and actor ownership before migrating equipment and battlefield presentation. Browser runtime remains R238C502.

## Run locally

Use Node 24 and the standard (not .NET) **Godot 4.7.2 stable** portable executable. Obtain it from the [official release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable), verify the archive against that release's SHA512-SUMS.txt, and set `GODOT_EXECUTABLE` to its console executable. Alternatively put `{"executable":"C:/path/to/Godot_v4.7.2-stable_win64_console.exe"}` in the ignored `.local/godot.json`. The current workstation is configured there.

From the repository root:

```powershell
node scripts/run-godot.mjs play
node scripts/run-godot.mjs editor
node scripts/test-godot-bridge.mjs
node scripts/run-godot.mjs test
node scripts/run-godot.mjs test-gpu
```

The launcher rebuilds derivative assets and imports before running; no export templates, HTTP server or port needed. It rejects a different engine version. Launch failures and tests propagate to the terminal. GPU tests require a working local graphics session. Headless tests validate import/animation only. A timeout or missing pass marker is a failure even when Godot exits with code zero.

Controls: 1 idle, 2 move animation, 3 attack animation, 4 first elf death, 5 first orc death, Space pause, Q/E camera yaw, Escape exit. Movement currently animates in place; it does not execute tactical movement. Two actors of each production type demonstrate separate phase and death state. The plain plane is a validation stage, not replacement battlefield art.

## Asset and state ownership

`scripts/build-godot-slice.mjs` reads the authoritative Wood Elf Archer and Orc Warrior Workshop packages and SHA-256-pinned GLBs. It uses the **existing production GLTF loader and root-travel cleanup**, including the loader's duplicate-name mapping (Orc has two Armature nodes). Assigned idle/move/attack/bow/death clips come from Workshop data, not potentially older embedded GLB clips. Additional death variants and slots are future bridge work.

The bridge appends animation buffer data; original geometry, skin, image bytes, scene hierarchy, material and texture definitions are retained unchanged. Generated files live under `generated/`; they are reproducible and excluded from Git. Import settings and script UIDs are source-controlled; `.godot/` is a disposable cache. No authoring originals or Godot executable are added to Git. New units should go through this bridge and its checks, not hand-edited native copies. It currently deliberately selects only the two production types.

Each actor instantiates its own nodes, skeleton, AnimationPlayer and action clock. Mesh and Animation resources are shared, immutable imported resources. Scripts never modify shared clips for looping; each actor applies its own saved action interval, speed and loop/clamp behavior. Body size uses the production skinned bind bounds and published physical height. The same scene can later supply native body/shadow/outline passes without per-actor offscreen image composition.

## Validation and limits

On 2026-12-01, Windows, Godot 4.7.2, Vulkan Mobile, NVIDIA RTX 3070:

- Deterministic repeated bridge builds; source hash checks; byte-identical original buffer prefix; unchanged mesh/skin/material/texture/hierarchy descriptors.
- Five current assigned action clips per type animate.
- Shared body meshes and clip resources; separate skeletons/players; differing phases; one actor's death does not alter its neighbor.
- Six bone landmarks per action compared with Three.js production animation output at 45% of each assigned interval (60 landmarks). Maximum observed source-world error: 0.001558; allowed tolerance: 0.002. This is a sample-based import check, not exhaustive skinned-surface or visual parity.
- Native GPU frame rendered; six draw submissions observed for the small body-only stage. **Not representative combat performance**; startup FPS and video-memory estimates are not benchmarks.

GPU tests save `import-gate-results.json` and an internal QA frame under the custom Godot user directory. On this workstation: `C:/Users/james/AppData/Roaming/AdventureParty-Godot-Migration/`. Engine logs are `logs/godot.log` there, directly readable by the agent. These logs cover this native scene, not the existing browser receiver.

Still absent: equipment/grip and hand-pose corrections, flail dynamics, quivers/bow sequencing, runtime grounding/death settling, production terrain/stream, foliage, calibrated battlefield projection/picking, tactical rules/UI, friendly outlines, water/snow/rain, streaming and native release benchmarks. Godot materials/lighting are initial import defaults, not approved visual parity. Automatic mesh LOD is disabled for this import gate to avoid silent simplification. Do not claim migration completion or speed gains from this stage.

Next: equipment adapter using saved physical scale and semantic sockets, then production battlefield reference capture and camera calibration; use the gates in `docs/RENDERER_PLATFORM_PROPOSAL.md`. Add the flail variant before scaling. Never replace movement/target rules with Godot navigation defaults without parity tests.

Godot is [MIT licensed](https://godotengine.org/license/); retain its notice when distributing engine binaries. Existing asset rights and repository attribution remain applicable. No publishing or repository push performed for G001.

## Local engine installation

Godot is installed outside OneDrive at C:/Users/james/Tools/Godot/4.7.2. The standard launcher uses .local/godot.json; keep machine-specific paths there. User policy: project work and data must not be stored in OneDrive.







