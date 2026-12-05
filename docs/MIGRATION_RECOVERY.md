# Migration preservation checkpoint — 2026-12-02

Browser reference: tag browser-reference-r238c500 points to 48337ccae940de9c9647e739a37fe6dbaa33910d, the last committed browser checkpoint before this preservation commit. This is a recovery reference, not a new QA certification.

Current browser R238C502 and native Godot G062 coexist in this checkout. Preserve root HTML, js/, assets/, scripts/, docs/ and native/. Do not delete browser implementations while migration remains incomplete. Tag migration-g062-preserved identifies this complete tracked checkpoint.

Recover tracked files with git clone from GitHub, or git clone repository-history-current.bundle restored-repo. Select the desired tag in a separate checkout. Never reset the active development checkout to inspect older work.

Private source assets remain under Adventure Party Asset Archive/Current Source Assets and the historical Full Repo Backups tree. The preservation checkpoint includes a SHA-256 manifest of authoring files and ignored native generated dependencies, stored privately under Current Source Assets/migration-recovery. Restore those files to their recorded relative paths to run the exact native checkpoint without regenerating exports. Godot rebuilds its .godot cache; it is not a source dependency. Purchased generators, original authoring projects and expenses are not published.

The existing Full Repo Backups/adventure-party-20261122-110700/repo folder receives current tracked files without deleting older/source-only files. repository-history-current.bundle retains Git history and baseline tags. No history rewriting, force pushes, old backup deletion or OneDrive writes are part of this checkpoint. Local checksum verification does not establish completion of Proton cloud sync.
