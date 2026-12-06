# Native MOB Workshop (DEV-JS-18)

The native editor is available from the title menu, with the original authoring
validators, immutable project storage, timeline preview and packaged conversion
service. This completes the supported-MOB edit/save/preview/activate workflow;
it is not full browser Workshop feature parity.

## Use

Open **MOB Workshop**, select a repository MOB and click Open. Saved native drafts
are resumed automatically. Model, Animations, Equipment, Creature, Inventory and
Advanced tabs retain the original draft schema. Build preview applies saved edits.
Right-drag orbits, the wheel zooms, and the timeline scrubs the shared combat actor.
Animation ranges, pose/loop mode, speed, bow draw/release markers, death alternatives,
source clips and per-model/item equipment fits can be edited. Save draft validates
without requiring native combat support. Use in combat activates a validated
immutable generation for new encounters and persists across restarts.

Import/export uses the original Workshop ZIP format. Save copy requires a new stable
ID. New GLB creates a project with the original animation-preparation functions;
animation GLB/FBX uses the original humanoid retargeter. Raw animation JSON must
already bind to the model. Unsaved changes are guarded on exit/import/open.

The service runs on packaged Node in a separate process; it is not a second snow
worker. Original JS modules, Three.js, catalogs and required models are shipped in
`dist/workshop`; `dist/fallback/node.exe` also remains the snow fallback runtime.
No network, browser server or source checkout is needed by the packaged editor.
Native projects live under the Godot user-data directory's `workshop-library`.

## Ownership

Keep the existing Workshop package/draft schemas. `scripts/native-workshop-project.mjs`
uses the original project validator, fit-store and archive parser. Model bytes are
hash verified, retained once per hash, and never modified. Full authored drafts
(including alternate death clips, unknown preserved fields, calibration and fits)
are saved in immutable revisions. A small head file is replaced last. A stale edit
cannot overwrite a newer revision; an exclusive per-project lock serializes writes.
Original package/ZIP bytes are archived beside editable revisions.

Generated Godot files are separate immutable generations. `buildNativeUnits` in
`scripts/build-godot-slice.mjs` now accepts explicit units/model bytes/output folders;
its existing default three-unit build remains available. Only the requested MOB is
compiled by the Workshop service. A failed conversion cannot replace generated.json,
which points to the last successful generation. No normal source asset rebuild is needed.

## Development commands

Use Node 24 from the local toolchain, from the repository root. LIBRARY must be a
local non-OneDrive folder. Choose a fresh library for testing.

```
node scripts/native-workshop-project.mjs import LIBRARY wood-elf-archer
node scripts/native-workshop-project.mjs inspect LIBRARY wood-elf-archer
node scripts/native-workshop-project.mjs checkout LIBRARY wood-elf-archer EDIT.json
node scripts/native-workshop-project.mjs save LIBRARY wood-elf-archer EDIT.json
node scripts/native-workshop-project.mjs build LIBRARY wood-elf-archer
node scripts/native-workshop-project.mjs export LIBRARY wood-elf-archer PROJECT.zip
node scripts/native-workshop-project.mjs import-zip NEW_LIBRARY wood-elf-archer PROJECT.zip
```

Checkout/save are a developer data-editing bridge, not the finished user interface.
Save validates the complete project and expected revision. Editing equipment should
use original `saveFit` so both the slot mirror and per-item record stay synchronized.
Exports keep the original workshop.json/model.bin format; originals are retained too.

## Native loading

`native/godot/workshop_assets.gd` verifies body/equipment checksums and imports external
GLBs using GLTFDocument without requiring an editor import/rebuild. It returns a
PackedScene and the normal combat definition. `actor.gd` accepts an optional asset_root;
normal battlefield assets retain their existing res://generated path. The same Actor,
pose sampler, equipment mounts and weapon-switch path are used for Workshop previews.

## Explicit limits

Conversion currently accepts GLB 2; FBX projects can be preserved, but require a
separate conversion adapter before native preview. Existing skeleton/action-binding
and weapon/ability gates remain. Native spells, natural attacks, special movement,
multi-hex footprints and authored traits/magic resistance are rejected for conversion.
The existing fixed-loadout path remains. Multiple authored animation alternatives stay
in the editable source and can each be previewed. Combat currently uses the first
assignment. Off-hand weapon combat remains gated. Native body hue/contrast/brightness
now use the original diffuse-color equations, retaining normal/PBR maps and wet
overlays without recoloring equipment. Neutral appearance keeps original materials.
Browser IndexedDB drafts must be exported as ZIP before importing here. Native
FBX model conversion, arbitrary skeleton support, free-drag bone/attachment gizmos remain beyond this
supported-MOB editor. The Hand / Flail tab now exposes wrist, individual finger
curls, axis, thumb opposition, original grip presets and flail length/mass. Build
preview regenerates animation keys and native flail loops with original code. The
Inventory tab has a catalog picker and the original 1-9999 quantity/merge rules. Large authored bake arrays remain preserved, not expanded
into thousands of controls. Do not advertise full browser Workshop parity.

## Validation

- `node scripts/test-native-workshop-project.mjs`: original archer package/model
  preservation; grip and bow release edit/save/reopen; separate generated versions;
  ZIP reimport; stale-edit and corrupt-model rejection; last-good build preservation
  after unsupported-strength failure; unchanged browser source hashes.
- Original project, fit-store and combat-contract tests pass unchanged.
- `workshop_roundtrip_test.gd -- --workshop-manifest=ABSOLUTE_MANIFEST` loads the
  edited GLBs through the actual native actor. Pose error 0.00025549 and equipment
  transform error 0.00017020, below existing 0.002/0.003 tolerances. Checks all
  generated actions, authored release timing/socket and weapon switching.

- `test-native-workshop-rpc.mjs`: list/open/edit/save, preview/activation, ZIP roundtrip,
  stale revision rejection using the real service.
- `test-native-workshop-imports.mjs`: new GLB, preview and animation import.
- `--workshop-ui-test`: native screen edit/save/reopen/scrub, activation, actual
  battlefield asset selection, repeated scene transitions and teardown. Explicit
  runtime checks remain enabled in release builds.
- Projectile environment and equipped-weapon switching gates pass; renderer-enabled
  weapon-switch maximum fit error 0.00058918. Visual review remains with the user.

## DEV-JS-17 validation

Original hand corrections are baked as local quaternion post-multipliers, matching
post-mixer browser correction; repeated-time test max angular error 0.000872 rad.
Rendered tone output versus original linear-color equations: max RGB vector error
0.003665 at RGBA8 capture precision. Wet overlays retain tone; equipment stays untinted.
Changed flail tuning saves and produces six native action bakes through the original
loop/contact solver. Original hand, flail loop/contact and saved-bake tests pass.
The packaged UI integration exercises non-neutral tone and hand corrections through
save/reopen, animation scrubbing, activation and real battlefield loading.

## DEV-JS-18 equipment fitting

Equipment now offers live main/off-hand translation and rotation buttons, adjustable
position increments and visible red/green/blue local axes. Focus selected hand
centers a close-up view; Frame model restores the whole-body view. Translation uses the
original rig's local units; rotation buttons step one degree. Saved numeric fits
remain available for all attachment slots. Live edits are validated by rebuilding;
shaft-roll edits still require Build preview.

Save reusable hand calibration captures the original browser position/quaternion
delta relative to the reference/orc/catalog baseline. Newly selected weapons inherit
that hand calibration when no item-specific saved fit exists. Saved fits take
precedence. Clear calibration resets the current item to its original baseline,
without deleting other item fits or the other hand's settings.

Off-hand selection uses the original eligible weapon list and left-hand presets.
Preview exports attach to the actual left-hand bone; both flail attachments can bake
independently. Off-hand combat remains explicitly gated rather than silently ignored.

Validation: original calibration test; service inheritance/ZIP preservation/reset
isolation; native main/off live transforms agree with source rebuild within 0.00001;
correct left-hand binding. Packaged fitting runner uses explicit release checks.


## DEV-JS-24.44 — assignment playback and loading (2026-12-05)

Right-side assigned-animation buttons now synchronize the selected source clip,
restore its authored range/speed/loop/pose settings, and start playback through the
existing source-clip preview path. Removed the adjacent Remove buttons only.
The original Workshop layout and stored assignments remain unchanged.

