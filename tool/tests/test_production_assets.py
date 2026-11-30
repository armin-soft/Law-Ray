import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('assets', Path(__file__).parents[1] / 'audit_production_assets.py')
assets = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(assets)


class ProductionAssetsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'lib').mkdir()
        for name in assets.REQUIRED:
            self.put(name, 'isolated-test-bytes:' + name)
        self.manifest = ('flutter:\n  assets:\n    - assets/branding/brand-mark.png\n'
                         '    - assets/fonts/OFL.txt\n  fonts:\n    - family: Vazirmatn\n'
                         '      fonts:\n        - asset: assets/fonts/Vazirmatn-Regular.ttf\n'
                         '        - asset: assets/fonts/Vazirmatn-Bold.ttf\n')
        self.put('pubspec.yaml', self.manifest)

    def put(self, name, text):
        target = self.root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text)
        return target

    def extra(self, path, text='isolated-other-test-bytes'):
        self.put(path, text)
        self.put('pubspec.yaml', self.manifest.replace('  assets:\n', '  assets:\n    - ' + path + '\n'))

    def test_explicit_branding_fonts_and_license_pass(self):
        report = assets.audit(self.root)
        self.assertTrue(report['passed'], report['errors'])
        self.assertEqual(report['declared_file_count'], 4)

    def test_missing_font_and_license_fail(self):
        for path in ('assets/fonts/Vazirmatn-Regular.ttf', 'assets/fonts/OFL.txt'):
            with self.subTest(path=path):
                target = self.root / path
                original = target.read_text()
                target.unlink()
                self.assertFalse(assets.audit(self.root)['passed'])
                target.write_text(original)

    def test_private_books_and_signing_files_fail(self):
        for path in ('assets/book.pdf', 'assets/audio.mp3', 'assets/key.jks',
                     'assets/key.keystore', 'assets/key.properties', 'assets/key.base64'):
            with self.subTest(path=path):
                self.extra(path)
                self.assertFalse(assets.audit(self.root)['passed'])

    def test_test_directory_cannot_be_declared(self):
        self.extra('test/content.json', '{}')
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_fixture_renamed_into_assets_fails(self):
        self.put('test/fixtures/bank.json', 'exact-isolated-fixture')
        self.extra('assets/innocent-name.bin', 'exact-isolated-fixture')
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_unexpected_bundled_legal_bank_fails(self):
        self.extra('assets/bank.json', json.dumps({'laws': []}))
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_unapproved_text_cannot_be_smuggled_as_an_asset(self):
        self.extra('assets/unreviewed.txt', 'unreviewed-text-not-a-bank')
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_malformed_json_fails(self):
        self.extra('assets/bank.json', '{broken')
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_directory_declarations_are_expanded(self):
        self.extra('assets/extra/private.pdf')
        self.put('pubspec.yaml', self.manifest.replace('  assets:\n', '  assets:\n    - assets/extra/\n'))
        self.assertFalse(assets.audit(self.root)['passed'])

    def test_symlink_escape_fails(self):
        with tempfile.TemporaryDirectory() as outside:
            target = Path(outside) / 'outside.bin'
            target.write_text('not-inside-repository')
            (self.root / 'assets/escape.bin').symlink_to(target)
            self.put('pubspec.yaml', self.manifest.replace('  assets:\n', '  assets:\n    - assets/escape.bin\n'))
            self.assertFalse(assets.audit(self.root)['passed'])

    def test_runtime_test_references_and_fallback_hook_fail(self):
        for text in ("final bank = 'test/fixtures/content.json';", 'final loadBundled = null;'):
            with self.subTest(text=text):
                self.put('lib/runtime.dart', text)
                self.assertFalse(assets.audit(self.root)['passed'])

    def test_built_bundle_must_exist_and_contain_required_files(self):
        self.assertFalse(assets.audit(self.root, self.root / 'missing')['passed'])
        bundle = self.root / 'bundle'
        bundle.mkdir()
        self.assertFalse(assets.audit(self.root, bundle)['passed'])
        for name in assets.REQUIRED:
            target = bundle / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((self.root / name).read_bytes())
        self.assertTrue(assets.audit(self.root, bundle)['passed'])
        self.put('bundle/assets/leaked.pdf', 'private-test-file')
        self.assertFalse(assets.audit(self.root, bundle)['passed'])


if __name__ == '__main__':
    unittest.main()
