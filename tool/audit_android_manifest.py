"""Fail-closed manifest checks, not a malware scanner or Play Protect verdict."""
import argparse
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ANDROID = '{http://schemas.android.com/apk/res/android}'
PACKAGE = 'ir.partoveghanoun.app'

def audit(xml, release=True):
    root = ET.fromstring(xml)
    errors = []
    if root.get('package') != PACKAGE:
        errors.append('Unexpected application ID.')
    app = root.find('application')
    if app is None:
        return {'passed': False, 'errors': ['Missing application.']}
    def flag(name):
        return app.get(ANDROID + name, 'false').lower() == 'true'
    if release and flag('debuggable'):
        errors.append('Release APK is debuggable.')
    if flag('testOnly'):
        errors.append('Test-only APK must not be distributed.')
    if app.get(ANDROID + 'allowBackup') != 'false':
        errors.append('Backup must be explicitly disabled.')
    if app.get(ANDROID + 'usesCleartextTraffic') != 'false':
        errors.append('Cleartext traffic must be explicitly disabled.')
    if release and not app.get(ANDROID + 'networkSecurityConfig'):
        errors.append('Missing network security configuration.')
    internal = PACKAGE + '.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
    allowed = {'android.permission.INTERNET', internal}
    permissions = sorted({p.get(ANDROID+'name', '') for p in root
                          if p.tag in ('uses-permission', 'uses-permission-sdk-23')})
    for permission in permissions:
        if permission not in allowed:
            errors.append('Unapproved permission: ' + permission)
    if internal in permissions:
        declarations = [p for p in root.findall('permission') if p.get(ANDROID+'name') == internal]
        if not declarations or declarations[0].get(ANDROID+'protectionLevel') not in ('signature', '0x2', '0x00000002', '2'):
            errors.append('Internal receiver permission must be signature protected.')
    if root.find('queries/package') is not None or root.find('queries/provider') is not None:
        errors.append('Unexpected package/provider visibility query.')
    for intent in root.findall('queries/intent'):
        actions = [a.get(ANDROID+'name') for a in intent.findall('action')]
        if actions not in (['android.intent.action.TTS_SERVICE'], ['android.intent.action.SEND']):
            errors.append('Unexpected intent visibility query.')
    exported = []
    for component in app:
        if component.tag not in ('activity', 'activity-alias', 'service', 'receiver', 'provider'):
            continue
        name = component.get(ANDROID+'name', '')
        if name.startswith('.'):
            name = PACKAGE + name
        declared = component.get(ANDROID+'exported')
        is_exported = declared == 'true' or declared is None and component.find('intent-filter') is not None
        if is_exported:
            exported.append(name)
            protected_profiler = name == 'androidx.profileinstaller.ProfileInstallReceiver' and component.get(ANDROID+'permission') == 'android.permission.DUMP'
            if name != PACKAGE+'.MainActivity' and not protected_profiler:
                errors.append('Unapproved exported component: '+name)
    return {'passed': not errors, 'profile': 'release' if release else 'historical-debug',
            'package': root.get('package'), 'debuggable': flag('debuggable'),
            'permissions': permissions, 'exported_components': exported, 'errors': errors,
            'limits': 'Manifest checks only. No malware, native dependency, runtime, or Google Play Protect certification.'}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('manifest', type=Path)
    parser.add_argument('--historical-debug', action='store_true')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = audit(args.manifest.read_text(), release=not args.historical_debug)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2))
    print(json.dumps(report, ensure_ascii=False, indent=2))
    if not report['passed']:
        raise SystemExit(1)

if __name__ == '__main__':
    main()
