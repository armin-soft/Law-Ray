"""Materialize existing owner-managed GitHub Secrets; never generate a CI signing identity."""
import base64
import os
from pathlib import Path
import subprocess

REQUIRED = ('ANDROID_KEYSTORE_BASE64', 'ANDROID_STORE_PASSWORD', 'ANDROID_KEY_PASSWORD', 'ANDROID_KEY_ALIAS')


def property_escape(value):
    output = []
    data = value.encode('utf-16-be')
    for offset in range(0, len(data), 2):
        code = int.from_bytes(data[offset:offset+2], 'big')
        char = chr(code)
        if char in '\\:=#! ':
            output.append('\\'+char)
        elif code < 32 or code > 126:
            output.append('\\u%04x' % code)
        else:
            output.append(char)
    return ''.join(output)


def main():
    missing = [name for name in REQUIRED if not os.environ.get(name)]
    if missing:
        raise SystemExit('Release signing is not configured. Add repository Actions Secrets: '+', '.join(missing)+'. Never paste private keys or passwords in chat or commit them.')
    folder = Path(os.environ['RUNNER_TEMP'])/'lawray-signing'
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    folder.chmod(0o700)
    key = folder/'release.jks'
    data = base64.b64decode(os.environ['ANDROID_KEYSTORE_BASE64'], validate=True)
    if not 100 <= len(data) <= 1024*1024:
        raise SystemExit('Invalid keystore size.')
    fd = os.open(key, os.O_WRONLY|os.O_CREAT|os.O_EXCL, 0o600)
    with os.fdopen(fd, 'wb') as stream:
        stream.write(data)
    result = subprocess.run(['keytool', '-list', '-v', '-J-Duser.language=en', '-keystore', str(key),
                             '-storepass:env', 'ANDROID_STORE_PASSWORD', '-alias', os.environ['ANDROID_KEY_ALIAS']],
                            capture_output=True, text=True)
    if result.returncode or 'PrivateKeyEntry' not in result.stdout or 'Android Debug' in result.stdout:
        raise SystemExit('Keystore validation failed or a debug identity was supplied. Check the owner-managed release secrets.')
    properties = {'storeFile': str(key), 'storePassword': os.environ['ANDROID_STORE_PASSWORD'],
                  'keyPassword': os.environ['ANDROID_KEY_PASSWORD'], 'keyAlias': os.environ['ANDROID_KEY_ALIAS']}
    fd = os.open('android/key.properties', os.O_WRONLY|os.O_CREAT|os.O_EXCL, 0o600)
    with os.fdopen(fd, 'w', encoding='ascii') as stream:
        stream.write('\n'.join(k+'='+property_escape(v) for k,v in properties.items())+'\n')
    print('Owner-managed release signing configured; no key material was printed.')

if __name__ == '__main__':
    main()