The zero-duration failure came from load_assignment selecting the hidden picker
without updating selected_clip_id; timeline refresh consequently replaced its
duration with an empty layout. The old button also never enabled playing. This
now follows the original browser choose/playRange flow. Frozen poses stay paused.

Preview selection copies only the selected assignment, rather than recursively
copying the entire actor definition. Native conversion prepares each distinct
source clip once and shares its GLB accessors across action aliases. Per-action
pose/equipment references, trim, speed, bow timing and flail baking remain intact.
First imports still retarget and build a native preview; this is not identical
to the browser's in-memory mixer binding and is not claimed to be instantaneous.

Validation:
- Saved elf and orc old/new compiler comparison: all animation channel sample
  bytes/interpolation, assignments, pose/equipment references and bind bounds
  identical. Preview GLBs reduced from 13,948,232 to 11,244,908 bytes (elf) and
  28,549,248 to 24,955,340 bytes (orc). One local two-unit conversion measurement
  was 928 ms before / 835 ms after; not a general benchmark guarantee.
- Original layout/save-preservation test and 87 timeline/browser fixtures pass.
- Native project save/import/export/checksum/stale-revision roundtrip passes.
- Release --workshop-playback-test: actual foot-bone motion, advancing timeline,
  pause/resume, unchanged authored data, no actor/service rebuild on repeat
  selection, fresh shared/Kevin imports and repeat autoplay pass. Initial
  preview 1.38 s; assigned selection median .452 ms/max .833 ms; first shared
  865 ms/Kevin 863 ms; repeat library selections 1 ms on this machine.
- Test uses an isolated library; waits for gallery/hand/quiver operations before
  teardown. No user drafts overwritten. Ground snow, movement, tree placement
  and original browser assets were not modified.

Separate executable: C:/Users/james/Tools/GodotJS-development/dist-24.44/AdventureParty.exe.
Local only; user appearance/performance review remains separate from these checks.


## DEV-JS-24.45 — Kevin library switching stalls (2026-12-05)

The 24.44 single-clip elf test did not cover repeated new selections on the
saved orc. That reproduction took 5.4–5.5 seconds per new Kevin motion. Each
selection rebuilt the full model, all animation aliases and combat contact data,
then recreated the entire Workshop UI.

Ordinary single-clip imports now return a small skeleton/animation-only GLB. It
uses the original retargeter, hand correction and root-travel removal, then the
same Godot GLTF importer as full builds. This preserves Godot's resampling and
rest-track handling, which a direct manual Animation construction did not match.
The temporary skeleton's animation is attached to the existing actor's privately
owned AnimationLibrary after hierarchy and binding validation. Model meshes,
materials and combat contact geometry are not rebuilt. Source clips remain saved
in full; incremental preview is not an alternate saved format.

The left-side buttons are reused when filtering/importing, with current clip IDs
read at click time. Import updates clip metadata and revision without rebuilding
the Workshop. Switching resets the previous skeleton pose before playing so
unkeyed bones cannot retain the preceding clip's pose. Prior playback continues
during incremental loading; the status changes to Animation ready on completion.

Unsupported bindings and flail-equipped actors retain the full-preview fallback;
bulk shared-library loading and explicit Update preview retain their existing
behavior. Unsupported incremental conversion still returns the saved revision
so fallback does not strand the draft behind a stale revision.

Validation:
- Isolated saved-orc test imports male melee CombatIdle01, IdleWounded01, Idle01
  and Run01_Backward. Verifies unchanged actor instance, autoplay, timeline,
  actual skeleton movement, repeat selection, filter/button reuse, and all-bone
  pose comparison at 0.35 s against a subsequent full build. Pass.
- Packaged measurements: about 2.1 s first import, 14–15 ms repeat selection;
  longest measured wall-clock frame gap 74 ms (including completion layout).
  First imports are asynchronous but are not claimed instantaneous. These are
  local observations, not hardware-independent guarantees.
- Existing elf/shared/Kevin playback and original-layout preservation tests pass.
- Separate dist-24.45; original browser assets, current ground snow/movement and
  forest placement are unchanged. User visual QA remains separate.

## MOB Graph Editor — planning checkpoint, 2026-12-05

Status: proposed design, not implemented. James intends this to become the primary
Workshop interface IF it works and he accepts it. Scope covers the entire MOB:
model, animation, characteristics, equipment, inventory, spells and behavior.
Preserve the six-stage Workshop during evaluation. This authorization is for the
first planning steps; no graph runtime, schema migration or replacement UI yet.

### Evidence and inventory

[Machine-readable saved-data inventory](WORKSHOP_GRAPH_INVENTORY.json) records source
hashes, all top-level draft fields, nested field paths, exact animation assignments,
fits counts, inventory, loadout tables and creature configuration. It reads the
repository packages without invoking validators that normalize/mutate drafts.
These are repository-saved fixtures, NOT a claim about James's latest private
native drafts. Before editable prototype acceptance, include exported copies of
those drafts in the same audit, without overwriting either set.

| Fixture | Source clips | Authored action slots | Per-item fits | Top-level fields mapped |
|---|---:|---:|---:|---:|
| wood-elf-archer | 41 | 5 | 4 | 21/21 |
| orc-warrior | 76 | 27 | 16 | 26/26 |

Reviewed the current native layout/controller and service, original browser
mob-workshop.mjs, core assignment/fallback and validation functions, and fit-store.
The older opening sections of this document describe earlier milestones; they
are not a substitute for current source or a full native-combat support audit.
Mapping every saved field does not prove every browser control is migrated.

### Proposed node families and preserved operations

| Family / node types | Existing storage | Operations and details that must remain accessible |
|---|---|---|
| MOB / Identity / Class | name, templateType, raceId, gender, moraleOverride, classes, creature.identity | Name, identity, languages, class/level; race defaults and explicit morale override remain distinguishable. |
| Model / Body / Appearance | model, height, modelUpAxis, modelAppearance, creature.body | Repository gallery, GLB/FBX import adapter, source hashes, physical scale, orientation, ground review, appearance, size/footprint/movement modes; unsupported rigs visibly gated. |
| Characteristics / HP Policy / Defenses | stats, creature.combat | Ability scores, species, XP, THAC0, selected fixed/range/rolled HP, Hit Dice classification, AC mode, saves and magic defenses. Display derived values as derived. |
| Clip / Action Assignment / Variant Set / Timing | clips, assignments, flailAttackDefaults | Shared/Kevin/local import, retargeting, search/filter, source provenance, trim, speed, loop, frozen idle, weapon-specific idle/move, death alternatives, bow sequence composition and draw/release markers, original fallback rules. |
| Equipped Item / Attachment Fit / Hand Pose / Quiver | equipment, fitsByItem, grips, primaryHandPose | Main/off/shield/back selection; catalog/per-item/reusable fits; local/world gizmos, snap/numeric transforms, reference grip/bow apply and undo; finger/wrist/opposition; quiver bundle and pickup; appearance controls where supported. |
| Inventory Item / Loadout Option / Loadout Table | inventoryItems, weaponLoadouts, equipment armor/ammo/quantity/notes | Quantity, carried location, always-carried items, weighted alternatives, original 100% validation and sample rolls. A fitted preview item is not the entire combat inventory. |
| Natural Attack / Trait / Spell / Magic Policy | creature.attacks, traits, spells, stats.abilities, creature.behavior spell fields | Ordered attacks, damage/type/target policy, trait exceptions, learned/innate sources, caster level, uses, targeting/risk/friendly-fire policies; authorable versus combat-supported status. |
| Behavior / Morale Policy | creature.behavior, stats.morale, moraleOverride, raceId | Target choice, memory, hazard policy, style, retreat, opportunity avoidance. Initially edit original policy fields; do not invent a new execution order. |
| Encounter Profile | creature.encounter | Number appearing, habitat/activity, organization, diet/frequency, treasure and notes. Do not drop these because the combat test does not exercise them. |
| Flail Simulation / Bake Reference | flailPhysics | Tuning, status, generate/reuse/stale bake detection, source timing and fit dependencies, preview and original-tool access. Keep large frame payloads as referenced resources. |
| Review / Provenance | checks, capabilities, publishedSource, schema/version | Readiness, errors, supported/unsupported status, source IDs/hashes, last good generated revision; retain unknown fields. |

