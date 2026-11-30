import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('review', Path(__file__).parents[1] / 'manual_review_status.py')
review = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(review)


class ManualReviewStatusTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / 'code.dart').write_text('first line\nsecond line\n')

    def declaration(self, name='code.dart', status='reviewed'):
        data = (self.root / name).read_bytes()
        return {'status': status, 'sha256': hashlib.sha256(data).hexdigest(),
                'lines': 2 if status == 'reviewed' else 0, 'assessment': 'Explicit test attestation only.'}

    def test_missing_declarations_are_pending_never_automatic_success(self):
        result = review.audit(self.root, {}, ['code.dart'])
        self.assertFalse(result['complete'])
        self.assertEqual(result['reviewed_files'], 0)
        self.assertEqual(result['pending_files'], ['code.dart'])

    def test_exact_attested_version_is_counted(self):
        result = review.audit(self.root, {'code.dart': self.declaration()}, ['code.dart'])
        self.assertTrue(result['complete'])
        self.assertEqual(result['reviewed_text_lines'], 2)

    def test_any_byte_change_invalidates_the_declaration(self):
        entry = self.declaration()
        (self.root / 'code.dart').write_text('changed\nsecond line\n')
        result = review.audit(self.root, {'code.dart': entry}, ['code.dart'])
        self.assertFalse(result['complete'])
        self.assertEqual(result['reviewed_files'], 0)
        self.assertTrue(result['errors'])

    def test_binary_files_cannot_be_claimed_as_line_reviewed(self):
        (self.root / 'asset.bin').write_bytes(b'\x00\xff')
        entry = self.declaration('asset.bin', 'binary_reviewed')
        self.assertTrue(review.audit(self.root, {'asset.bin': entry}, ['asset.bin'])['complete'])
        entry['status'] = 'reviewed'
        self.assertFalse(review.audit(self.root, {'asset.bin': entry}, ['asset.bin'])['complete'])

    def test_empty_inventory_cannot_claim_completion(self):
        self.assertFalse(review.audit(self.root, {}, [])['complete'])

    def test_removed_files_and_unsafe_paths_fail(self):
        self.assertTrue(review.audit(self.root, {'missing': {}}, ['code.dart'])['errors'])
        self.assertTrue(review.audit(self.root, {}, ['../outside'])['errors'])


if __name__ == '__main__':
    unittest.main()
