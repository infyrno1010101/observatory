import copy
import tempfile
from pathlib import Path
import unittest
from PySide6.QtCore import QCoreApplication
from temperature import display,celsius,formatted
from preferences import save_preferences,load_preferences
from main import Monitor


class TemperatureTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])

    def test_conversion_units_and_missing_readings(self):
        self.assertEqual(display(0,'F'),32);self.assertEqual(display(100,'F'),212)
        self.assertEqual(celsius(185,'F'),85)
        self.assertEqual(formatted(43,'F'),'109.4°F');self.assertEqual(formatted(43,'C'),'43°C')
        self.assertEqual(formatted(None,'F'),'—');self.assertEqual(formatted(float('nan'),'F'),'—')

    def test_preference_roundtrip_and_invalid_value(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'prefs.json';save_preferences(p,{'temperatureUnit':'F'})
            self.assertEqual(load_preferences(p)['temperatureUnit'],'F')
            save_preferences(p,{'temperatureUnit':'Kelvin'});self.assertEqual(load_preferences(p)['temperatureUnit'],'C')

    def test_switch_does_not_change_threshold_dwell_active_or_recorded_data(self):
        m=Monitor();m.configureAlert('temperature',True,85);m.configureAlertDuration('temperature',2)
        sample={'monotonic':0,'time':'now','cpu':0,'cores':[0],'memory':10,'processes':[],'families':[],'gpuProcesses':[],
                'gpu':{'available':True,'temperature':90,'util':0,'used':1,'total':8}}
        m.accept(copy.deepcopy(sample));m.setTemperatureUnit('F')
        rule=next(r for r in m.alertState['rules'] if r['key']=='temperature')
        self.assertEqual(rule['displayThreshold'],185);self.assertEqual(rule['threshold'],85)
        m.accept(dict(sample,monotonic=1));self.assertFalse(m.alerts.active)
        m.accept(dict(sample,monotonic=2));self.assertTrue(m.alerts.active)
        self.assertIn('194°F',m.alerts.events[-1]['message'])
        events=len(m.alerts.events);m.setTemperatureUnit('C')
        self.assertEqual(len(m.alerts.events),events);self.assertTrue(m.alerts.active)
        self.assertEqual(m.state['gpu']['temperature'],90)

    def test_fahrenheit_decimal_rule_does_not_drift_when_units_switch(self):
        m=Monitor();threshold=celsius(186,'F');m.configureAlert('temperature',True,threshold)
        for _ in range(10):m.setTemperatureUnit('F');m.setTemperatureUnit('C')
        self.assertEqual(m.alerts.config['rules']['temperature']['threshold'],threshold)