Save/restore, open published versus saved draft, ZIP import/export, clone, activation,
revision conflicts, navigation to existing authoring tools, and undo/redo belong
in the workspace commands. They should not require constructing graph nodes.
Current native anchors: workshop_layout.gd build_model/build_timing/build_sequence,
build_assignments/build_equipment/build_stats/build_spells/build_inventory/
build_review, refresh_flail, refresh_quiver and handle_file. The controller and
native-workshop-project.mjs retain persistence and generation ownership.

### Graph semantics proposal

Configuration is the first graph layer. A wire means a typed reference or explicit
membership, not automatically "run this next". Example: a Clip connects to an
Action Assignment; the Assignment owns trim/speed/timing; the action slot consumes
it. A clip can feed many assignments without duplicating animation data. A model
feeds attachment fitting; equipped items and inventory items stay distinct.

Use typed, named ports, input cardinality and compatible-type checks. A single
model input cannot silently accept two sources. Cyclic execution and state-machine
semantics are a separate future design: current behavior is stored policy data,
not a programmable graph. Show fallback relationships as derived/read-only until
their rule authoring is explicitly designed. A layout group is organizational;
a subgraph exposes explicit ports. Reusable templates must specify whether an
instance inherits shared defaults or is a detached copy, with visible overrides.

### Two real configurations the design must represent

Elf: female elf; 41 clips; Idle, Jog, one-handed swing, bow sequence and two death
alternatives. Bow draw 0.625 s / release 2.486666668653488 s on its source timeline.
HP policy is ROLL 1d8+1 even though stats.hp stores 12. The graph must not label
12 as the effective rolled HP. Bow main hand and elf quiver are preview equipment;
long sword, 20 arrows and a shield are also carried. Behavior selects weakest
visible target, ranged style, cautious hazard handling, memory/retreat/opportunity
avoidance enabled. No spells/natural attacks/traits are authored in this fixture.

Orc: male orc; 76 clips and 27 explicit action slots, several sharing source clips.
HP policy ROLL 1d8 while stats.hp stores 8. Preview main hand is axe-1; its enabled
loadout table is 50% flail + shield + spare flail, 50% axe + shield. These must not
be collapsed into one Equipment node that loses the alternatives. Current saved
behavior is nearest-visible, adaptive, cautious, with memory/retreat/opportunity
avoidance enabled; preserve this evidence over older descriptions of reckless AI.
Two death variants, weapon-specific idle/move and flail records remain accessible.

### Workspace proposal for the next review

An overview of collapsed families around the MOB, searchable node palette, graph
canvas with breadcrumbs/minimap, and persistent model preview. Selected-node
properties use familiar controls; animation selection exposes the existing timing
editor; equipment selection exposes fitting controls beside the model. No tiny
editable controls at distant zoom. Labels and connection symbols supplement color;
provide keyboard navigation, search-to-focus and an outline/list alternative.

Aim for a few meaningful groups at overview level, not one visible node per number
or hundreds of source clips. Open the library as a browser and instantiate the
selected clip references. Persist visual positions/collapse state separately from
the authored draft; arrange nodes without writing gameplay fields. Use existing
edit commands and validators as the only path back to authoritative draft data.
UI layout changes should not trigger model conversion or animation retargeting.

### Phases and acceptance gates

1. This inventory and semantics proposal: review coverage and distinctions. Done
   as a planning checkpoint, not approved final node taxonomy.
2. Visual mockup of complete orc/elf overviews plus expanded bow and loadout groups.
   Review preview/inspector/timeline placement before coding.
3. Read-only graph projection of both fixtures. Every displayed relationship has
   a source path; no inferred execution behavior masquerades as saved data.
4. Editable configuration through original commands. Roundtrip equality for all
   untouched fields and asset hashes; exact timing/fit preservation; undo/redo,
   broken-reference handling, conflicts, archive and reopen checks. Unknown data
   and generated bakes must survive. Graph layout persistence tested separately.
5. Performance and usability: real full libraries, sustained browsing, incremental
   preview reuse, measured frame gaps, search/navigation, fitting and spell data
   authoring. Test supported combat activation separately from authoring-only data.
6. User review and explicit promotion. Keep the current Workshop available until
   accepted; no automatic replacement based solely on automated tests.

Open decisions for the mockup: preview dock placement/size; overview grouping and
how deeply to expand; shared-template ownership; desired future executable behavior
scope. Spells and traits are in the graph design now even where combat execution
remains deferred. No new executable is required for this planning checkpoint.

## DEV-JS-24.47 — standalone MOB Graph Editor

The user rejected the integrated graph/navigation layer. It has been removed
from the current Workshop; workshop_layout.gd is unchanged from the accepted
pre-graph version. The rejected experiment is archived locally under
.local/rejected-hybrid-graph, not used by this build.

Open **MOB Graph Editor** from the title screen, or use **Launch MOB Graph
Editor.cmd**. This is an independent full-screen Control with its own canvas,
node inspector and preview dock; it does not instantiate or inherit the
Workshop layout/controller. The file service, validators, original animation
conversion and asset loader remain shared.

The canvas supports draggable nodes, pan, zoom, minimap, find/focus, expand and
collapse, and fit-to-canvas. Inspector toggles the right dock for more canvas
space. Node positions persist separately in user://mob-graph-layout-v1.json.
Expanding keeps related nodes on the same canvas rather than swapping forms or
pages. Typed animation wires reference actual source clips and assignment
variants. Other wires represent configuration membership.

A dedicated inspector edits scalar properties and navigates structured records.
The node palette adds inventory items, loadouts, classes, spells, natural attacks,
traits and action slots. Saved identity, model appearance, statistics, behavior,
encounter, equipment, animation and unknown extension fields are retained.
Source animation samples, model payloads and generated physics frames are treated
as resources, not editable text fields. Equipment changes and library imports
use existing revisioned service transactions. Numeric fitting uses the active
fit data and Update preview; advanced fitting gizmos and bow-sequence authoring
are not yet a replacement for all specialist tools in the original Workshop.

Property and connection edits support undo/redo; service transactions such as
imports reset that local edit history. Save/reload, validation, preview, activation
and ZIP import/export have independent controls. Unsaved edits block opening
another project; reload/close and replacement import require explicit confirmation.
No new spell combat execution or programmable behavior graph is claimed.

Tests: native/godot/mob_graph_test.gd; packaged --mob-graph-test. Isolated elf/orc
fixtures cover real pointer dragging/selection, property edits/undo/redo, added
spell nodes, typed animation connections, exact data roundtrips, saved layout,
preview actor reuse/playback, save/reopen, and ZIP/model hash preservation.
Visual acceptance remains with the user; automated test results are not approval
to replace the original Workshop.

Validation: DEV-JS-24.47 standalone executable passed both saved MOB fixtures,
viewport-local pointer drag/selection, middle-drag pan, wheel zoom, property
undo/redo, animation wiring, save/reopen, ZIP/model-hash roundtrips and repeated
title/editor transitions. Fullscreen input transform was 2x; the test explicitly
uses local viewport coordinates. Kevin import took 990 ms in the final package
and retained the preview actor. No errors were emitted by the final package test.
Logs: .local/standalone-graph-package2.log and .err; export .local/package-24-47.log.

## DEV-JS-24.48 — standalone fitting and animation sequences

The independent graph editor now owns live equipment fitting and animation
sequence authoring. It does not instantiate the old Workshop controller or its
layout. `mob_graph_tools.gd` adapts the original contact-aware fitting math,
shield rotation order, move/rotate gizmos, world/local axes, snapping, hand-pose
deltas, reusable calibration, reference grips/bow setup and quiver preview.
Numeric position/rotation/scale changes update the existing actor immediately;
Undo fit and Escape during a handle drag restore the previous attachment fit.
The equipped-item catalog and revisioned saved fits remain authoritative.

