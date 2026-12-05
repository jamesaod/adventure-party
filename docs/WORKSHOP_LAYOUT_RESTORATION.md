# Original MOB Workshop restoration — DEV-JS-19

The user rejected DEV-JS-18's native Workshop redesign. Preserve the original
browser layout, workflow, placement, labels and behavior. Generic native tabs and
recursive property forms are not an acceptable migration. No new categorization
or redesign is authorized. The browser HTML/CSS/JS is the specification.

## Current state

`native/godot/mob_workshop.gd` now opens `workshop_layout.gd` in the main menu.
The previous native entry is preserved as `mob_workshop_legacy.gd`; the original
browser HTML/CSS/JS and source assets are unchanged. DEV-JS-19 is packaged locally.
This completes the migration queue below; user visual acceptance remains separate
from automated source-parity and interaction checks.

Restored implementation:

- Original six stages and order, contextual left/right panels, central preview,
  top model library location, footer draft actions and Back/Next navigation.
- Original preview visibility: hidden in Inventory and Spells, retained in the
  other four stages. Stage changes do not recreate the preview world.
- Identity/morale in Model; hand refinement in Equipment; creature definition and
  design notes at Stats right; magic defenses/AI at Spells right; inventory at
  Inventory right. The original creature field declarations generate the native
  field schema without renaming or regrouping.
- Original catalogs, class/HP/trait/spell/loadout authoring controls, source
  readiness and sample generation through the existing service.
- Grouped animation assignments, original idle-pose and death-loop semantics,
  numeric attachment offsets, and quiver settings stored in the original Back fit.
- Source validation now normalizes legacy drafts before returning UI data.

## Earlier parity checklist (superseded by the verified status below)

- Gallery now has static 240×280 source-pose thumbnails, serial rendering,
  horizontal drag/arrow browsing, keyboard focus and selected-card state, with
  separate Load action. Skinned bounds use baked source-pose geometry; raw mesh
  bounds produced blank cards and were corrected. Exact lighting parity and lazy
  visible-card loading remain. Source model import (including FBX) also remains.
- Resume-saved-edits toggle vs published version, safe import identity handling,
  complete draft restore behavior, Character/Synty navigation destinations.
- Finish animation browser visual/pointer acceptance. Loaded-clip drag/drop handlers,
  including invalid-source rejection and original assignment semantics, are wired.
  Lazy shared/Kevin loading,
  original retargeting and the Tailored default are now connected. Filtered selector mapping,
  category counts, invalid-category reset, tailored sort lock and empty-selection
  preservation now match the original loaded-clip browser behavior.
- Complete real-actor interaction checks for the graphical timeline and bow
  sequence editor, including numeric-edit synchronization and pointer dragging.
  Source extents, trim/event clamping, source/playback mapping and composition now
  use the original JavaScript functions; the native adapter draws and handles input.
- Bow sequence setup/reference grip/undo, local/world move/rotate gizmos and snap,
  quiver bundle handles/pickup marker, palm marker, live hand/appearance previews,
  flail panel in its original shared playback location.
- Exact HP radio/dice subcontrols, original
  calculated report formatting and continuously refreshed readiness.
- Original paper texture, preview ground grid and responsive scrolling. Check all
  six stages at wide and smaller windows with a loaded real actor. Structural
  placement tests do not establish visual or interaction parity.
- Wire `mob_workshop.gd` to the restored view only after those checks; run existing
  packaged roundtrip/fitting tests, package, then retain the checkpoint.

## Tests run

- `node scripts/test-native-workshop-timeline.mjs`: 57 original timeline fixtures,
  exact bow-composition animation data (excluding generated UUID), and isolation
  of preview edits from assigned combat clips.
- `node scripts/run-godot.mjs script res://workshop_timeline_test.gd`: all 57
  browser fixtures matched in embedded V8; native keyboard trim/event handles,
  source-ruler stability, edit-point seeking and pause-on-seek passed.
- Stage/layout source and native tests rerun after timeline integration: passed.
- Gallery checks cover visible model pixels for every catalog card, selection
  preserving draft data/dirty state, and End-key navigation. Internal screenshot
  confirms all six models appear. Page-level scrolling now makes the footer
  reachable without shrinking the preview; responsive column breakpoints remain.
