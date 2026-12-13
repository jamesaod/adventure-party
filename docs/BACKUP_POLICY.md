# Adventure Party backup policy

Authoritative rule: the 1 December 2026 current-policy section in docs/ASSET_ARCHIVE.md supersedes version accumulation. This file operationalizes that rule; it does not authorize a new backup design.

- Maintain the existing Proton archive in place. Transfer only new or changed files. Never create timestamped full snapshots or new Version History copies.
- Maintain one verified repository-history-current.bundle containing all local Git refs/history; replace it only after verification. GitHub availability must not be required to restore.
- Preserve original/source-only assets and archive-only files. Never propagate local deletions, delete old snapshots, or prune historical archives automatically.
- Include current source and applicable actual asset/model/audio/authoring files, including required untracked dependencies. Inspect source coverage before claiming a complete backup. A repository copy alone is not a complete asset backup.
- Every repository push requires incremental backup; new source/reference assets should be archived when created. This is an agent workflow obligation, not an installed watcher.
- Verify copied bytes using SHA-256. Report local verification separately from remote Proton sync.
- Stop on missing registered sources, path escapes, symlinks/junctions, or changed source data during a run. Record a persistent receipt. No success claim on partial failure.
- Use scripts/backup_incremental.py. Default execution is read-only preflight; --apply writes the reviewed mapping. Do not create another ad-hoc copy script or substitute a snapshot workflow.
- Before applying, read this policy, inspect the preflight counts/size and source coverage, and respect current task authorization and any tool approval rejection. Do not retry blocked uploads indirectly.

Storage: one maintained copy per registered destination. Existing redundant snapshots require separate review; this policy does not authorize deleting them. Rebuilding the Git bundle temporarily needs room for one replacement bundle, not another full project snapshot.