Select Equipment, then Fit main/off/shield/back; the fitting inspector also
exposes quiver arrows and the primary hand pose. Close up focuses the selected
socket. The original quiver pickup sampler supports 1.0 Longbow; other bows
retain the original explicit unsupported state. Preview a Bow assignment before
using Go to pickup. Automatic quivers use the original sampled bundle adapter.

Animation nodes and assignment variants expose trim, speed, looping, frozen
poses and bow attach/release timing. The preview uses the original
`workshop_timeline.gd` and embedded `js/animation-timeline.mjs`, including its
source-time handles. Animation sequence opens Notch -> Shoot editing with source
clips, trims, speeds, blend and event times. Composition calls the original
`bow-sequence` service and `js/bow-animation-sequence.mjs`. Sequence resources have
two input ports showing their source connections. Reconnecting a source stages
that recipe in the inspector; Preview or Apply composes it. Save also composes
pending recipe edits. Apply sequence to Bow writes the original assignment data.
No replacement blending or bow-timing algorithm was introduced.

Test entry points: `mob_graph_tools_test.gd` / packaged `--mob-graph-tools-test`,
and the existing `--mob-graph-test`. Tests use isolated libraries, never the
user's saved projects. Fitting checks compare live main/off/shield transforms
against original-service rebuilds, and exercise calibration, hand poses, gizmo
move/cancel, numeric controls, quiver pickup, sequence playback, assignment and
serialized save/reopen. JSON roundtrip comparison intentionally ignores binary
floating-point differences below serialized precision. Original JavaScript bow,
timeline and native fit tests remain unchanged.

Review package: C:/Users/james/Tools/GodotJS-development/dist-24.48/AdventureParty.exe.
Use its Launch MOB Graph Editor.cmd to enter the standalone editor directly.
Older packages, assets and the accepted combat/snow/movement source are preserved.

Validation (2026-12-05): final packaged --mob-graph-tools-test passed with empty
stderr. Live main/off/shield fitting measured 110 / 69 / 78 microseconds in that
run and matched full source rebuilds. Numeric precision, fit undo, handle picking,
move/cancel, hand deltas, reusable calibration, supported quiver pickup, two-source
sequence ports, playback, serialized roundtrips and Save of pending sequence
edits passed. Packaged --mob-graph-test also passed with empty stderr at 2x
fullscreen scale; Kevin incremental import was 997 ms. Logs:
.local/graph-tools-package-final.log/.err and
.local/graph-regression-24-48.log/.err. Final export:
.local/package-24-48-final.log. Original bow-animation-sequence,
animation-timeline and native-workshop-fits JS regressions passed. Toolchain
verification passed. User visual acceptance remains pending.

## DEV-JS-24.49 — standalone inventory and loadouts

The Inventory & loadouts graph group now opens dedicated inspectors implemented
in mob_graph_inventory.gd. Always-carried items and optional loadout items remain
separate nodes with descriptive names, quantities and probability labels. The
existing graph palette opens the catalog inventory picker or adds a loadout.

Inventory additions use the original add_inventory behavior: merge by catalog ID,
preserve the existing starting location and other fields, cap quantities at 9999,
and put newly added items on the back. Starting hand locations use the existing
embedded inventory-location rule, including two-handed occupancy. Item edits,
confirmed deletion and loadout edits use graph undo/redo. Armor, ammunition,
ammunition quantity and multiline inventory notes are available in the inventory
inspector. Opening inspectors does not initialize or rewrite saved tables.

Optional loadout items come from the original loadoutItems catalog selector.
Names, percentage weights, quantities and locations retain the original schema.
Disabling a table retains its options. The inspector uses the original
normalizeWeaponLoadouts and creatureIssues functions for totals and combined
always-carried/optional hand-conflict feedback. Optional conflicts remain editable
and visibly invalid, as in the original Workshop. No automatic normalization or
silent changes to probabilities are performed. Roll sample loadout invokes the
original sampleWeaponLoadout inside embedded V8 without saving, mutating the draft
or rebuilding the preview actor. Incomplete enabled tables cannot be sampled.
The original service still validates saves and combat activation.

Source test: mob_graph_inventory_test.gd; packaged flag:
--mob-graph-inventory-test. Isolated copies of orc-warrior and wood-elf-archer cover
non-mutating inspection, original quantity merging/overflow, two-handed conflicts,
probability feedback, disabled table preservation, fixed inventory sampling,
optional combined conflicts, confirmed deletion/undo, full-document save/reopen,
fit preservation and ZIP roundtrips. Original test-workshop-weapon-loadouts.mjs
passed, including distribution boundaries and battlefield consumers.

Review package: C:/Users/james/Tools/GodotJS-development/dist-24.49/AdventureParty.exe.
Its Launch MOB Graph Editor.cmd opens the standalone editor directly. Existing
Workshop UI, combat, movement, snow, original assets and older packages remain
unchanged. User visual acceptance remains pending; no remote publication.

Final DEV-JS-24.49 validation (2026-12-05): packaged inventory and existing graph
regressions both passed with exit 0 and empty stderr. Both orc/elf inventory
fixtures preserved full-document save/reopen, fits and ZIP data. Disabled tables
retained authored options and produced fixed inventory samples. Original weighted
loadout/combat-consumer tests and pinned toolchain verification passed. Fullscreen
2x input, node movement/pan/zoom, undo/redo, animation wiring, incremental Kevin
loading (994 ms), ZIP/model preservation and repeated title/editor transitions
passed. Final logs: .local/graph-inventory-package-final.log/.err,
.local/graph-regression-24-49-final.log/.err, .local/package-24-49-final.log.
Screenshots reviewed: user://graph-inventory-orc-warrior.png and
user://graph-inventory-wood-elf-archer.png. Fit canvas can now zoom out to include
expanded inventory/loadout branches; unrelated behavior advice is omitted from
the inventory feedback. User visual acceptance remains pending.


## DEV-JS-24.50 — inline Identity only (2026-12-05)

Identity is now a compact editable graph card: Name, Race, Gender, Type and
Morale (override plus 2–20 value). No Expand/Properties step or right-panel form
is needed for this node. Other nodes retain their existing workflows. The card
keeps its ports, title dragging and persisted position; fresh layouts provide
space for its larger body. Inline typing keeps the same controls and focus
instead of scheduling a full graph rebuild. Save/reload and undo/redo synchronize
the card. Controls lock during service operations.

Race changes and morale overrides call the original racial-traits.mjs functions,
following workshop-race-panel.mjs: changing race resets the override and updates
species/default morale atomically. Merely viewing the card never changes data.

Validation: source Identity tests and packaged --mob-graph-identity-test PASS
for isolated orc-warrior and wood-elf-archer copies, including real keyboard
input across the old debounce interval, caret/focus, dropdowns, inherited/custom
morale, atomic undo/redo, busy locks, pointer header drag, position retention,
full-document save/reopen, fitting preservation and preview actor retention.
Packaged exit 0, empty stderr. Existing source mob_graph_test.gd PASS (animation
wiring, incremental Kevin import, pan/zoom, persistence/ZIP and transitions).
Original racial traits regression PASS. Pinned packaging/export passed without
errors. Screenshots inspected at normal graph zoom. User visual approval pending.
Logs: .local/graph-identity-source.log, .local/graph-identity-package.log/.err,
.local/graph-regression-24-50-source.log, .local/package-24-50.log.

Review: C:/Users/james/Tools/GodotJS-development/dist-24.50/Launch MOB Graph Editor.cmd.
Previous dist-24.49 retained. Paused broader stats work was copied and byte-verified
under .local/paused-graph-stats-before-inline-identity before isolating this change;
it is not included in this package. No combat, snow, movement or authored assets
were changed. No remote push/publication.


## DEV-JS-24.51 — consolidated MOB root (2026-12-05)

The root contains compact Name, Race, Gender, Type, Morale, Model selector,
Change / Import GLB, height in feet/inches, up axis, hue, contrast, brightness
and Update preview controls. Separate Identity and Model & appearance nodes
are omitted. Root has an outgoing port only; other configuration nodes retain
their existing IDs and connections. Internal step/moduleOrderVersion remain in
saved data but are excluded from Other saved properties. Old layout positions
remain recoverable; the root continues to use its existing position.

