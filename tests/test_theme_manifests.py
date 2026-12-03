import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import main


class ThemeManifestTests(unittest.TestCase):
    def setUp(self):
        self.temporary=tempfile.TemporaryDirectory();self.addCleanup(self.temporary.cleanup)
        self.root=Path(self.temporary.name);self.folder=self.root/'themes/modern';self.folder.mkdir(parents=True)
        self.data=json.loads((main.ROOT/'themes/modern/theme.json').read_text())
        (self.folder/'Main.qml').write_text('import QtQuick\nItem {}')
        (self.folder/'Instrument.qml').write_text('import QtQuick\nItem {}')
        self.patch=patch('main.ROOT',self.root);self.patch.start();self.addCleanup(self.patch.stop)

    def write(self):
        (self.folder/'theme.json').write_text(json.dumps(self.data))

    def test_layout_and_instrument_urls_are_independent_local_files(self):
        self.write();theme=main.load_theme('modern')
        self.assertTrue(theme['layoutUrl'].endswith('/Main.qml'))
        self.assertTrue(theme['instrumentUrl'].endswith('/Instrument.qml'))
        self.assertNotEqual(theme['layoutUrl'],theme['instrumentUrl'])

    def test_layout_cannot_reference_parent_or_remote_file(self):
        for entry in ('../outside.qml','https://example.com/Main.qml','/tmp/Main.qml'):
            self.data['entry']=entry;self.write()
            with self.assertRaises(ValueError):main.load_theme('modern')

    def test_symlinked_entry_cannot_escape_theme_folder(self):
        outside=self.root/'outside.qml';outside.write_text('import QtQuick\nItem {}')
        (self.folder/'Main.qml').unlink();(self.folder/'Main.qml').symlink_to(outside)
        self.write()
        with self.assertRaises(ValueError):main.load_theme('modern')

    def test_missing_layout_is_rejected_before_theme_state_changes(self):
        self.write();(self.folder/'Main.qml').unlink()
        with self.assertRaises(ValueError):main.load_theme('modern')

    def test_malformed_tokens_and_version_get_clear_validation_failure(self):
        self.data['version']=True;self.write()
        with self.assertRaises(ValueError):main.load_theme('modern')
        self.data['version']=1;self.data['colors']=None;self.write()
        with self.assertRaises(ValueError):main.load_theme('modern')

    def test_selecting_unregistered_theme_does_not_replace_current(self):
        self.write();monitor=main.Monitor()
        with self.assertRaises(ValueError):monitor.setTheme('not-bundled')
        self.assertEqual(monitor.theme_data['id'],'modern')


if __name__=='__main__':unittest.main()
