"""Adventure Party: reviewed incremental archive updates, never snapshots.

Default is read-only. --apply is an explicit write operation, not permission
to bypass an approval rejection. Configuration lives beside this script.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import time


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(8 * 1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def safe(root, relative):
    root = root.resolve()
    relative = Path(relative)
    if relative.is_absolute() or '..' in relative.parts:
        raise ValueError('Unsafe relative path: ' + str(relative))
    result = root / relative
    if not result.resolve().is_relative_to(root):
        raise ValueError('Path escapes configured root: ' + str(result))
    for item in [result, *result.parents]:
        if item == root:
            break
        if item.is_symlink() or getattr(item, 'is_junction', lambda: False)():
            raise ValueError('Linked path is not allowed: ' + str(item))
    return result


def git(repo, *args):
    return subprocess.check_output(['git', '-C', str(repo), *args])


def inventory(config):
    records = []
    destinations = set()
    archive = Path(config['archive'])
    if not archive.is_dir():
        raise ValueError('Existing archive unavailable; refusing to create a new archive')
    for group in config['sources']:
        root = Path(group['source'])
        if not root.is_dir():
            raise ValueError('Registered source missing: ' + str(root))
        if group['kind'] == 'git':
            names = git(root, 'ls-files', '-z').decode().split('\0')
            names = sorted(set(n for n in names if n) | set(group.get('additional_files', [])))
        elif group['kind'] == 'files':
            names = group['files']
        elif group['kind'] == 'tree':
            names = []
            for folder, dirs, files in os.walk(root, followlinks=False):
                dirs[:] = [d for d in dirs if d not in group.get('exclude_dirs', [])]
                for d in dirs:
                    safe(root, (Path(folder) / d).relative_to(root))
                for name in files:
                    if Path(name).suffix.lower() not in group.get('exclude_suffixes', []):
                        names.append(str((Path(folder) / name).relative_to(root)))
        else:
            raise ValueError('Unsupported source kind')
        for name in sorted(names):
            source = safe(root, name)
            if not source.is_file():
                raise ValueError('Registered file missing: ' + str(source))
            relative = str(Path(group['destination']) / name)
            target = safe(archive, relative)
            key = str(target).casefold()
            if key in destinations:
                raise ValueError('Overlapping destination: ' + str(target))
            destinations.add(key)
            sha = digest(source)
            changed = not target.is_file() or digest(target) != sha
            records.append(dict(source=str(source), target=relative,
                                bytes=source.stat().st_size, sha256=sha, changed=changed))
    return records


def copy_verified(source, target, sha):
    if digest(source) != sha:
        raise RuntimeError('Source changed after preflight: ' + str(source))
    target.parent.mkdir(parents=True, exist_ok=True)
    pending = target.with_name(target.name + '.backup-pending')
    if pending.exists():
        raise RuntimeError('Pending file already exists; inspect previous failure: ' + str(pending))
    with source.open('rb') as src, pending.open('xb') as dst:
        for block in iter(lambda: src.read(8 * 1024 * 1024), b''):
            dst.write(block)
        dst.flush()
        os.fsync(dst.fileno())
    if digest(pending) != sha or digest(source) != sha:
        raise RuntimeError('Verification failed; current archive file preserved: ' + str(source))
    os.replace(pending, target)
    if digest(target) != sha:
        raise RuntimeError('Destination verification failed: ' + str(target))


def execute(config, apply=False):
    policy = Path(config['policy'])
    if digest(policy) != config['policy_sha256']:
        raise RuntimeError('Policy changed: review it and update the approved configuration first')
    for item in config.get('governing_policies', []):
        if digest(Path(item['path'])) != item['sha256']:
            raise RuntimeError('Governing policy changed; review required: ' + item['path'])
    records = inventory(config)
    changed = [r for r in records if r['changed']]
    repo = Path(config['git_repository'])
    refs = git(repo, 'show-ref', '--head')
    refs_sha = hashlib.sha256(refs).hexdigest()
    archive = Path(config['archive'])
    bundle = safe(archive, config['bundle'])
    previous = safe(archive, config['receipt'])
    prior = json.loads(previous.read_text()) if previous.exists() else {}
    bundle_needed = not bundle.is_file() or prior.get('refs_sha256') != refs_sha
    if not bundle_needed:
        bundle_needed = digest(bundle) != prior.get('bundle_sha256')
    report = dict(mode='apply' if apply else 'preflight', archive=str(archive),
                  source_groups=config['sources'], files_checked=len(records),
                  changed_files=len(changed), transfer_bytes=sum(r['bytes'] for r in changed),
                  bundle_replacement=bundle_needed, refs_sha256=refs_sha,
                  policy_sha256=config['policy_sha256'], cloud_sync='not verified',
                  exclusions='Configured caches/logs only; archive-only files are retained',
                  files=changed)
    if not apply:
        return report
    # Persistent receipt survives failure; successful receipt is replaced only at completion.
    audit = safe(archive, config['audit'])
    audit.parent.mkdir(parents=True, exist_ok=True)
    with audit.open('a', encoding='utf-8') as log:
        log.write(json.dumps(dict(event='started', time=time.time(), **{k:v for k,v in report.items() if k != 'files'})) + '\n')
        log.flush()
        try:
            for record in changed:
                copy_verified(Path(record['source']), safe(archive, record['target']), record['sha256'])
            if git(repo, 'show-ref', '--head') != refs:
                raise RuntimeError('Git refs changed during backup; rerun preflight')
            if bundle_needed:
                pending = bundle.with_name(bundle.name + '.pending')
                if pending.exists():
                    raise RuntimeError('Pending Git bundle exists; inspect before retry')
                bundle.parent.mkdir(parents=True, exist_ok=True)
                git(repo, 'bundle', 'create', str(pending), '--all')
                git(repo, 'bundle', 'verify', str(pending))
                if git(repo, 'show-ref', '--head') != refs:
                    raise RuntimeError('Git refs changed while bundling')
                report['bundle_sha256'] = digest(pending)
                os.replace(pending, bundle)
            else:
                git(repo, 'bundle', 'verify', str(bundle))
                report['bundle_sha256'] = digest(bundle)
            report.update(status='verified locally', completed=time.time())
            previous.parent.mkdir(parents=True, exist_ok=True)
            temporary = previous.with_name(previous.name + '.pending')
            temporary.write_text(json.dumps(report, indent=2), encoding='utf-8')
            os.replace(temporary, previous)
            log.write(json.dumps(dict(event='verified', time=time.time(), files=len(changed))) + '\n')
        except Exception as error:
            log.write(json.dumps(dict(event='failed', time=time.time(), error=str(error))) + '\n')
            raise
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    config = json.loads(Path(__file__).with_name('backup-config.json').read_text())
    print(json.dumps(execute(config, args.apply), indent=2))
