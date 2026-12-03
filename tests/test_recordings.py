import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtCore import QCoreApplication
from main import Monitor
from recordings import load_recording, save_recording, validate, MAX_BYTES


def sample(index):
    return dict(time=f'12:00:0{index}',monotonic=float(index),cpu=10.,cores=[10.],
                memory=20.,memoryUsed=2.,memoryTotal=10.,rx=0.,tx=0.,disk=30.,
                processCount=0,familyCount=0,processes=[],families=[],gpuProcesses=[],
                gpu=dict(available=False,name='Unavailable',reason='No NVML',processSource='Unavailable',
                         util=None,used=None,total=None,temperature=None,power=None,powerLimit=None,fan=None))


class RecordingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app=QCoreApplication.instance() or QCoreApplication([])

    def test_optional_available_memory_roundtrip_and_validation(self):
        point=sample(1);point['memoryAvailable']=8.
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/'available.obs.json';save_recording(path,'fixture',[point])
            self.assertEqual(load_recording(path)['samples'][0]['memoryAvailable'],8.)
            point['memoryAvailable']=float('nan')
            with self.assertRaises(ValueError):save_recording(path,'fixture',[point])

    def test_roundtrip_preserves_unknown_metrics_and_host(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'session.obs.json'
            save_recording(path,'recorded-host',[sample(1),sample(2)])
            loaded=load_recording(path)
            self.assertEqual(loaded['host'],'recorded-host')
            self.assertIsNone(loaded['samples'][0]['gpu']['util'])
            self.assertEqual(loaded['samples'][1]['monotonic'],2.)

    def test_replay_does_not_mix_live_and_recorded_history(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'session.obs.json'
            save_recording(path,'other-host',[sample(1),sample(2)])
            monitor=Monitor()
            monitor.accept(sample(10))
            monitor.openRecording(path)
            monitor.accept(sample(11))
            self.assertTrue(monitor.state['replaying'])
            self.assertEqual(monitor.state['host'],'other-host')
            self.assertEqual(monitor.state['monotonic'],1.)
            self.assertEqual(monitor.state['sampleTimes'],[1.,2.])
            monitor.step(1)
            self.assertEqual(monitor.state['monotonic'],2.)
            monitor.goLive()
            self.assertFalse(monitor.state['replaying'])
            self.assertEqual(monitor.state['monotonic'],11.)
            self.assertEqual(monitor.state['sampleTimes'],[10.,11.])

    def test_playback_obeys_recorded_intervals_and_stops_at_end(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'session.obs.json'
            save_recording(path,'host',[sample(1),sample(2),sample(5)])
            monitor=Monitor(live_enabled=False)
            monitor.openRecording(path)
            with patch('main.time.monotonic',return_value=100.):
                monitor.toggleHold()
            with patch('main.time.monotonic',return_value=101.1):
                monitor.playTick()
            self.assertEqual(monitor.state['position'],1)
            self.assertTrue(monitor.playing)
            with patch('main.time.monotonic',return_value=104.1):
                monitor.playTick()
            self.assertEqual(monitor.state['position'],2)
            self.assertFalse(monitor.playing)
            monitor.goLive()
            self.assertTrue(monitor.state['replaying'])

    def test_invalid_load_leaves_current_view_untouched(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'bad.obs.json'
            path.write_text('{"version":99}')
            monitor=Monitor()
            monitor.accept(sample(10))
            with self.assertRaises(ValueError):monitor.openRecording(path)
            self.assertFalse(monitor.state['replaying'])
            self.assertEqual(monitor.state['monotonic'],10.)

    def test_rejects_bad_order_nan_and_oversized_rows(self):
        base=dict(format='observatory-window',version=1,host='host',samples=[sample(1),sample(2)])
        for key,value in [('monotonic',1.),('cpu',float('nan')),('cores',[0.]*8193)]:
            data=copy.deepcopy(base)
            data['samples'][1][key]=value
            with self.assertRaises(ValueError):validate(data)
        data=copy.deepcopy(base);data['samples'][0]['processes']=[{}]*101
        with self.assertRaises(ValueError):validate(data)

    def test_oversized_file_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'large.obs.json'
            with path.open('wb') as stream:stream.truncate(MAX_BYTES+1)
            with self.assertRaises(ValueError):load_recording(path)

    def test_failed_save_does_not_replace_existing_recording(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'session.obs.json'
            save_recording(path,'host',[sample(1)])
            before=path.read_bytes()
            with self.assertRaises(ValueError):save_recording(path,'host',[])
            self.assertEqual(path.read_bytes(),before)


if __name__=='__main__':unittest.main()
