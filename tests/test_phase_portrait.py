import unittest
from phase_portrait import build_portrait, nice_max, PortraitModel
from PySide6.QtCore import QObject, Signal


def sample(t=0, **extra):
    return dict(monotonic=t,cpu=5.,memory=30.,pressure={'cpu':2.,'memory':0.,'io':1.},
                disks=[dict(id='a',label='Disk A',readRate=2**20,writeRate=2**20)],**extra)


class PortraitTests(unittest.TestCase):
    def test_missing_pressure_and_first_interval_are_gaps(self):
        a=sample();a['cpu']=None
        b=sample(1);b['pressure']={}
        c=sample(2)
        state,image=build_portrait([a,b,c])
        self.assertEqual([p['valid'] for p in state['planes'][0]['points']],[False,False,True])
        self.assertFalse(state['planes'][0]['points'][2]['connected'])
        self.assertEqual(image.pixelColor(1,8).red(),0)
        self.assertEqual(image.pixelColor(2,8).red(),255)

    def test_zero_is_valid_and_precision_exceeds_eight_bits(self):
        a=sample();a['cpu']=0.;a['pressure']['cpu']=0.
        b=sample(1);b['cpu']=.1234
        state,image=build_portrait([a,b])
        self.assertTrue(state['planes'][0]['points'][0]['valid'])
        pixel=image.pixelColor(1,0)
        decoded=(pixel.red()*256+pixel.green())/65535*100
        self.assertAlmostEqual(decoded,.1234,delta=.001)

    def test_outage_does_not_join(self):
        state,_=build_portrait([sample(t) for t in [0,1.5,3,30,31.5]])
        self.assertEqual([p['connected'] for p in state['planes'][0]['points']],[False,True,True,False,True])

    def test_one_disk_and_disappearing_selection(self):
        a=sample();a['disks'].append(dict(id='b',label='Disk B',readRate=99*2**20,writeRate=2**20))
        b=sample(1);b['disks']=[]
        state,_=build_portrait([a,b],'a')
        self.assertEqual(state['planes'][2]['points'][0]['x'],2.)
        self.assertFalse(state['planes'][2]['points'][1]['valid'])
        self.assertEqual(state['diskId'],'a')
        self.assertEqual(state['planes'][2]['xMax'],2.)
        state,_=build_portrait([a],'b');self.assertEqual(state['planes'][2]['xMax'],100.)

    def test_gpu_identity_missing_vram_and_bounded_history(self):
        rows=[]
        for t in range(200):
            a=sample(t);a['gpus']=[dict(id='g1',util=20.,used=2.,total=8.),dict(id='g2',util=90.,used=None,total=8.)];rows.append(a)
        state,_=build_portrait(rows,gpu_id='g1')
        self.assertEqual(state['count'],120)
        self.assertEqual(state['planes'][3]['points'][-1]['y'],25.)
        state,_=build_portrait(rows,gpu_id='g2')
        self.assertFalse(state['planes'][3]['points'][-1]['valid'])
        state,_=build_portrait(rows,gpu_id='gone')
        self.assertIsNone(state['planes'][3]['points'][-1]['x'])

    def test_nice_range(self):
        for a,b in [(0,1),(.12,.2),(2,2),(2.1,5),(11,20),(130,200)]:self.assertAlmostEqual(nice_max(a),b)


class FakeMonitor(QObject):
    changed=Signal()
    def __init__(self):
        super().__init__();self.theme_data={'id':'attractor'};self.display_gpu_id='';self.samples=[sample(i) for i in range(4)]
    def visibleSamples(self):return self.samples


class PortraitModelTests(unittest.TestCase):
    def test_cursor_reuses_texture_and_references_survive_inactive_theme(self):
        monitor=FakeMonitor();model=PortraitModel(monitor);revision=model.revision
        monitor.changed.emit();self.assertEqual(model.revision,revision)
        self.assertIs(model._samples[0],monitor.samples[0])
        monitor.theme_data={'id':'modern'};monitor.samples=[sample(10)];monitor.changed.emit()
        self.assertEqual(model.revision,revision)
        monitor.theme_data={'id':'attractor'};monitor.changed.emit()
        self.assertEqual(model.revision,revision+1)
        self.assertIs(model._samples[0],monitor.samples[0])

    def test_invalid_disk_rejected_and_opaque_unused_cells(self):
        monitor=FakeMonitor();model=PortraitModel(monitor);revision=model.revision
        model.selectDisk('missing');self.assertEqual(model.revision,revision)
        image=model.image
        for y in range(12):
            for x in range(120):self.assertEqual(image.pixelColor(x,y).alpha(),255)

    def test_decode_y_time_and_gap_flags(self):
        state,image=build_portrait([sample(0),sample(1),sample(2)])
        for i,p in enumerate(state['planes'][0]['points']):
            a=image.pixelColor(i,0);b=image.pixelColor(i,4);c=image.pixelColor(i,8)
            self.assertAlmostEqual((a.blue()*256+b.red())/65535,p['ny'],delta=1/65535)
            self.assertAlmostEqual((b.green()*256+b.blue())/65535,p['t'],delta=1/65535)
            self.assertEqual(c.green()==255,p['connected'])
