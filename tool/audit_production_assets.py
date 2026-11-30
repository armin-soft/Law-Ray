"""Fail-closed asset boundary checks. This does not authenticate legal content."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tempfile
import zipfile

FORBIDDEN_PARTS = {'test', 'tests', 'fixtures', 'deliverables', 'google_drive', 'signing', '.git'}
FORBIDDEN_SUFFIXES = {'.pdf', '.mp3', '.wav', '.jks', '.keystore', '.p12', '.pfx', '.b64', '.base64'}
REQUIRED = {'assets/branding/brand-mark.png', 'assets/fonts/Vazirmatn-Regular.ttf',
            'assets/fonts/Vazirmatn-Bold.ttf', 'assets/fonts/OFL.txt'}


def declared_assets(text):
    """Read the repository's explicit asset/font paths, without a YAML dependency.

    Directory declarations are expanded below; package dependencies are audited
    separately. Unexpected YAML aliases/globs are not silently accepted.
    """
    paths = []
    in_assets = False
    for line in text.splitlines():
        if re.match(r'^  assets:\s*$', line):
            in_assets = True
            continue
        if in_assets:
            if line.strip() and not line.startswith('    '):
                in_assets = False
            else:
                match = re.match(r'^    -\s+([^#]+)', line)
                if match:
                    paths.append(match[1].strip().strip('\"\''))
        match = re.match(r'^\s*-\s*asset:\s*([^#]+)', line)
        if match:
            paths.append(match[1].strip().strip('\"\''))
    return paths


def audit(root, bundle=None):
    root = Path(root).resolve()
    errors, inventory = [], []
    fixture_dir = root / 'test/fixtures'
    fixture_hashes = {hashlib.sha256(p.read_bytes()).hexdigest()
                      for p in fixture_dir.rglob('*') if p.is_file()}

    def check(path, base, declared=False):
        relative = path.relative_to(base).as_posix()
        if not path.resolve().is_relative_to(base.resolve()):
            errors.append('Asset escapes its root: ' + relative)
            return
        if declared and relative not in REQUIRED:
            errors.append('Asset is outside the approved production allowlist: ' + relative)
        if base != root and relative.startswith('assets/') and relative not in REQUIRED:
            errors.append('Undeclared application asset in built bundle: ' + relative)
        if set(Path(relative).parts) & FORBIDDEN_PARTS or path.suffix.lower() in FORBIDDEN_SUFFIXES or path.name == 'key.properties':
            errors.append('Forbidden production asset: ' + relative)
        digest = hashlib.sha256(path.read_bytes()).hexdigest()
        if digest in fixture_hashes:
            errors.append('Test fixture bytes found in production assets: ' + relative)
        if path.suffix.lower() == '.json':
            try:
                data = json.loads(path.read_text())
                if isinstance(data, dict) and ('questions' in data or 'laws' in data):
                    errors.append('Unexpected bundled legal bank; use validated import or HTTPS: ' + relative)
            except (ValueError, UnicodeError):
                errors.append('Unreadable JSON asset: ' + relative)
        inventory.append({'path': relative, 'sha256': digest, 'bytes': path.stat().st_size,
                          'declared': declared})

    paths = declared_assets((root / 'pubspec.yaml').read_text())
    declared_files = set()
    for name in paths:
        path = root / name
        if not path.exists():
            errors.append('Missing declared asset: ' + name)
            continue
        files = list(path.rglob('*')) if path.is_dir() else [path]
        for file in files:
            if file.is_file():
                check(file, root, True)
                declared_files.add(file.relative_to(root).as_posix())
    for name in REQUIRED - declared_files:
        errors.append('Missing required branding/font/license asset: ' + name)
    for file in (root / 'lib').rglob('*.dart'):
        text = file.read_text()
        if re.search(r'''(?:['"])(?:test/|test\\|deliverables/|assets/data/content\.json)''', text):
            errors.append('Runtime reference to private/test content: ' + file.relative_to(root).as_posix())
        if 'loadBundled' in text:
            errors.append('Bundled fallback hook must not exist: ' + file.relative_to(root).as_posix())
    bundle_count = 0
    if bundle is not None:
        bundle = Path(bundle).resolve()
        if not bundle.is_dir():
            errors.append('Flutter asset bundle not found.')
        else:
            files = [p for p in bundle.rglob('*') if p.is_file()]
            bundle_count = len(files)
            for file in files:
                check(file, bundle)
            for name in REQUIRED:
                if not (bundle / name).is_file():
                    errors.append('Required asset absent from built bundle: ' + name)
    return {'passed': not errors, 'errors': errors, 'declared_file_count': len(declared_files),
            'built_bundle_file_count': bundle_count, 'files': inventory,
            'limits': 'Asset isolation only; not verification of law, copyright, malware, device behavior or Play Protect.'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    inputs = parser.add_mutually_exclusive_group()
    inputs.add_argument('--bundle', type=Path)
    inputs.add_argument('--apk', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.apk:
        with tempfile.TemporaryDirectory(prefix='law-ray-assets-') as temporary:
            target = Path(temporary)
            with zipfile.ZipFile(args.apk) as archive:
                members = [item for item in archive.infolist()
                           if item.filename.startswith('assets/flutter_assets/') and not item.is_dir()]
                if sum(item.file_size for item in members) > 256 * 1024 * 1024:
                    raise SystemExit('Refusing oversized APK asset contents.')
                for item in members:
                    name = item.filename.removeprefix('assets/flutter_assets/')
                    destination = target / name
                    if not destination.resolve().is_relative_to(target.resolve()):
                        raise SystemExit('Unsafe APK asset path.')
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    destination.write_bytes(archive.read(item))
            result = audit(args.root, target)
    else:
        result = audit(args.root, args.bundle)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2))
    print(json.dumps({key: value for key, value in result.items() if key != 'files'}, indent=2))
    if not result['passed']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
