import json
from pathlib import Path
import stat
import tempfile
import unittest
import zipfile
from theme_packages import BUNDLED,create,export,install,inspect_archive,manifest,choices

ROOT=Path(__file__).resolve().parents[1]


class ThemePackageTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.addCleanup(self.tmp.cleanup)
        self.root=Path(self.tmp.name);self.starter=self.root/'source'
        create(ROOT,self.starter,'aurora-console','Aurora Console')

    def test_author_package_install_discover_roundtrip(self):
        archive=self.root/'aurora.obs-theme';export(self.starter,archive)
        self.assertEqual(install(self.root,archive),'aurora-console')
        self.assertIn('aurora-console',[r['id'] for r in choices(self.root)])
        data=manifest(self.root/'user-themes/aurora-console')
        self.assertEqual(data['api'],2)
        with self.assertRaises(ValueError):install(self.root,archive)

    def test_bundled_exports_are_installable_forks_and_receiver_has_dependency(self):
        for theme in BUNDLED:
            archive=self.root/(theme+'.obs-theme');export(ROOT/'themes'/theme,archive,ROOT)
            self.assertEqual(install(self.root,archive),'shared-'+theme)
        self.assertTrue((self.root/'user-themes/shared-receiver/modern/SignalTrace.qml').exists())

    def test_archive_traversal_absolute_duplicate_alias_and_symlink_rejected(self):
        for bad in ('../escape','/tmp/escape','./theme.json','a/../escape','a\\escape','a//escape'):
            archive=self.root/'bad.zip'
            with zipfile.ZipFile(archive,'w') as z:z.writestr(bad,'evil')
            with self.assertRaises(ValueError):inspect_archive(archive,self.root/'unpack')
        with zipfile.ZipFile(archive,'w') as z:
            info=zipfile.ZipInfo('escape');info.create_system=3;info.external_attr=(stat.S_IFLNK|0o777)<<16;z.writestr(info,'/tmp/escape')
        with self.assertRaises(ValueError):inspect_archive(archive,self.root/'unpack')

    def test_limits_and_future_api_rejected(self):
        archive=self.root/'bad.zip'
        with zipfile.ZipFile(archive,'w') as z:
            for i in range(257):z.writestr(str(i),'')
        with self.assertRaises(ValueError):inspect_archive(archive,self.root/'unpack')
        data=json.loads((self.starter/'theme.json').read_text());data['api']=99
        (self.starter/'theme.json').write_text(json.dumps(data))
        with self.assertRaises(ValueError):manifest(self.starter)

    def test_symlink_source_and_overwrite_rejected(self):
        (self.starter/'leak').symlink_to('/etc/passwd')
        with self.assertRaises(ValueError):export(self.starter,self.root/'bad.obs-theme')
        with self.assertRaises(ValueError):create(ROOT,self.starter,'another','Another')
