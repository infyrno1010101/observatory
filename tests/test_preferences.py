import json
from pathlib import Path
import tempfile
import unittest
from preferences import DEFAULTS, validated, load_preferences, save_preferences


class PreferencesTests(unittest.TestCase):
    def test_atlas_quality_validates_and_survives_restart(self):
        for invalid in (True,-1,3,'Smooth',None):self.assertEqual(validated({'atlasQuality':invalid})['atlasQuality'],1)
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'prefs.json'
            for quality in (0,1,2):
                save_preferences(path,{'atlasQuality':quality})
                self.assertEqual(load_preferences(path)['atlasQuality'],quality)

    def test_bad_values_cannot_escape_bounds_or_types(self):
        self.assertEqual(validated({'theme':'../../other','viewMode':True,'sortMode':9,
                                    'layoutPreset':99,'width':100000,'height':12,'compact':'false'}), DEFAULTS)

    def test_partial_file_keeps_valid_fields_and_fills_defaults(self):
        self.assertEqual(validated({'theme':'receiver','width':980,'viewMode':3}),
                         dict(DEFAULTS, theme='receiver', width=980))

    def test_corrupt_and_missing_file_use_defaults(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/'prefs.json'
            self.assertEqual(load_preferences(path), DEFAULTS)
            path.write_text('{broken')
            self.assertEqual(load_preferences(path), DEFAULTS)

    def test_custom_theme_and_alert_rules_persist(self):
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'prefs.json'
            save_preferences(path,{'theme':'aurora-console','alerts':{'dwell':8,'rules':{'temperature':{'enabled':True,'threshold':81}}}})
            result=load_preferences(path)
            self.assertEqual(result['theme'],'aurora-console')
            self.assertEqual(result['alerts']['dwell'],8)
            self.assertEqual(result['alerts']['rules']['temperature'],{'enabled':True,'threshold':81})

    def test_notification_preferences_survive_restart(self):
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'prefs.json'
            save_preferences(path,{'delivery':{'desktop':True,'sound':True,'volume':20,'cooldown':30,'backgroundOnly':False,'recoveries':True}})
            self.assertEqual(load_preferences(path)['delivery'],{'desktop':True,'sound':True,'volume':20,'cooldown':30,'backgroundOnly':False,'recoveries':True})

    def test_close_to_tray_is_opt_in_and_saved(self):
        self.assertFalse(validated({})['closeToTray'])
        self.assertFalse(validated({'closeToTray':'true'})['closeToTray'])
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'prefs.json';save_preferences(path,{'closeToTray':True})
            self.assertTrue(load_preferences(path)['closeToTray'])

    def test_roundtrip_only_known_preferences(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)/'prefs.json'
            values = dict(DEFAULTS, theme='receiver', compact=True, motionEnabled=False,
                          viewMode=2, sortMode=1, layoutPreset=2, width=900, height=700, selection='private')
            save_preferences(path, values)
            self.assertEqual(load_preferences(path), validated(values))
            self.assertNotIn('selection', json.loads(path.read_text()))
            self.assertEqual(list(path.parent.glob('.preferences-*')), [])
