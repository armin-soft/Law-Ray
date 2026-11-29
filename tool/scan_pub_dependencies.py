"""Query OSV for resolved hosted Pub dependencies; fail on findings or API errors."""
import argparse
import datetime
import json
from pathlib import Path
import urllib.request


def queries_for(inventory):
    queries = []
    excluded = []
    for package in inventory['packages']:
        source = package.get('source')
        if source in ('root', 'sdk'):
            excluded.append(package['name'])
        elif source == 'hosted':
            version = package['version']
            if not version or version in ('any', 'null'):
                raise ValueError('Unresolved hosted package version.')
            queries.append({'package': {'name': package['name'], 'ecosystem': 'Pub'}, 'version': version})
        else:
            raise ValueError('Unreviewed dependency source: '+str(source))
    if not queries:
        raise ValueError('No hosted dependencies found; refusing an empty scan.')
    return queries, excluded


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('inventory', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = {'passed': False, 'checked_at': datetime.datetime.now(datetime.timezone.utc).isoformat(),
              'limits': 'Known OSV advisories for resolved Pub packages only. Excludes Flutter/Dart SDK and native Maven/Gradle dependencies. Not a malware scan or Play Protect approval.'}
    try:
        queries, excluded = queries_for(json.loads(args.inventory.read_text()))
        request = urllib.request.Request('https://api.osv.dev/v1/querybatch',
            data=json.dumps({'queries': queries}).encode(),
            headers={'Content-Type': 'application/json', 'User-Agent': 'LawRay-dependency-audit/1'})
        with urllib.request.urlopen(request, timeout=60) as response:
            results = json.load(response)['results']
        if len(results) != len(queries):
            raise ValueError('Incomplete OSV response.')
        findings = [{'dependency': query, 'advisories': result['vulns']}
                    for query, result in zip(queries, results) if result.get('vulns')]
        report.update(checked_packages=len(queries), excluded_sdk_and_root=excluded,
                      findings=findings, passed=not findings)
    except Exception as error:
        report['error'] = str(error)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2))
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if not report['passed']:
        raise SystemExit(1)

if __name__ == '__main__':
    main()
