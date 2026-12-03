import tempfile
from pathlib import Path
import unittest
from alerts import AlertEngine,clean_config


def sample(t,cpu=95,gpu=None):return {'monotonic':t,'cpu':cpu,'memory':30,'gpu':gpu or {'available':False}}

def engine(path=None):
    a=AlertEngine(path=path);config=clean_config({});config['rules']['cpu']['enabled']=True;a.configure(config);return a


class AlertTests(unittest.TestCase):
    def test_dwell_hysteresis_and_no_repeat(self):
        a=engine()
        for t in range(3):self.assertFalse(a.evaluate(sample(t)))
        self.assertTrue(a.evaluate(sample(3)));self.assertEqual(len(a.events),1)
        self.assertFalse(a.evaluate(sample(4,89)))
        self.assertTrue(a.evaluate(sample(5,85)));self.assertEqual(a.events[-1]['kind'],'recovered')
        self.assertFalse(a.active)

    def test_dwell_resets_below_threshold_and_on_collection_gap(self):
        a=engine();a.evaluate(sample(0));a.evaluate(sample(1,80));a.evaluate(sample(2));a.evaluate(sample(8))
        self.assertFalse(a.active)
        a.evaluate(sample(9));a.evaluate(sample(10));a.evaluate(sample(11));self.assertTrue(a.active)

    def test_unavailable_is_not_false_recovery(self):
        a=engine()
        for t in range(4):a.evaluate(sample(t))
        a.evaluate(sample(4,None));self.assertEqual(a.events[-1]['kind'],'unavailable');self.assertFalse(a.active)

    def test_collection_error_resets_pending_and_active(self):
        a=engine()
        for t in range(4):a.evaluate(sample(t))
        self.assertTrue(a.evaluate({'error':'offline'}));self.assertEqual(a.events[-1]['kind'],'unavailable')
        self.assertFalse(a.active)

    def test_gpu_unknown_does_not_trigger_vram_or_temperature(self):
        a=AlertEngine();config=clean_config({'dwell':0})
        for rule in config['rules'].values():rule['enabled']=True
        a.configure(config);a.evaluate(sample(1,10));self.assertFalse(a.events)
        a.evaluate(sample(2,10,{'available':True,'used':23,'total':24,'util':0,'temperature':89}))
        self.assertEqual(set(a.active),{'vram','temperature'})

    def test_history_durable_bounded_clear_and_config_reset(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'events.json';a=engine(path)
            for t in range(4):a.evaluate(sample(t))
            a.configure(clean_config({}));self.assertFalse(a.active)
            self.assertEqual(AlertEngine(path=path).events[-1]['kind'],'configuration')
            for i in range(600):a.events.append({'time':'now','kind':'test','message':str(i)})
            self.assertEqual(len(a.events),500)
            a.clear();self.assertFalse(AlertEngine(path=path).events)

    def test_low_threshold_can_recover_at_zero(self):
        a=engine();c=clean_config({'dwell':0,'rules':{'cpu':{'enabled':True,'threshold':1}}});a.configure(c)
        a.evaluate(sample(1,2));a.evaluate(sample(2,0));self.assertFalse(a.active)
        self.assertEqual(a.events[-1]['kind'],'recovered')

    def test_bad_config_uses_safe_defaults(self):
        c=clean_config({'dwell':True,'rules':{'cpu':{'enabled':'yes','threshold':float('nan')}}})
        self.assertEqual(c['dwell'],3);self.assertFalse(c['rules']['cpu']['enabled']);self.assertEqual(c['rules']['cpu']['threshold'],90)
