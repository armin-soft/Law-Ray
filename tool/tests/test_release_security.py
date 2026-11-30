import importlib.util
from pathlib import Path
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]

def module(name):
    spec = importlib.util.spec_from_file_location(name, ROOT/'tool'/f'{name}.py')
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result

manifest = module('audit_android_manifest')
dependencies = module('scan_pub_dependencies')
signing = module('prepare_release_signing')

XML = '''<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="ir.partoveghanoun.app">
<uses-permission android:name="android.permission.INTERNET" />
<queries><intent><action android:name="android.intent.action.TTS_SERVICE" /></intent></queries>
<application android:debuggable="false" android:testOnly="false" android:allowBackup="false" android:usesCleartextTraffic="false" android:networkSecurityConfig="@xml/network_security_config">
<activity android:name=".MainActivity" android:exported="true" />
<provider android:name="androidx.core.content.FileProvider" android:exported="false" android:grantUriPermissions="true" />
</application></manifest>'''

class ManifestTests(unittest.TestCase):
    def test_expected_release_profile(self):
        self.assertTrue(manifest.audit(XML)['passed'])
    def test_debug_and_test_only_are_rejected(self):
        for flag in ('debuggable', 'testOnly'):
            self.assertFalse(manifest.audit(XML.replace(f'{flag}="false"',f'{flag}="true"'))['passed'])
    def test_backup_and_http_are_rejected(self):
        for flag in ('allowBackup','usesCleartextTraffic'):
            self.assertFalse(manifest.audit(XML.replace(f'{flag}="false"',f'{flag}="true"'))['passed'])
    def test_unapproved_permissions_are_rejected(self):
        for permission in ('READ_SMS','RECORD_AUDIO','REQUEST_INSTALL_PACKAGES','QUERY_ALL_PACKAGES'):
            self.assertFalse(manifest.audit(XML.replace('android.permission.INTERNET','android.permission.'+permission))['passed'])
    def test_exported_provider_is_rejected(self):
        self.assertFalse(manifest.audit(XML.replace('content.FileProvider" android:exported="false"','content.FileProvider" android:exported="true"'))['passed'])
    def test_internal_receiver_permission_requires_signature(self):
        extra='<uses-permission android:name="ir.partoveghanoun.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION" />'
        candidate=XML.replace('<application',extra+'<application')
        self.assertFalse(manifest.audit(candidate)['passed'])
        declaration='<permission android:name="ir.partoveghanoun.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION" android:protectionLevel="signature" />'
        self.assertTrue(manifest.audit(candidate.replace('<application',declaration+'<application'))['passed'])
    def test_profiler_receiver_is_only_allowed_with_dump_permission(self):
        receiver='<receiver android:name="androidx.profileinstaller.ProfileInstallReceiver" android:exported="true" android:permission="android.permission.DUMP" />'
        candidate=XML.replace('</application>',receiver+'</application>')
        self.assertTrue(manifest.audit(candidate)['passed'])
        self.assertFalse(manifest.audit(candidate.replace('android:permission="android.permission.DUMP"',''))['passed'])
    def test_foreign_package_is_rejected(self):
        self.assertFalse(manifest.audit(XML.replace('package="ir.partoveghanoun.app"','package="other.app"'))['passed'])
    def test_broad_visibility_query_is_rejected(self):
        self.assertFalse(manifest.audit(XML.replace('<queries>','<queries><package android:name="other.app" />'))['passed'])
    def test_historical_debug_profile_is_never_reported_as_release(self):
        report=manifest.audit(XML.replace('debuggable="false"','debuggable="true"'),release=False)
        self.assertTrue(report['passed']);self.assertEqual(report['profile'],'historical-debug')
        self.assertTrue(report['debuggable']);self.assertIn('No malware',report['limits'])
    def test_release_requires_network_policy(self):
        self.assertFalse(manifest.audit(XML.replace('android:networkSecurityConfig="@xml/network_security_config"',''))['passed'])

class DependencyTests(unittest.TestCase):
    def test_only_resolved_hosted_packages_are_queried(self):
        queries,excluded=dependencies.queries_for({'packages':[
            {'name':'app','source':'root'}, {'name':'flutter','source':'sdk'},
            {'name':'http','source':'hosted','version':'1.5.0'}]})
        self.assertEqual(queries,[{'package':{'name':'http','ecosystem':'Pub'},'version':'1.5.0'}])
        self.assertEqual(excluded,['app','flutter'])
    def test_unknown_sources_and_empty_scans_fail(self):
        for packages in ([],[{'name':'unknown','source':'git'}],[{'name':'bad','source':'hosted','version':'any'}]):
            with self.assertRaises(ValueError):dependencies.queries_for({'packages':packages})

    def test_per_package_osv_errors_never_pass_as_no_vulnerabilities(self):
        queries = [{'package': {'name': 'http', 'ecosystem': 'Pub'}, 'version': '1.5.0'}]
        for result in ({'error': {'code': 500}}, {'error': None}, None, [], {'vulns': None}, {'vulns': [{}]}):
            with self.subTest(result=result):
                with self.assertRaises(ValueError):
                    dependencies.findings_for(queries, [result])

    def test_osv_no_findings_and_actual_advisories_are_distinct(self):
        queries = [{'package': {'name': 'test-only', 'ecosystem': 'Pub'}, 'version': '1.0.0'}]
        self.assertEqual(dependencies.findings_for(queries, [{}]), [])
        advisory = {'id': 'TEST-ONLY-ADVISORY'}
        self.assertEqual(dependencies.findings_for(queries, [{'vulns': [advisory]}]),
                         [{'dependency': queries[0], 'advisories': [advisory]}])

    def test_incomplete_osv_results_fail_closed(self):
        for results in ([], {}, None):
            with self.assertRaises(ValueError):
                dependencies.findings_for([{'test': True}], results)

class SigningTests(unittest.TestCase):
    def test_properties_escape_special_characters_and_unicode(self):
        self.assertEqual(signing.property_escape('a b:c=d'),r'a\ b\:c\=d')
        self.assertEqual(signing.property_escape('ق'),r'\u0642')
        self.assertEqual(signing.property_escape('\\\n'),r'\\\u000a')
    def test_no_secrets_fails_without_generating_key(self):
        import os
        env={k:v for k,v in os.environ.items() if k not in signing.REQUIRED}
        result=subprocess.run([sys.executable,str(ROOT/'tool/prepare_release_signing.py')],env=env,capture_output=True,text=True)
        self.assertNotEqual(result.returncode,0)
        self.assertIn('Release signing is not configured',result.stderr)
    def test_repository_release_source_has_no_debug_fallback(self):
        gradle=(ROOT/'android/app/build.gradle.kts').read_text()
        self.assertIn('isDebuggable = false',gradle)
        self.assertIn('Release signing is required',gradle)
        self.assertNotIn('signingConfigs.getByName("debug")',gradle)
        policy=(ROOT/'android/app/src/main/res/xml/network_security_config.xml').read_text()
        self.assertIn('cleartextTrafficPermitted="false"',policy)
        self.assertNotIn('src="user"',policy)

if __name__=='__main__':
    unittest.main()