Model replacement follows original js/mob-workshop.mjs installModel's non-restore
contract: retain authored identity/stats/inventory, reset model-bound animations,
assignments, fits and hand calibration, and clear ground/equipment review flags.
The modal explains the reset before applying. The RPC preflights a visible GLB,
checks the current revision, saves the edited old draft, and writes the replacement
as a subsequent immutable revision. Old bytes and drafts remain recoverable.
Repository model selection and GLB import share this operation. This is a rig
reset, not automatic animation retargeting. Appearance uses the existing preview
path and original ranges; preview application is explicit.

Source root/input/persistence tests and existing graph regression passed for orc
and elf fixtures. scripts/test-native-graph-model.mjs verifies replacement data,
immutable old model/draft recovery and invalid-import rejection for both units.
Logs: .local/graph-root-source.log, .local/root-model-test.log,
.local/graph-regression-24-51.log. Package: dist-24.51; older builds retained.

Packaged 24.51 root tests PASS, exit 0 and empty stderr: inline typing/caret,
undo/redo, height/appearance, hidden metadata, drag/position, save/reopen,
replacement cancellation and actual cross-model preview rebuild for orc and elf.
Logs: .local/graph-root-package.log/.err. Screenshot inspected. Visual acceptance
remains with the user; no remote publication.


## DEV-JS-24.52 — inline Characteristics & classes (2026-12-05)

Characteristics & classes now contains its editable data directly: species,
HP, AC, THAC0, movement, morale, XP, six ability scores, abilities, notes and
class rows with levels. Compact paired numeric rows reduce height. Expand and
Properties are removed for this node; stats/classes navigation focuses the card.
Class selection uses original WORKSHOP_CLASSES, duplicate rejection and 1–40
level limits. Removal requires confirmation and is undoable. Existing saved
fields and class entries remain on their original paths. Race-derived species
is read-only for a specified race, matching the original Workshop. Editing morale
sets the original override and synchronizes the root; race edits refresh displayed
species/morale. Other combat/AI/HP-generation mechanisms are not changed.

Typing and numeric edits do not rebuild the graph or steal focus. Class changes
rebuild only the class rows. Busy controls lock, and undo/redo refreshes both root
and characteristics. Saved node positions remain; fresh layouts allow more space.

Validation: source and packaged --mob-graph-characteristics-test PASS for isolated
orc-warrior and wood-elf-archer fixtures. Tests cover displayed saved numbers, real
keyboard notes input across debounce, abilities, class add/duplicate rejection,
levels, removal undo/redo, root synchronization, busy locks, complete undo and
full-document/fitting save/reopen with hidden metadata retained. Packaged exit 0,
empty stderr. Existing graph regression PASS (animation assignment/library,
canvas interaction, persistence/ZIP, transitions); export passed without errors.
Screenshot reviewed at normal graph zoom. User visual acceptance pending.
Logs: .local/graph-characteristics-source.log, .local/graph-characteristics-package.log/.err,
.local/graph-regression-24-52.log, .local/package-24-52.log.
Review: C:/Users/james/Tools/GodotJS-development/dist-24.52/Launch MOB Graph Editor.cmd.
Earlier packages and unrelated movement-lab work preserved; no remote publication.


## DEV-JS-24.53 — live root preview and height ruler (2026-12-05)

A feet/inches ruler beside the preview projects the authored standing height
through the actual orthographic camera; zoom changes its spacing. Height edits
scale the loaded preview actor (body and mounted equipment together) relative to
the compiled height, retaining camera framing and animation state. Hue, contrast
and brightness update isolated material uniforms using the original tone shader
and noon lighting, excluding equipment attachments. No converter, actor recreation
or shader compilation is needed for these edits. Undo/redo updates the same live
state. Saved/reopened assets use the normal original conversion, resetting the
live scale baseline so height is not applied twice.

Up-axis changes are structurally different: they automatically schedule the
existing converter after a short debounce. Source model replacement retains its
existing confirmation and rebuild. The root Update preview button is removed;
Rebuild preview remains beside the viewport for an explicit full refresh.

Measured diagnosis: old/full refresh invokes compileNativeProject/buildNativeUnits,
writes a new generated asset set, loads it, and recreates the actor. Source tests
measured ~2.24–2.36 seconds conversion + .84–.91 seconds setup for the orc;
~.98–1.05 seconds + .37–.40 seconds for the elf. 200 live tone edits took about
2.2 milliseconds of CPU time total in source tests, retaining actor and shader
identity. These are CPU update measurements, not GPU frame latency guarantees.

Source and initial packaged --mob-graph-live-preview-test passed for orc and elf:
live uniform values, shader/actor retention, height scaling with fixed framing,
undo/redo, save/reopen, and automatic Y/Z/Y axis conversion. Initial packaged
stderr empty, exit 0. Logs .local/graph-live-preview-source-final.log and
.local/graph-live-preview-package.log/.err. Final ruler clips to the preview and
thins numeric labels at distant zoom to avoid overlap. Final package/logs are
.local/package-24-53-final.log and .local/graph-live-preview-package-final.log/.err.

Final DEV-JS-24.53 packaged verification PASS, exit 0 and empty stderr. Normal
and zoomed ruler screenshots inspected; zoom retained authored height. Packaged
elf 200-edit CPU total: 1.827 ms. Saved orc/elf values, undo/redo, actor/shader
retention and automatic axis rebuild passed. Older builds retained; no push.


## DEV-JS-24.54 — inline AI Behavior (2026-12-05)

Renamed Creature, behavior & spells to AI Behavior. Its original creature data
is editable inside a compact, vertically scrolling node; no Expand/Properties
step or inspector form is needed. Common combat preferences appear first, followed
by casting preferences. Existing identity, body, combat/defense, attack, trait,
spell and encounter sections remain in this node on their original saved paths.
Internal creature.version is preserved but not exposed as an editable setting.
No combat or spellcasting algorithms changed. Existing field labels and enum
choices reuse workshop_fields.json and editor catalogs. Array entries have inline
add and confirmed removal; edits retain focus and array refresh retains scrolling.
Creature navigation now focuses the inline node. Older layout positions survive.

Source mob_graph_behavior_test PASS for isolated orc and elf: every saved scalar
field present, viewing does not mutate data, target/memory edits, real keyboard
text editing across debounce, optional numbers, array add/undo, complete undo,
actor retention and full-document/fitting save/reopen. Original authored AI
regression PASS, including browser archer/memory fixtures and saved metadata.
Package export passed without errors. Packaged logs: .local/graph-behavior-package.log/.err
and .local/graph-regression-24-54.log/.err. Source log .local/graph-behavior-source.log;
original rules .local/graph-behavior-rules.log. User visual acceptance pending.
Review: C:/Users/james/Tools/GodotJS-development/dist-24.54/Launch MOB Graph Editor.cmd.
Older packages, source and unrelated movement-lab work retained. No remote push.

Packaged 24.54 verification: GRAPH_BEHAVIOR_RESULT PASS and MOB_GRAPH_PASS; both processes exited 0 with empty stderr. Inspected the packaged elf node screenshot. User visual acceptance remains pending.

DEV-JS-24.55: AI Behavior supports bottom-right corner resizing. Its inline scroll area expands with the card; the chosen size survives node rebuilds during the editor session. Data organization is unchanged pending user markup. Separate package: C:/Users/james/Tools/GodotJS-development/dist-24.55. Previous builds preserved.
Packaged resize/edit/save tests passed for orc and elf: GRAPH_BEHAVIOR_RESULT PASS, exit 0, empty stderr. Resize signal grows both dimensions and the inline viewport; user corner-drag visual acceptance pending.

DEV-JS-24.56: User-directed node organization. Encounter and lore fields now live in a standalone editable, resizable Encounter Data node. Size and Occupied hexes move into the root; Combat & defenses moves into Characteristics & classes. Subtype and fly/swim/climb/burrow/maneuverability controls are hidden. Original creature paths and all saved values remain intact; no combat rules changed. Previous builds retained. Review launcher: C:/Users/james/Tools/GodotJS-development/dist-24.56/Launch MOB Graph Editor.cmd.
Packaged 24.56 tests: field ownership/absence checks, editing, undo and full save/reopen passed for orc and elf. GRAPH_BEHAVIOR_RESULT PASS, exit 0, empty stderr. Visual review remains with user.

