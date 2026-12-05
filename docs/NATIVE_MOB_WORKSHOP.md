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
