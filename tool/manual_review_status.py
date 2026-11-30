"""Check version-bound manual review declarations, not perform a code review.

No status is automatically promoted. A hash proves only which bytes a reviewer
attested to reading, not that the reading was correct or that the code is safe.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

MANIFEST = 'docs/manual-review.json'


def inventory(root):
    output = subprocess.check_output(
        ['git', 'ls-files', '--cached', '--others', '--exclude-standard', '-z'], cwd=root)
    return sorted(set(output.decode().split('\0')) - {'', MANIFEST})


def audit(root, declarations, paths):
    root = Path(root).resolve()
    errors, pending, reviewed = [], [], []
    text_lines = reviewed_lines = 0
    if not paths:
        errors.append('Empty source inventory cannot establish a complete review.')
    for name in paths:
        path = root / name
        if not path.resolve().is_relative_to(root) or not path.is_file():
            errors.append('Missing or unsafe source path: ' + name)
            continue
        data = path.read_bytes()
        try:
            text = data.decode('utf-8')
            binary = '\0' in text
        except UnicodeDecodeError:
            text, binary = '', True
        lines = 0 if binary else len(text.splitlines())
        text_lines += lines
        entry = declarations.get(name, {})
        status = entry.get('status', 'pending')
        if status not in ('pending', 'reviewed', 'binary_pending', 'binary_reviewed'):
            errors.append('Unknown review status: ' + name)
        if status in ('reviewed', 'binary_reviewed'):
            if (entry.get('sha256') != hashlib.sha256(data).hexdigest()
                    or entry.get('lines') != lines
                    or binary != (status == 'binary_reviewed')
                    or not entry.get('assessment', '').strip()):
                errors.append('Stale or incomplete review declaration: ' + name)
                pending.append(name)
            else:
                reviewed.append(name)
                reviewed_lines += lines
        else:
            pending.append(name)
    for name in declarations.keys() - set(paths):
        errors.append('Review declaration for a removed/out-of-scope file: ' + name)
    return {'complete': not pending and not errors, 'errors': errors,
            'reviewed_files': len(reviewed), 'total_files': len(paths),
            'reviewed_text_lines': reviewed_lines, 'total_text_lines': text_lines,
            'pending_files': pending,
            'limits': 'Review declarations, not a safety certificate, test coverage, or automated manual review.'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--require-complete', action='store_true')
    args = parser.parse_args()
    declarations = json.loads((args.root / MANIFEST).read_text())['files']
    result = audit(args.root, declarations, inventory(args.root))
    print(json.dumps(result, ensure_ascii=False, indent=2))
    if result['errors'] or args.require_complete and not result['complete']:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