DEV-JS-24.57: Exclusive Character OR MOB characteristics. Character displays Maximum HP/classes; MOB displays Hit Dice and original-JS live HP range. Switching records fixed/roll policy atomically; outbound graph drafts enforce that policy, preserving inactive HP, classes and dice. No hybrid selector. Removes duplicate Species/Morale controls; labels XP by type. AI node retains alignment with nine selectable AD&D alignment values (legacy unspecified retained until edited), hides its identity heading/description/languages and natural attacks/traits/spells without deleting saved data. THAC0 and saves remain explicitly authored in this first interface pass; automatic derivation is not implemented. Previous packages preserved.
Validation: packaged Character/MOB UI, policy, live HP range, inactive-value preservation, undo and save/reopen tests passed for orc and elf; exit 0 and empty stderr. Existing test-workshop-hit-points.mjs passed, including one-time generation. Review executable: dist-24.57/Launch MOB Graph Editor.cmd. User visual review pending.

DEV-JS-24.58: Removed Abilities and Notes controls from both Characteristics layouts at user request. Saved stats.abilities and stats.notes remain intact. Diff checked; packaged export passed. Previous builds retained.

DEV-JS-24.59: Live Characteristics calculations with adjacent signed numeric adjustments and a Strength 18 percentile input (0 means ordinary 18; 100 means 18/00). Original Strength/Dexterity functions are copied unchanged into ability_rules.mjs; class saving bands are imported from original mob-class-rules.mjs. Class THAC0 formulas parity-tested for supported classes through level 20; multiclass takes best base THAC0/save. MOB HD uses DMG creature THAC0 and warrior saving bands; humanoid MOB THAC0 remains authored with an explicit warning because MOB mode has no class. Manual THAC0/save override selectors retain authored values. Signed adjustments add to numeric targets (negative improves AC/THAC0/save targets). Raw values and modifiers persist separately under characteristicRules; native combat resolves them once, without baking them into saved base stats.
Native bridge now includes Strength hit/damage and exceptional Strength, removing its former STR=10 restriction. Existing Dexterity missile/defensive paths remain single-applied; resolved AC is shared with the node. Effective ability scores feed encumbrance. Conditional Wisdom mental-save and Constitution-based racial bonuses are displayed separately and carried as conditional metadata; they are not blindly applied to all saves and this pass does not implement spell-event consumers. Character HP remains explicitly authored, not rerolled or automatically changed by Constitution.
Sources: original adventure-party.js strengthMods/DEXTERITY_TABLE; original mob-class-rules.mjs saving bands. DMG creature THAC0 table https://naggaroth.daerma.com/2e/corerule-page=DD00398.htm.php.html and saving rules https://naggaroth.daerma.com/2e/corerule-page=DD00457.htm.php.html. No browser runtime files changed.
Validation: test-graph-characteristics.mjs passed class parity, percentile boundaries, native attack/defense integration, no source mutation and repeated-resolution checks. Source Godot UI tests passed for both orc and elf. Separate package dist-24.59 preserves previous executables; visual acceptance remains with user.
Characteristics now uses a corner-resizable scrolling body to keep the additional controls within the graph. Packaged rules modules are explicitly included in the portable Workshop service.
Final packaged UI tests passed for orc and elf, including live percentile/modifier writes, exclusive type policies, undo and save/reopen; exit 0, empty stderr. Inspected final Characteristics screenshot after constraining node size. Conditional save metadata is not a claim of spell-consumer coverage.

DEV-JS-24.60: All six authored ability-score inputs now accept 3–25, with upper/lower overflow disabled. Effective calculation preserves 19–25, including exact Strength hit/damage rows and existing Dexterity table through 25. Exceptional Strength remains applied only at effective STR 18. Reduced effective Strength 1/2 penalties corrected for modifier/effect cases; authored scores below 3 are not selectable. This does not claim new consumers for every high-score PHB special ability. Previous packages preserved.


## DEV-JS-24.61: ability benefit audit

Authored ability inputs remain 3-25; effective scores can be reduced by modifiers. Original PHB 2e rules are used, not Dark Sun or Player's Option variants.

- Strength: melee hit/damage through 25 and 18 percentile bands are consumed by native combat. Original encumbrance capacities extend through 25; intermediate high-score encumbrance bands remain the existing interpolated policy. Door/bar checks are not native battlefield actions.
- Dexterity: missile hit and defensive adjustment are consumed. Reaction adjustment is available in the original table; it is not a universal initiative bonus. Thief skills are outside the current native combat test.
- Constitution: full HP bonuses, minimum raw class Hit Die rolls (20:2, 21-22:3, 23-25:4), system shock, resurrection survival, poison adjustments, and regeneration data. Original class generator now uses the higher HP bonuses/minimum rolls. Authored Character fixed HP is not rerolled or increased again. MOB authored HD remains its own HP policy.
- Native regeneration: one game minute per completed round; CON 20-25 restores one HP per 60/50/40/30/20/10 game minutes. No healing at initial round setup, no over-heal or revival. Fire/acid damage recorded through ability_recovery.damage is excluded. Existing physical damage uses this entry. Future elemental damage and healing owners must preserve/reduce unregenerable_damage appropriately. No new out-of-combat clock was invented.
- Intelligence: original wizard learning/level limits retained; language capacity and cumulative illusion-immunity level exposed.
- Wisdom: original mental-save adjustment retained; cumulative priest bonus slots corrected at 19 and completed through 25. Failure chances and cumulative named immunities exposed.
- Charisma: full reaction, loyalty and henchman table exposed. No automatic modification of a unit's own morale: loyalty belongs to a follower relationship.

Conditional poison, mental saves, spell immunities, system shock, resurrection and social values are rules metadata/display; the native spell/social action systems do not yet consume them. This is not a claim that those entire systems are implemented. The user deferred the spellcasting pass earlier. Dwarf/halfling poison adjustment uses their racial resistance, not an additional Constitution bonus.

Sources: PHB Tables 1-6, including https://adnd2e.fandom.com/wiki/Constitution_(PHB), https://adnd2e.fandom.com/wiki/Wisdom_(PHB), https://adnd2e.fandom.com/wiki/Intelligence_(PHB), https://adnd2e.fandom.com/wiki/Charisma_(PHB); high-CON footnotes cross-checked against the Revised PHB transcription https://pdfcoffee.com/playerx27s-handbook-revised-2e-unlocked-pdf-free.html.

Validation: test-high-abilities, test-graph-characteristics, test-cleric-phase-one, native ability_recovery_test, and packaged mob-graph-behavior-test. The historical test-mob-class-rules stops at missing data/mobs/orc-male-uniformed.unit-package.json; its preceding table/class assertions completed, but the complete test is not claimed as passing. Saved orc/elf fixtures remain unchanged. User visual acceptance remains pending.


## DEV-JS-24.62: animation card grid

The standalone Animations node contains a resizable, vertically scrollable grid: three weapon cards across, four when widened to 1480 graph units. Cards come from the original action-slot catalog, with Idle / Moving / Attack columns. Only explicitly saved assignments are displayed; empty slots remain blank, without showing fallback assignments. All saved variants remain visible. Clicking an assigned clip uses existing preview playback and sequence editing. Base Idle/Move, Death and other non-weapon slots remain below the weapon grid. No assignment data is rewritten and no Animation Book or new drag/drop workflow is introduced yet.

Packaged regression checks cover the saved orc and elf, three/four-column resizing, explicit/empty assignment counts, playback, nonmutation, existing save/reopen and undo. Visual acceptance is with the user.


## DEV-JS-24.63: simultaneous live animation cards

Each explicitly assigned clip now has a live unit viewport above its name. The card renderer uses the existing actor sampling, trim, speed, pose mode, model/equipment and Workshop lighting. It repeats demonstrations locally without changing stored loop flags. It does not add fallback assignments to empty slots or change equipment per weapon card: the current authored unit equipment is shown.

Identical assignments share a 160x200 viewport/actor. Visible previews update at 30 Hz; graph/scroll clipping stops sampling and rendering off-screen entries. Only one new viewport is built per update, and hidden entries are evicted when the pool exceeds 24. Geometry and animation resources are shared. The optional preview-only actor setup skips combat death-support scans, projectile warming and snow contact preparation; ordinary combat setup is unchanged.

