"""Negative archive tests use immutable Git blobs, never the packager's allowlist."""
from pathlib import Path
import sys
import tempfile
import unittest
import warnings
import zipfile
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from verify_source_archive import git_files, verify, PREFIX, ANALYZER

class SourceArchiveTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.commit, cls.files = git_files(ROOT, 'HEAD')

    def run_archive(self, transform=lambda x: x, duplicate=None):
        entries = transform({PREFIX + k: v for k, v in self.files.items()})
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'source.zip'
            with zipfile.ZipFile(path, 'w') as z:
                for name, data in entries.items(): z.writestr(name, data)
                if duplicate:
                    with warnings.catch_warnings():
                        warnings.simplefilter('ignore', UserWarning)
                        z.writestr(PREFIX + duplicate, self.files[duplicate])
            return verify(path, ROOT, self.commit)

    def test_exact_git_bytes_pass(self):
        result = self.run_archive()
        self.assertEqual(result['reviewed_policy_exclusions'], {})
        self.assertIn('tests/continuous_capture_audit_test.py', result['verified'])

    def test_missing_historical_test_fails(self):
        def change(d): del d[PREFIX + 'tests/continuous_capture_audit_test.py']; return d
        with self.assertRaisesRegex(ValueError, 'missing='): self.run_archive(change)

    def test_changed_raw_bytes_fail(self):
        def change(d): d[PREFIX + 'tests/continuous_capture_audit_test.py'] += b'\n# changed\n'; return d
        with self.assertRaisesRegex(ValueError, 'changed Git bytes'): self.run_archive(change)

    def test_nested_test_missing_fails(self):
        name = next(n for n in self.files if n.startswith('tests/') and n.count('/') > 1)
        def change(d): del d[PREFIX + name]; return d
        with self.assertRaisesRegex(ValueError, 'missing='): self.run_archive(change)

    def test_duplicate_fails(self):
        with self.assertRaisesRegex(ValueError, 'Duplicate'): self.run_archive(duplicate='tests/continuous_capture_audit_test.py')

    def test_forbidden_path_fails(self):
        def change(d): d[PREFIX + 'tests/__pycache__/hidden.py'] = b''; return d
        with self.assertRaisesRegex(ValueError, 'Excluded'): self.run_archive(change)

    def test_untracked_python_test_fails(self):
        def change(d): d[PREFIX + 'tests/untracked_test.py'] = b''; return d
        with self.assertRaisesRegex(ValueError, 'extra='): self.run_archive(change)

    def test_path_traversal_fails(self):
        def change(d): d[PREFIX + '../outside.py'] = b''; return d
        with self.assertRaisesRegex(ValueError, 'Excluded'): self.run_archive(change)

    def test_analyzer_missing_fails(self):
        def change(d): del d[PREFIX + ANALYZER]; return d
        with self.assertRaisesRegex(ValueError, 'Missing or changed'): self.run_archive(change)

    def test_analyzer_changed_fails(self):
        def change(d): d[PREFIX + ANALYZER] = b'pass\n'; return d
        with self.assertRaisesRegex(ValueError, 'changed Git bytes'): self.run_archive(change)

if __name__ == '__main__': unittest.main()