- Native checks now verify footer reachability, empty-filter selection preservation,
  sorted-selector source indices and no draft dirtying from browsing. Embedded V8
  matches 87 source fixtures (57 timeline and 30 animation-filter cases).

- `node scripts/test-workshop-layout-source.mjs`: original module labels/order,
  exact creature field groups, original read-only readiness, no generic forms.
- `node scripts/run-godot.mjs script res://workshop_layout_test.gd`: native stage
  placement, preview lifetime/visibility, field edits and save preservation.
- `node scripts/test-native-workshop-rpc.mjs`: list/open/edit/save/build/activate,
  ZIP export/import and stale revision checks.
- Internal render inspected at 1280×720; fixed horizontal button/checkbox sizing
  that squeezed the preview or pushed the footer below the window. This was an
  empty-preview layout check, not full actor/interaction visual acceptance.

No browser source/assets were overwritten. No package, publication, push, or
release revision was made for this unfinished restoration.

## Shared and Kevin library loading — 2026-12-03

Completed within the staged Workshop:
- Both original catalogs are read independently (31 shared entries including the
  two original locomotion additions; 979 Kevin entries). Missing-library errors
  are surfaced without dropping the other catalog.
- The original source selector exposes unloaded entries, merges imported entries,
  preserves Tailored labels/default, and imports on first selection. The original
  hidden Kevin batch panel remains hidden. Load shared animations imports the
  shared catalog without assigning actions.
- Kevin uses retargetKevinClip, masked overlays, levelBowDraw, original metadata
  and version rules. Upgrades retain IDs and assignments. Shared imports use
  prepareStudioAnimations, restoreAnimationSkinBindPose when specified, original
  per-entry retarget mode and actionProfiles. Bindings use original unique node
  names. Source bytes are retained in the project animation-sources archive.
- Failed imports and stale requests do not change the project head. Pending edits
  and action assignments survive successful imports. Native selection rebuilds
  and plays the imported source clip. Original contextualAssignment supplies
  saved preview ranges; new clips reset preview defaults.
- Package preparation includes both catalogs and their referenced source files;
  no standalone package was built in this pass.

Verification: test-native-workshop-library.mjs passed full fresh-draft shared
batch loading, exact original Kevin track comparisons for full-body, masked and
bow cases, duplicate reuse, version upgrades, failed-import atomicity and stale
revision checks. workshop_library_test.gd passed real native lazy selection,
import, actor preview and repeated selection for both libraries. Layout tests and
87 embedded browser comparison cases passed again. These tests do not constitute
visual approval of every Kevin motion on every model.

## Assignment and inventory interactions — 2026-12-03

Loaded animation rows expose the original clip MIME payload; unloaded library
motions do not drag until imported. Original-position assignment slots accept
only clips on the current MOB. Dropping the current clip preserves edited trim,
speed and markers; other clips are selected first. Death appends a non-looping
variation. Casting targets use the same assignment path. Tests invoke the native
drop handlers; full pointer-based visual acceptance is still outstanding.

Always-carried inventory locations now enforce the original renderInventory
hand-conflict rule with ITEM_CATALOG. Two-handed items occupy both hands;
rejected moves restore the selector without mutating data or dirtying the draft.
Probability-loadout rules were not changed. Native tests cover both directions
of two-handed conflicts and moving an item after freeing a hand.

Closing from a non-Model stage now frees the detached existing-MOB picker.
The expanded native layout test exits without the resource-leak warnings that
this stage transition exposed. All assignment/drop/inventory checks pass.

## Extended restoration and verification — 2026-12-03

Implemented in the staged view, using original source functions:

- Exact fixed/roll/range HP controls and dice fields, inactive-field disabling,
  automatic original readiness and equipment/stat reports without rebuilding inputs.
- Live hand corrections from original createHandPose (separate service), restored
  before each pose sample to prevent accumulation; neutral appearance restores
  source materials and excludes equipped objects.
- Original reference grip and reference-bow setup with scoped undo; local/world
  move/rotate handles, snapping, live numeric transforms and scale. Escape rolls
  back a handle drag while preserving numeric-control dictionary bindings;
  release outside the viewport ends the drag. Close waits for pending hand work.
- Original flail authoring bake rows, signatures, body contacts, loop/recovery
  behavior, record schema and simulator tuning exchange. Preview checks current
  signatures; edits restore the ordinary preview instead of retaining stale bakes.
- Original blue paper, ground grid, responsive columns and independent scrolling.
  Gallery supports all six original model up-axis conventions.