Regression checks verify multiple advancing skeleton poses, sharing, scroll-out pause/scroll-in resume, orc/elf saved-data preservation, resize, undo and save/reopen. The elf fixture has only five populated action categories; tests scroll to its actual assigned slots rather than substituting fallbacks. Packaged Orc Warrior measurement: 10 active distinct previews, 0.594 ms p95 CPU sampling and 9.001 ms p95 frame interval in this local RTX 3070 run. This is not a hardware-independent performance guarantee. User visual acceptance remains pending.

## DEV-JS-24.64: Animation Library book and drag/drop

The standalone graph toolbar now opens a movable Animation Library panel. It has Current unit, Kevin's Library and Shared library sources, text search and twelve-entry pages. Drag its title to reposition it; Close hides it without changing assignments. Clicking an entry previews it; dragging it onto an Idle, Moving or Attack area assigns it. Drops onto Death append a variant; other slots replace their assignment and support Undo/Redo. Empty slots remain blank until assigned.

Main animations excludes sideways/diagonal/strafe/backward locomotion and [RM] root-motion variants. Those remain accessible in Optional movement: the current Kevin catalog has 595 main and 384 optional entries, with no source deletion. Forward locomotion, hit reactions, attacks and non-root-motion turns remain in the main section. Existing authored assignments are preserved even when their source belongs to the optional section.

The book reuses the original library importer, retargeting and portable assignment schema. Catalog browsing loads metadata, not every animation. New clips use the existing incremental skeleton-compatible installation; the established full-preview fallback remains for unsupported bindings. Repeated selections reuse the imported clip during the session. Live card previews now receive the incrementally installed animation library instead of retaining the older scene's animation set. Imported source files and prior saved versions retain the existing Workshop archive behavior.

Focused checks cover filtering/pagination, search, a new Kevin import, incremental model retention, advancing card poses, undo/redo, save/reopen, current-unit reuse, panel lifecycle and an actual injected mouse drag onto a Moving slot. Tests use isolated Workshop libraries, leaving saved Orc/Elf units unchanged. User visual acceptance remains pending.

Packaged validation: DEV-JS-24.64 completed GRAPH_BEHAVIOR_RESULT PASS, exit 0 and empty stderr, including the fullscreen (2x UI scale) mouse drag. The test transforms injected mouse coordinates and raises the animation node before dropping so overlapping graph nodes do not intercept it. Local first import: 2.276 s; repeated lookup: 29 microseconds. Frame delta during import: 7.14 ms p95, 56.4 ms maximum in this run. These are local observations, not a claim of zero stalls or hardware-independent performance. Orc live-preview sampling: 0.511 ms p95; Elf: 0.335 ms p95. Export passed without warnings/errors. Package: C:/Users/james/Tools/GodotJS-development/dist-24.64. No repository push.

## DEV-JS-24.65: compact library filters and graph-only workspace

Library text is 11 logical pixels instead of 14, with 30-pixel rows instead of 38. Male/Female (plus all and unspecified) and attack-type dropdowns sit above search. They combine with source, optional-movement grouping and search. Classification uses the original animationSex/animationAttackType functions through the existing GodotJS bridge; only small metadata records cross that bridge. No animation assets or saved assignments are changed by filtering.

At the user's request, the right preview/ruler/timeline/properties dock is hidden, along with its Inspector and Animation sequence toolbar access. Its actor source remains alive for in-node previews and incremental clip installation. The graph uses the freed horizontal space. Explicit graph refresh now cancels an already pending refresh, preventing a second rebuild from replacing drop targets during immediate follow-up interaction.

Validation: original 87 timeline fixtures passed. Packaged focused library checks passed with exit 0 and empty stderr: smaller font, hidden dock, male/female filtering, combined female/one-handed filtering, reset, optional grouping, import, advancing animation preview, undo/redo, save/reopen and actual fullscreen mouse drag. Screenshot inspected. Package: C:/Users/james/Tools/GodotJS-development/dist-24.65. Local only; visual acceptance pending.

## DEV-JS-24.66: tightly fitted animation library

Library text is reduced to 9 logical pixels. Buttons and inputs use 1-pixel vertical padding, 3-pixel horizontal padding, and containers use 1-pixel gaps. Clip buttons shrink to their measured text width (capped at 300 logical pixels with wrapping) instead of filling a wide fixed rectangle. Fixed 30-pixel row heights are removed. The panel starts at 320 by 340 instead of 440 by 600, with reduced outer padding. Source/sex/attack filtering, pagination, preview and drag payloads are unchanged.

Packaged focused library regression passed with exit 0 and empty stderr, including filters, live previews, save/reopen and fullscreen drag/drop. Screenshot inspected; user accepted the denser layout ('Much better!').

## DEV-JS-24.67: per-set weapons, default layout and preview angle

Weapon Library adds all 15 held weapons labelled 1.0 plus **1.0 Orc Shield**. The shield retains `shield-orc`, its geometry, rules and saved fittings. The compact movable book supports search and drag/drop. Drop on a set/animation area for the primary weapon (shield items choose Shield), or on its explicit Weapon, Off or Shield target. Empty slot clears that target. The set's Idle, Moving and Attack previews share the chosen equipment; other sets retain their own choices. Two-handed weapons clear the other hand, and unsupported combinations are rejected.

Selections persist in `draft.animationSetEquipment`, with undo/redo and save/reopen. These are animation-preview equipment choices, not changes to the unit's combat inventory or authored loadout. The original per-item fitting store, hand calibration and production attachment bridge supply the transforms. Preparation runs through the existing asynchronous Workshop service, reusing the actor/animation resources instead of reconverting the model. Flail selections bake the assigned set clips through the original physics implementation. Prepared results are cached during the editor session.

The new default graph arrangement follows the user's reference: root identity left; AI Behavior, Encounter Data and Characteristics stacked alongside; fully expanded animation sheet in the middle; remaining category nodes to the right. Node positions and dimensions persist in `mob-graph-layout-v2.json`; the older layout file is retained. The live card cameras now look down at approximately 35 degrees, with a slight left-facing three-quarter presentation. The accepted compact library font/padding remain unchanged.

Validation: all 16 equipment entries produced existing assets and finite attachment matrices without mutating the source draft; three flail clips baked. Source and packaged weapon tests passed, including actual mouse drag, independent sets, original loadout preservation, undo/redo, save/reopen, Orc/Elf fitting, moving poses, full node heights and non-overlapping default columns. Packaged first preparation was 874 ms on this machine. Screenshot of default layout and live equipment inspected. Package: `C:/Users/james/Tools/GodotJS-development/dist-24.67`. Visual acceptance remains with the user.

Historical browser test limitations: `test-studio-equipment.mjs` stops at its obsolete 32-entry expectation (current catalog has 46); `test-equipment-library.mjs` requires missing `data/mobs/orc-male-uniformed.unit-package.json`. These were not changed to conceal failures. The focused new asset/behavior tests use the current saved Orc and Elf packages. Browser runtime graph regenerated and verified at R238C505 for the shared shield label change. No push.

Packaged animation-library regression also passed (filters, optional grouping, incremental import, cached reuse, playback, undo/redo, save/reopen and fullscreen mouse drag). Both packaged runs exited 0 with empty stderr.

## DEV-JS-24.68: idle/movement filters and red assignment removal

The Animation Library now has a compact animation-type selector below the existing weapon/attack selector: Idle / stances, All movement, Walking, Jogging, Running and Sprinting. These combine with weapon family, sex, source, search and Main/Optional movement. Existing source clips and optional directional/root-motion grouping remain intact. Shared entries are classified from their labels as well as loaded clip names; Kevin display names supply the specific shield/pole intent where the generic source name omits it. Authored classifications are retained, with shield-running identified explicitly as Shield. The shared library contains a dedicated UAL1 Jog FWD; the current Kevin catalog has no separately named jog. Weapon-specific examples include one-handed running, one-handed shield running, two-handed pole running, Great Sword Walk and Sword And Shield Run.

