# External source asset archive

Original authoring files and full source audio are stored in the owner's Proton Drive folder, Adventure Party Asset Archive, under Full Repo Backups/adventure-party-20261122-110700/repo. Relative paths are preserved. ARCHIVED_SOURCE_FILES.json records every removed file, its length and SHA-256 checksum.

To rebuild an asset, copy the required file from that archive back to its original repository-relative path and verify its checksum against the manifest. Restored source files are ignored by Git. For example, restore assets/source-equipment/orc-shield/source.zip before running scripts/convert-orc-equipment.py. Character build scripts likewise need their source exports restored. Restore tools/bow-sound-picker/originals for original-recording access; audition clips remain included.

Runtime models, textures, playable audio, animation carriers, licenses, provenance, scripts and required test fixtures remain in Git. Large Workshop JSON packages remain runtime dependencies and have not been removed. Never identify an unused asset solely by its filename.

The full backup was verified locally; Proton cloud sync has not been independently verified. This cleanup removes files from the current checkout only. Existing Git history retains prior blobs; no history rewrite or force push is performed.

Future original archives, native authoring projects and full-resolution source exports belong in the external archive. Commit only required runtime derivatives and lightweight provenance. Verify source and archive SHA-256 hashes before removing local originals.

## Incremental backup policy — 2026-11-22
Every repository push must include a backup of new/changed project files to this Proton archive. Preserve the full baseline; store incremental revisions separately and do not propagate deletions. New generated source/reference assets, including four-view cards, must also be archived when created instead of waiting for a push. Verify copies with SHA-256. This policy is followed by the agent; no automatic file watcher or Git hook has been installed.

The battle axe card is now also stored at Current Source Assets/repo/assets/source-equipment/battle-axe-concept/battle-axe-four-view-white.png. Local source/archive SHA-256 matched. Proton cloud upload is not independently verified. Future replacements should retain prior versions rather than overwrite the only archived copy.

## Complete offline recovery — supersedes separate incremental restore
The existing full repo backup folder is maintained in place with current files. Transfer only changed/new files, retaining replaced files in Version History. Prior incremental folders are retained as historical checkpoints, but restoring the latest files must not depend on combining them. Keep a verified Git bundle alongside the full repo folder for recovery without GitHub. Preserve original assets and reference images independently of Git tracking.

Pending user instruction (29 November 2026): at the NEXT push, change the repo backup to a current mirror with one replaceable verified Git bundle, rather than accumulating timestamped history. Do not perform archive cleanup before that push. Preserve original authoring/source assets stored only in Proton. Existing Version History/older-bundle cleanup is deferred to that checkpoint.

## Current policy � 1 December 2026 (supersedes version accumulation)

At the authorized push, maintain the current tracked repository files in the existing full backup folder, and replace repository-history-current.bundle after verification. Do not create new timestamped history copies. Preserve original/source-only assets, Current Source Assets and ARCHIVED_SOURCE_FILES entries. Remove obsolete history bundles only after the current full-history bundle verifies. Historical working-file archives may contain source-only material: preserve those unless independently classified as redundant. Verify copied files with SHA-256; report local verification separately from cloud sync.