- Unsaved preview no longer saves implicitly. Resume-local versus published open
  is explicit; published reads preserve local edits. ZIP identity comes from the
  archive, with confirmation for replacing an existing native project.
- FBX conversion retains the original bytes in immutable storage and keeps all
  skeleton bones when exporting the runtime derivative. Original archer roundtrip
  retains 1 mesh, 65 bones and 1 texture; posed deformation is verified below.
- Character/Synty and flail lab navigation opens the original browser tools through
  a restricted local server. These tools have not themselves been rewritten native.
- Quiver calibration runs original atPickupPose and the original pickup manager.
  It preserves supported-weapon rules, bone-relative attachment and bundle offsets.
  Native preview now renders the original sampler's arrow/quiver transforms,
  carry/draw/release visibility, automatic quiver asset and pickup/contact markers.
  Graphical bundle handles and immediate updates are now validated below.

Passing checks in this pass:

- Native layout suite: stage placement, gallery, HP fields, reports, responsive
  layout and save preservation.
- Native library suite: shared/Kevin lazy import and playback, repeated selection,
  live hand non-compounding/reset, appearance isolation and equipment fitting.
- Native fitting pointer suite: actual pointer capture/move, Escape rollback,
  numeric scale after rollback and clean shutdown.
- Native drag/drop suite: actual pointer drag of a loaded clip, drop over child
  label content, and rejection of unloaded clips. Earlier failed test runs were
  traced to a signal connection accidentally placed inside a test lambda.
- Timeline suite: 87 source comparisons plus actual pointer trim and keyboard input.
- Node RPC roundtrip, original flail bakes/save/reopen, shared/Kevin source-library
  comparisons, local browser-tool server, and deterministic quiver calibration.
- Native FBX source-preservation and mesh/bone/texture roundtrip check.
- Native quiver test: automatic source asset, physical transforms, pickup/palm
  markers, original selected-arrow visibility and clean shutdown. Source sampling
  is 60 Hz with native transform interpolation. Main playback now resolves stable
  clip IDs even when the Model-stage selector has been destroyed.

## Final validation and local package (2026-12-03)

- Bundle pointer handles, Escape rollback, original ±1 m translation limits,
  immediate numeric synchronization and asynchronous original-source resampling pass.
  Pickup/palm markers, original dynamic string transforms and bow morph sampling
  are connected. Other weapons expose the original grip contact marker.
- Live main/off-hand fitting matches fresh source builds. A real discrepancy was
  corrected: edits now transform the original grip socket, preserving the exported
  asset-root offset. Reference-bow setup/undo restores fit, assignment and back data.
- Original noon ambient/hemisphere values are extracted from the browser helper.
  The native shader reproduces its diffuse equations (maximum sampled linear RGB
  error 0.00220). Godot ACES remains an engine adaptation, not a pixel-identical
  promise. Procedural material overrides and the neutral floor are handled.
- Shared/Kevin lazy loading, retargeting, repeat selection, assignments and hand-pose
  reset/non-compounding behavior pass. Native saved-flail playback agrees with the
  original baked offsets; all six source-baked combat actions pass.
- FBX skinned deformation: four articulated poses, maximum vertex error 0.00000434.
  Animated FBX derivative: five sampled poses, maximum transform error 0.000000922.
  Original bytes are unchanged. Animation-only glTF exports represent unskinned
  bones as ordinary animated nodes, which the comparison explicitly accounts for.
- All six loaded stages at 1600×1000 and 900×800 retain the actor; internal captures
  inspected for layout. Original stage placement, responsive behavior, pointer
  drag/drop, 87 timeline fixtures and save preservation pass.
- Node gates pass for source layout, timelines, libraries, RPC, fitting, flail,
  browser tools, imports, project roundtrip and quiver sampling.
- Standalone fitting and open/edit/save/reopen/preview/scrub/activate/battlefield/
  return-to-Workshop/teardown tests pass. Original creator/lab routes use the bundled
  Node runtime. These linked browser tools are preserved, not rewritten native.

Package: `C:/Users/james/Tools/GodotJS-development/dist/AdventureParty.exe`.
Keep its PCK, `workshop` and `fallback` folders together.
Rollback: `C:/Users/james/Tools/GodotJS-development/checkpoints/DEV-JS-18-before-workshop-20261203`.
The complete prior package was copied; executable/PCK SHA-256 equality verified.
External snow helper and JS-EVAL-11 remain unchanged. No remote publication.

