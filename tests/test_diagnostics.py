import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from PySide6.QtCore import QCoreApplication
from pressure import PressureSampler, pressure_summary
from evidence import EvidenceStore, LIMIT
from main import Monitor, software_retry_argv
from recordings import validate, FORMAT
from workloads import process_families
from test_recordings import sample
from test_histories import row


class DiagnosticsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])

    def test_frozen_retry_omits_executable_argument_but_source_keeps_script(self):
        self.assertEqual(software_retry_argv('/app/obs',['/app/obs','--theme','isobar'],True),['/app/obs','--theme','isobar','--renderer','software'])
        self.assertEqual(software_retry_argv('/usr/bin/python',['main.py','--theme','isobar']),['/usr/bin/python','main.py','--theme','isobar','--renderer','software'])

    def test_pressure_missing_reset_and_rates(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory);(root/'pressure').mkdir()
            times=iter([1,3,4]);sampler=PressureSampler(root,lambda:next(times))
            missing=sampler.sample();self.assertTrue(all(v is None for v in missing.values()))
            (root/'pressure/cpu').write_text('some avg10=12.5 avg60=3 total=20\n')
            (root/'stat').write_text('cpu 10 0 5 70 10 0 0 5\nprocs_running 4\nprocs_blocked 2\n')
            (root/'vmstat').write_text('pswpin 10\npswpout 20\n')
            first=sampler.sample();self.assertEqual(first['cpu'],12.5);self.assertIsNone(first['swapIn'])
            (root/'stat').write_text('cpu 20 0 5 80 20 0 0 5\nprocs_running 2\nprocs_blocked 0\n')
            (root/'vmstat').write_text('pswpin 12\npswpout 0\n')
            second=sampler.sample();self.assertAlmostEqual(second['iowait'],100/3);self.assertEqual(second['swapIn'],2*sampler.page_size);self.assertIsNone(second['swapOut'])
            self.assertIn('CPU contention',pressure_summary(second))

    def test_freshness_is_independent_of_history_publish_and_replay(self):
        m=Monitor();self.assertTrue(m.freshness['stale'])
        with patch('main.time.monotonic',return_value=100):m.accept(dict(sample(1),sampleInterval=1.5))
        with patch('main.time.monotonic',return_value=106):self.assertTrue(m.freshness['stale'])
        m.toggleHold();self.assertFalse(m.freshness['stale']);self.assertEqual(m.freshness['mode'],'HOLD')
        self.assertEqual(len(m.history),1)

    def test_unknown_cpu_survives_family_aggregation_and_recording(self):
        r=row(cpu=None);r['ppid']=0;r['user']='user'
        family=process_families([r])[0];self.assertIsNone(family['cpu'])
        s=sample(1);s.update(processes=[r],families=[family],processCount=1,familyCount=1,disk=None)
        validate({'format':FORMAT,'version':1,'host':'test','samples':[s]})

    def test_evidence_is_bounded_persistent_and_replayable(self):
        with tempfile.TemporaryDirectory() as directory:
            store=EvidenceStore(directory);ids=[]
            for i in range(LIMIT+2):ids.append(store.capture([sample(1),sample(2)]))
            self.assertEqual(len(list(Path(directory).glob('*.obs.json'))),LIMIT)
            self.assertEqual(store.load(ids[-1])['samples'][-1]['monotonic'],2)
            with self.assertRaises(ValueError):store.load('../escape')
            m=Monitor();m.evidence=store
            m.alerts.configure({'dwell':0,'rules':{'cpu':{'enabled':True,'threshold':50}}})
            m.accept(dict(sample(3),cpu=95,pressure={'cpu':3.}))
            event=m.alerts.events[-1];self.assertEqual(event['kind'],'triggered');self.assertIn('evidence',event)
            m.openAlertEvidence(event['evidence']['id']);self.assertIsNotNone(m.replay);self.assertEqual(m.position,0)
            m.clearAlertHistory();self.assertFalse(list(Path(directory).glob('*.obs.json')))

    def test_pressure_recording_rejects_nonfinite_readings(self):
        s=dict(sample(1),pressure={'cpu':float('nan')})
        with self.assertRaises(ValueError):validate({'format':FORMAT,'version':1,'host':'test','samples':[s]})

if __name__=='__main__':unittest.main()
