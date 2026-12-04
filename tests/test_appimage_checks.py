import tempfile
import unittest
from pathlib import Path

from tools.appimage_checks import metadata, validate_smoke


class AppImageChecksTests(unittest.TestCase):
    def test_version_bump_changes_filename_and_accepts_matching_tag(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for v in ('0.25.1', '1.0.0-rc.1'):
                (root / 'VERSION').write_text(v + '\n')
                expected = {'version': v, 'image': f'Observatory-{v}-x86_64.AppImage'}
                self.assertEqual(metadata(root, 'tag', 'v' + v), expected)
                self.assertEqual(metadata(root, 'branch', 'main'), expected)
                with self.assertRaises(ValueError):
                    metadata(root, 'tag', 'v0.25.0')

    def test_invalid_version_cannot_become_a_filename_or_output(self):
        with tempfile.TemporaryDirectory() as directory:
            for invalid in ('../escape', '0.25.1\nimage=other', 'v0.25.1'):
                (Path(directory) / 'VERSION').write_text(invalid)
                with self.assertRaises(ValueError):
                    metadata(directory, 'branch', 'main')

    def test_smoke_requires_samples_no_errors_and_requested_renderer(self):
        good = {'errors': [], 'samples': 3, 'graphics_api': 'GraphicsApi.Software'}
        validate_smoke(good)
        for change in ({'errors': ['broken chart']}, {'samples': 0},
                       {'graphics_api': 'GraphicsApi.OpenGL'}):
            with self.assertRaises(ValueError):
                validate_smoke(dict(good, **change))


if __name__ == '__main__':
    unittest.main()