Each assigned animation has a red Remove animation button at the bottom of its slot. It removes that assignment only, preserves the source clip and other slots, supports Undo/Redo, and persists through Save/reopen. Empty slots stay blank. Rebuilding nodes now restores their saved dimensions before deferred sizing so assignment changes do not collapse the user's expanded sheet.

Validation: source filter/removal/drag tests passed. Targeted metadata cases covered shared jogging, shield running, pole running, great-sword walking, sprinting and non-movement hit reactions. Packaged checks include Idle + one-handed, Walking + unspecified, Running + Shield, Running + polearm, Sprinting + unspecified, shared jogging, filter reset, removal, source retention, Undo/Redo, save/reopen, retained sheet height, incremental imports and actual fullscreen animation drag/drop. Runtime graph regenerated and verified at R238C506. Package: C:/Users/james/Tools/GodotJS-development/dist-24.68. Local only; visual acceptance remains with the user.

Final packaged regression: GRAPH_BEHAVIOR_RESULT PASS, exit 0, empty stderr. The full initial sheet height is also retained across rapid assignment edits, removal, Undo/Redo and save/reopen; transient layout dimensions are excluded from saved layout writes.

## DEV-JS-24.69: movable Flail Simulator

The graph toolbar and Flail simulation node now open a standalone movable panel, styled like the libraries. It lists the MOB's assigned animation ranges and provides chain length (0.25–1.2 m), head mass (0.25–8 kg), Simulate, Play/Pause, Restart and a scrub timeline. The panel owns a larger isometric preview, stops sampling when paused, and frees its viewport when closed or when the selected MOB changes.

Simulate prepares a temporary fitted flail using the original per-item fitting/hand-calibration and equipment bridge. It runs the original `bakeFlailLoop` and body-contact code on the selected animation range, then uses the existing native articulated flail presentation. It does not change the authored equipment, assignments or draft tuning. Apply to MOB writes tuning through the existing undoable edit path; Save draft persists it. Existing bakes retain their signatures, so changed tuning makes them stale rather than silently relabeling them as current. Combat continues to prepare its own original bakes. This is the current unit/assigned-animation simulator; the original browser's standalone canned-motion lab and gizmo remain preserved.

The equipment preparation service accepts one explicit preview assignment, avoiding collisions between multiple trimmed ranges of the same source clip. Flail preparation cache keys now include tuning, so card previews regenerate after a tuning change. Source verification passed: articulated head motion, finite positions, changed physics frames with changed tuning, no implicit draft changes, Apply/Undo/Redo, save/reopen and panel lifecycle. First simulation was 1.238 s locally. Source debugging logged a busy port 9229 from another process, but the gameplay test completed successfully; no unrelated process was stopped.

Package: C:/Users/james/Tools/GodotJS-development/dist-24.69. Previous packages remain intact; no push. Visual acceptance remains with the user.

Final packaged validation: GRAPH_FLAIL_RESULT PASS in DEV-JS-24.69 (exit 0, empty stderr). Shared equipment regression passed all 16 items, including three flail clips. Initial simulation measured 1.103 seconds in this run. Tuning apply, undo/redo, save/reload and panel reopen passed. Package remains local pending user review.

### DEV-JS-24.70: flail orbit and collision envelope

The Flail Simulator preview now supports left-drag camera orbit with bounded vertical tilt. The camera moves independently of the authored pose and baked physics. Show envelope displays three cyan great circles centered on the animated flail head. Envelope radius (cm), 1–50, edits the actual spherical collision radius, not the rendered weapon geometry. Simulate rebuilds contact-aware motion; Apply to MOB then Save persists the tuning. Old records without a radius retain 15 cm. Native and browser flail contact consumers accept the same optional setting; legacy saved records remain valid. Native death grounding uses the collision radius in the same metre-to-model space as the bake.

Source and packaged --only-flail passed: drag changes camera without changing frames, envelope follows head, visibility toggle, radius doubling doubles the envelope, radius alone changes baked collision results, tuning apply/undo/redo/save/reopen. Original loop/contact, saved-bake compatibility, native eight-action bake integration and corpse settling regressions passed. Packaged test exited 0 with empty stderr; initial simulation 1.132 seconds on this run. Screenshot inspected for visible head envelope. Runtime graph R238C507 verified. Local review package: C:/Users/james/Tools/GodotJS-development/dist-24.70/AdventureParty.exe. No push.

### DEV-JS-24.71: body envelopes and damping

Flail Simulator displays the original solver's animated collision capsules, with the selected body segment highlighted yellow. Select a torso/head/shoulder/arm/hand/leg/foot region and set Radius % (10–200%; 100 is the original mesh-fitted radius). Endpoints still follow the authored bones. Body envelopes can be hidden independently of the flail head envelope. Diagnostics are sampled from the actual bake and transformed through the actor's model space, not independently estimated native shapes. Diagnostic capsule frames are requested only by this simulator and are not stored in the MOB or ordinary combat descriptors.

Motion damping multiplier (0–10, default 1) scales the original velocity drag independently of mass. Higher settings reduce residual swing. Zero removes this drag but retains original collision response. Neither the character mesh nor weapon geometry is resized. Simulate rebuilds motion; Apply to MOB then Save retains bodyScales and damping. The shared browser/native bake paths consume both settings; omitted fields preserve previous behavior. Existing stored bake data is retained, with tuning changes invalidating signatures as before.

Source and packaged --only-flail passed: actual capsule rendering, toggling, a 50% torso-radius edit with adjacent envelope unchanged, damping-only motion change, draft isolation, apply/undo/redo/save/reopen plus prior orbit/head-envelope tests. Deterministic pendulum regression verifies reduced late motion at higher damping and exact default-damping equivalence. Original contact/loop, nine legacy saved-bake compatibility, native eight-action integration, and corpse settling tests passed. Runtime graph R238C508 verified. Packaged test PASS, empty stderr, initial simulation 1.080 seconds in this run. Screenshot inspected. Local review executable: C:/Users/james/Tools/GodotJS-development/dist-24.71/AdventureParty.exe. No push.

### DEV-JS-24.72: graph Equipment Fitting panel

The graph toolbar and Equipment fitting node open a dedicated movable panel. It contains main/off-hand, shield and back equipment selectors, an animated viewport, clip selection, timeline/playback, camera orbit/zoom, and the original fitting controls: move/rotate handles, local/world axes, snapping, close-up, numeric transforms/size, fit undo, reusable hand calibration, primary finger/wrist pose, quiver bundle controls and Kevin bow setup. It uses the existing graph actor and original fitting adapter rather than launching the legacy Workshop. Closing restores the source viewport and disables handles. Numeric fields are compact rows. Fitting edits save through the original per-item store; switching weapons retains prior fits. Undo fit now checks both MOB and item so it cannot overwrite a different item's fit.

Kevin auto-fitting remains the original reference-weapon-fit.mjs anatomical palm calculation and extracted handProp transforms. Its supported 1.0 mappings are axe, shortsword, longsword, spear, voulge-guisarme and longbow. New unsaved fits automatically use this baseline through the existing equipment service; existing authored fits remain authoritative until Auto-fit from Kevin reference is chosen. Reusable calibration is applied by the existing equipment path. Original two-hand solving and bow timing are retained, without inventing reference data for unsupported equipment.

Initial source Orc/Elf checks passed live transform versus source rebuild, reference-fit equality/undo, calibration, independent left-hand mounting, save/reopen, per-item restoration and panel lifecycle. Original native fitting regression passed calibration inheritance, archive preservation and reset isolation. Source Kevin spear/polearm reference test passed its expected contact cases; AttackPolearm02/04 still report animation-specific support-hand review (existing source behavior, not claimed solved here). Flail panel regression passed after the integration. Runtime JavaScript unchanged, R238C508 retained. Local-only review package planned at C:/Users/james/Tools/GodotJS-development/dist-24.72.

Final DEV-JS-24.72 validation: GRAPH_FITTING_RESULT PASS in source and packaged executable; packaged stderr empty. Added projected-axis drag/undo and panel screen-bounds checks. Corrected wrapped selector captions after screenshot inspection; final panel screenshot is readable and fully on screen at 1280x720. Package export passed. The graph-specific changes are committed separately from concurrent terrain/movement-lab work; their files were not edited or staged by this task. No push.