Export issue resolved in DEV-JS-19.1: named Workshop class adapter plus the
recorded editor-only V8 resource-generation scope fix. Two empty-cache exports
pass without warnings/errors; see GODOTJS_DEVELOPMENT.md for reproduction.

Packaged-only shared/Kevin library batch, duplicate/version handling, model import
and animation preview tests also pass using bundled Node and packaged assets.
The original FBXLoader reports unsupported shininess/reflection maps for its shared
fixture, as in the source importer; this is not a new native conversion failure.

## 2026-12-03 equipment selector and package safety repair

Equipment selectors now hold a pending selection separately from the authored draft, so the RPC saves the old attachment fit under the old item before switching. Successful changes rebuild the preview immediately and restore playback position/action. Native selector regression covers off-hand addition, removing both hands, restoring the main weapon and its saved fit. User drafts were not reset.

Package generation refuses to proceed when an executable in the target distribution directory is running; verified with a controlled live process. Invalid UTF-8 shader reads in the reported broken Workshop are consistent with replacing its PCK while it was open. This diagnosis is not evidence of draft corruption. Standalone Workshop open/edit/save/reopen/preview/scrub/activation/scene transition regression passed after rebuilding.

## 2026-12-04 native readiness and Orc loadouts

Review now shows native blockers and remaining AI/morale/racial/animation limitations separately from original authoring readiness. Enabled loadout objects are normalized with the original validator rather than tested as arrays; unsupported hand configurations, missing weapon fits and invalid weights are rejected. Strength outside the currently supported derivation is explicitly blocked.

Combat compilation uses original normalizeWeaponLoadouts/sampleWeaponLoadout to prepare each weighted inventory and matching attachments. Each spawned unit selects one prepared definition once, with seeded cumulative weights. The published Orc's 50/50 flail/shield and axe/shield options include AC 5, shield defence, source fits, original shield/flail action slots and flail frames. The spare flail remains inventory. Preview stays on the authored fitting selection; activating a complete draft carries loadouts through checksum-validated dynamic generation loading. Local Orc idle assignments were not repaired or reset automatically.

Validation: source probability boundaries, immutable source input, invalid-weight reporting, saved fits/compiled action/shield/flail checks; 100 native seeds (101 flail / 99 axe), real actor attachments and dynamic generation loading; original Workshop RPC regression; strict camera, physical combat/ranged/timing and snow parity gates. Standalone export completed without errors. Preparation now excludes the source .godot cache and preserves source timestamps, preventing stale UID-cache replacement and unnecessary repeated asset imports. Original browser files and user drafts are unchanged.

## 2026-12-04 elf weapon parity and death variants

The native combat bridge now calls the original racialWeaponBonuses for melee as well as missile weapons. Saved elves receive the source +1 hit/+1 damage for swords and bows, with no bonus for dagger/axe. Switching uses the selected weapon definition, so bonuses do not accumulate or persist onto another weapon. Race identity is carried into the combat definition; sleep/charm resistance remains explicitly pending the spell pipeline.

Builds export all resolved death assignments with distinct action keys and original trims/speeds. Actor selection matches the original uniform death/fall choice and retains it throughout a fall. Non-death selection remains the original first-resolved-assignment behavior. Each death variant has matching cached final support/geometry; the selected assignment controls result holds, water timing and pose playback. Flail frames are baked for each death variant and alternate weapon, including original corpse settling. Shared definitions/aliases remain isolated. Incomplete Workshop previews preserve the prior fallback.

Tests: original racial matrix across saved elf/orc/mage drafts and bow/sword/dagger/axe; original selector boundary and repeated/new-event checks; native sampled bone poses, stable choice, support geometry and shared-data isolation; +1 hit threshold and +1 damage resolution; repeated live weapon switches with source socket parity and no budget/ammo refill; corpse placement with clean worker shutdown; main camera/snow/combat gates. Packaged variant/racial and Workshop workflow smoke tests passed. User saved drafts and original browser implementations were not changed.

Build preparation also normalizes three unsupported Godot 4.7 import keys only in the generated 4.6 project, preserving supported settings and source sidecars. This prevents restoring obsolete keys and forcing repeated model imports on every export. Strict export checks remain enabled.
