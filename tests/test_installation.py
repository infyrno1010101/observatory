import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import tarfile
from app_paths import AppPaths
from startup import StartupManager,MARKER,desktop_arg
from release_package import build,release_files
from install import install,uninstall

ROOT=Path(__file__).resolve().parents[1]


class InstallationTests(unittest.TestCase):
    def test_xdg_paths_and_relative_overrides_ignored(self):
        p=AppPaths(env={'XDG_CONFIG_HOME':'/tmp/custom-config','XDG_DATA_HOME':'relative'},home=Path('/home/example'))
        self.assertEqual(p.preferences,Path('/tmp/custom-config/observatory/preferences.json'))
        self.assertEqual(p.data,Path('/home/example/.local/share/observatory'))

    def test_migration_copies_missing_and_never_overwrites(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);source=root/'old';source.mkdir();(source/'preferences.json').write_text('{"compact":true}')
            recordings=source/'recordings';recordings.mkdir();(recordings/'window.obs.json').write_text('user data');(recordings/'host-demo.obs.json').write_text('private demo')
            p=AppPaths(root/'profile');p.config.mkdir(parents=True);p.preferences.write_text('{"compact":false}')
            p.migrate(source)
            self.assertEqual(json.loads(p.preferences.read_text()),{'compact':False})
            self.assertEqual((p.recordings/'window.obs.json').read_text(),'user data')
            self.assertFalse((p.recordings/'host-demo.obs.json').exists());self.assertTrue((source/'preferences.json').exists())

    def test_startup_explicit_and_unmanaged_entry_protected(self):
        with tempfile.TemporaryDirectory() as d:
            p=AppPaths(d);m=StartupManager(p);m.set_enabled(True);self.assertTrue(m.error)
            p.launcher.parent.mkdir(parents=True);p.launcher.write_text('launcher');p.installation.parent.mkdir(parents=True,exist_ok=True);p.installation.write_text('{}')
            m.set_enabled(True);self.assertTrue(m.enabled());self.assertIn('--autostart',p.autostart.read_text())
            m.set_enabled(False);self.assertFalse(p.autostart.exists())
            p.autostart.write_text('not managed');m.set_enabled(False);self.assertEqual(p.autostart.read_text(),'not managed');self.assertTrue(m.error)

    def test_release_excludes_telemetry_receipts_and_preferences(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'release.tar.gz';build(ROOT,path)
            with tarfile.open(path) as tar:names=tar.getnames()
            self.assertTrue(any(n.endswith('/main.py') for n in names))
            for forbidden in ('preferences.json','events.json','host-demo.obs.json','desktop-process.json','preview.png'):
                self.assertFalse(any(n.endswith('/'+forbidden) for n in names),forbidden)

    def test_install_uninstall_preserves_user_data_and_no_autostart(self):
        with tempfile.TemporaryDirectory(prefix='obs profile ') as d:
            p=AppPaths(d)
            with patch('install.dependency_check',return_value='test deps'):result=install(p,'/usr/bin/python',ROOT)
            self.assertTrue(p.desktop.exists());self.assertTrue(p.launcher.stat().st_mode&0o111);self.assertFalse(p.autostart.exists())
            p.preferences.parent.mkdir(parents=True,exist_ok=True);p.preferences.write_text('saved user config')
            p.themes.mkdir(parents=True);(p.themes/'user-note').write_text('keep me')
            uninstall(p)
            self.assertFalse(p.launcher.exists());self.assertEqual(p.preferences.read_text(),'saved user config');self.assertTrue((p.themes/'user-note').exists())

    def test_desktop_exec_quotes_metacharacters(self):
        result=desktop_arg('/tmp/space $name` "100%"')
        self.assertIn('%%',result);self.assertIn('\\$',result);self.assertIn('\\`',result);self.assertTrue(result.startswith('"'))
