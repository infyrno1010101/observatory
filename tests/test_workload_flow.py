import unittest
from PySide6.QtCore import QCoreApplication
from main import Monitor
from workload_flow import heat_color,PALETTE,UNKNOWN


def row(pid,cpu=1.,started=1.,memory=100.,gpu=None,count=1,known=0):
    return dict(pid=pid,started=started,name=f'worker-{pid}',user='demo',cpu=cpu,memory=memory,gpuMemory=gpu,count=count,gpuKnown=known)


def sample(rows,t=1):
    return dict(time=str(t),monotonic=float(t),cpu=20.,memory=30.,gpu={},processes=rows,families=rows,gpuProcesses=rows)


class FlowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])
    def monitor(self,rows):
        m=Monitor('attractor');m.setView(1);m.accept(sample(rows));return m
    def occupied(self,m):return [r for r in m.flow.state['slots'] if r['occupied']]
    def test_zero_unknown_and_absolute_color(self):
        self.assertEqual(heat_color(None,0),(0.,UNKNOWN))
        self.assertEqual(heat_color(0.,0),(0.,PALETTE[0]))
        m=self.monitor([row(1,.1),row(2,50)])
        c=next(r['color'] for r in self.occupied(m) if r['pid']==1)
        m.accept(sample([row(1,.1),row(2,0)],2))
        self.assertEqual(c,next(r['color'] for r in self.occupied(m) if r['pid']==1))
        self.assertNotEqual(heat_color(.1,0)[1],PALETTE[-1])
    def test_identity_slots_survive_rank_swaps_and_pid_reuse(self):
        m=self.monitor([row(1,5),row(2,2)])
        slots={r['pid']:r['slot'] for r in self.occupied(m)}
        m.accept(sample([row(2,8),row(1,1)],2))
        self.assertEqual(slots,{r['pid']:r['slot'] for r in self.occupied(m)})
        m.select(1,1.,'family');m.accept(sample([row(1,5,started=2.),row(2,2)],3))
        replacement=next(r for r in self.occupied(m) if r['pid']==1)
        self.assertEqual(replacement['started'],2.)
        self.assertFalse(replacement['selected'])
    def test_metric_sort_and_empty_filter_refresh_without_telemetry(self):
        m=self.monitor([row(1,8,memory=2),row(2,1,memory=4000)])
        m.setSort(1);self.assertEqual(m.flow.state['metric'],1)
        self.assertEqual(next(r['pid'] for r in self.occupied(m) if r['rank']==1),2)
        m.setFilter('not-present');self.assertEqual(m.flow.state['visibleCount'],0)
        m.setView(0);self.assertEqual(m.flow.state['kind'],'process')
        m.setSort(2);self.assertEqual(m.flow.state['metric'],2)
    def test_selected_row_pinned_within_filtered_scope(self):
        rows=[row(i,float(30-i)) for i in range(20)]
        m=self.monitor(rows);m.select(19,1.,'family')
        shown=self.occupied(m);self.assertEqual(len(shown),12)
        self.assertTrue(next(r for r in shown if r['pid']==19)['pinned'])
        m.setFilter('worker-1');self.assertTrue(all('worker-1' in r['name'] for r in self.occupied(m)))
    def test_partial_gpu_and_unknown_texture_are_distinct(self):
        m=self.monitor([row(1,gpu=200,count=3,known=1),row(2,gpu=0,count=1,known=1),row(3,gpu=None)])
        m.setSort(2)
        shown={r['pid']:r for r in self.occupied(m)}
        self.assertTrue(shown[1]['partial']);self.assertFalse(shown[2]['partial'])
        self.assertFalse(shown[3]['known'])
        self.assertEqual(m.flow.image.pixelColor(shown[1]['slot'],1).green(),128)
        self.assertEqual(m.flow.image.pixelColor(shown[2]['slot'],1).green(),255)
        self.assertEqual(m.flow.image.pixelColor(shown[3]['slot'],1).green(),0)
        m.setView(2);m.setSort(0);self.assertEqual(m.flow.state['metric'],2)
    def test_hold_and_replay_use_selected_snapshot(self):
        m=self.monitor([row(1,2)])
        m.accept(sample([row(1,8)],2));m.inspect(0)
        self.assertEqual(self.occupied(m)[0]['value'],2)
        rev=m.flow.revision;m.accept(sample([row(1,40)],3));self.assertEqual(m.flow.revision,rev)
        m.toggleHold();self.assertEqual(self.occupied(m)[0]['value'],40)
        m.replay={'host':'demo','samples':[sample([row(1,6)],4),sample([row(1,9)],5)]};m.position=0;m.publish()
        self.assertEqual(self.occupied(m)[0]['value'],6)
        m.inspect(1);self.assertEqual(self.occupied(m)[0]['value'],9)
    def test_same_publication_reuses_texture(self):
        m=self.monitor([row(1,2)]);rev=m.flow.revision;m.flow.refresh();self.assertEqual(m.flow.revision,rev)
        m.setFilter('none');self.assertTrue(all(m.flow.image.pixelColor(i,1).blue()==0 for i in range(12)))

    def test_new_to_view_is_bounded_and_zero_stops_motion(self):
        m=self.monitor([row(1,0)])
        self.assertTrue(self.occupied(m)[0]['newToView'])
        self.assertFalse(m.flow.state['active'])
        m.accept(sample([row(1,0)],2));m.accept(sample([row(1,0)],3))
        self.assertFalse(self.occupied(m)[0]['newToView'])
        m.accept(sample([row(1,None)],4));self.assertFalse(m.flow.state['active'])
        m.accept(sample([row(1,.01)],5));self.assertTrue(m.flow.state['active'])
    def test_saturation_keeps_exact_values_and_metric_scales(self):
        m=self.monitor([row(1,150,memory=24000)])
        r=self.occupied(m)[0];self.assertEqual(r['value'],150);self.assertEqual(r['heat'],1)
        m.setSort(1);r=self.occupied(m)[0]
        self.assertEqual(r['value'],24000);self.assertEqual(r['heat'],1)
        for invalid in [True,False,float('nan'),float('inf'),-1]:
            self.assertEqual(heat_color(invalid,0),(0.,UNKNOWN))

    def test_curved_hit_testing_and_compact_second_page(self):
        from pathlib import Path
        from PySide6.QtQml import QJSEngine
        import json
        engine=QJSEngine()
        geometry=(Path(__file__).resolve().parents[1]/'themes/attractor/WorkloadGeometry.js').read_text()
        engine.evaluate(geometry.replace('.pragma library',''))
        slots=[dict(occupied=True,heat=i/12,seed=i/255) for i in range(12)]
        engine.evaluate('var slots='+json.dumps(slots))
        for start,count,width,height in [(0,12,700,440),(0,6,400,264),(6,6,400,264)]:
            for lane in range(count):
                for t in [.05,.25,.5,.75,.95]:
                    result=engine.evaluate(f'var p=point({t},{lane},{count},{(start+lane)/255},{width},{height}); [p.x,p.y,nearest(p.x,p.y,slots,{start},{count},{width},{height})]').toVariant()
                    self.assertTrue(0<=result[0]<=width and 0<=result[1]<=height,result)
                    self.assertEqual(result[2],start+lane,result)

    def test_contraction_never_leaves_a_whole_empty_page(self):
        m=self.monitor([row(i,100-i) for i in range(12)])
        m.accept(sample([row(i,100-i) for i in range(6,12)],2))
        self.assertEqual(m.flow.state['slotCount'],6)
        self.assertEqual([r['pid'] for r in self.occupied(m)],list(range(6,12)))
    def test_tiny_positive_reading_remains_animated_in_texture(self):
        m=self.monitor([row(1,.00001)])
        self.assertTrue(m.flow.state['active'])
        self.assertGreater(m.flow.image.pixelColor(0,1).red(),0)

    def test_event_horizon_uses_real_workload_directory(self):
        m=Monitor('event-horizon');m.setView(1);m.accept(sample([row(7,12.)]))
        self.assertEqual(self.occupied(m)[0]['pid'],7)
        self.assertEqual(self.occupied(m)[0]['value'],12.)
    def test_horizon_arc_picking_and_empty_slots(self):
        from pathlib import Path
        from PySide6.QtQml import QJSEngine
        import json,math
        engine=QJSEngine();engine.evaluate((Path(__file__).resolve().parents[1]/'themes/event-horizon/OrbitGeometry.js').read_text().replace('.pragma library',''))
        slots=[dict(occupied=True,heat=.5) for i in range(12)]
        engine.evaluate('var slots='+json.dumps(slots))
        for start,count,w,h in [(0,12,700,390),(0,6,480,250),(6,6,480,250)]:
            for lane in range(count):
                a=-math.pi/2+2*math.pi*(lane+.5)/count;r=min(w,h)*.24*1.30
                x=w/2+math.cos(a)*r;y=h/2+math.sin(a)*r
                self.assertEqual(engine.evaluate(f'pick({x},{y},slots,{start},{count},{w},{h})').toInt(),start+lane)
            self.assertEqual(engine.evaluate(f'pick({w/2},{h/2},slots,{start},{count},{w},{h})').toInt(),-1)
        engine.evaluate('slots[0].occupied=false')
        self.assertEqual(engine.evaluate('pick(273.25,61.8,slots,0,6,480,250)').toInt(),-1)
