import unittest,math,json
from pathlib import Path
from PySide6.QtCore import QCoreApplication
from PySide6.QtQml import QJSEngine
from main import Monitor
from process_stars import LIMIT

def row(pid,cpu=1.,memory=100.,started=1.,gpu=None,count=1,known=0):
    return dict(pid=pid,started=started,name='worker-'+str(pid),user='demo',cpu=cpu,memory=memory,gpuMemory=gpu,count=count,gpuKnown=known)
def sample(rows,t):return dict(monotonic=float(t),time=str(t),cpu=20.,cores=[20.]*8,memory=30.,gpu={},processes=rows,families=rows,gpuProcesses=rows)
class StarTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])
    def monitor(self,rows):
        m=Monitor('event-horizon');m.setView(1);m.accept(sample(rows,1));return m
    def shown(self,m):return [r for r in m.stars.state['slots'] if r['occupied']]
    def get(self,m,pid):return next(r for r in self.shown(m) if r['pid']==pid)
    def test_balanced_bounded_population_and_scope_ram(self):
        rows=[row(i,cpu=100-i,memory=100+i) for i in range(60)]+[row(99,cpu=0,memory=10000)]
        m=self.monitor(rows);self.assertEqual(len(self.shown(m)),LIMIT)
        self.assertTrue(any(r['pid']==0 for r in self.shown(m)));self.assertTrue(any(r['pid']==99 for r in self.shown(m)))
        self.assertEqual(m.stars.state['scopeRamMiB'],sum(r['memory'] for r in rows))
        r=self.get(m,0);self.assertAlmostEqual(r['ramShare'],100/sum(x['memory'] for x in rows))
        radius=r['radius'];m.select(0,1.,'family');m.setSort(1);self.assertEqual(self.get(m,0)['radius'],radius)
    def test_area_ratio_and_caps(self):
        m=self.monitor([row(1,memory=1),row(2,memory=4),row(3,memory=1000)])
        a,b=self.get(m,1),self.get(m,2)
        self.assertTrue(a['sizeClamped']);self.assertTrue(self.get(m,3)['sizeClamped'])
        m=self.monitor([row(i,memory=100 if i<20 else 400) for i in range(40)])
        a,b=next(r for r in self.shown(m) if r['memory']==100),next(r for r in self.shown(m) if r['memory']==400)
        self.assertAlmostEqual((b['radius']/a['radius'])**2,4,delta=.12)
    def test_stable_slots_identity_reuse_and_selected_pin(self):
        rows=[row(i,cpu=60-i,memory=100+i) for i in range(60)]
        m=self.monitor(rows);m.select(40,1.,'family');self.assertTrue(self.get(m,40)['selected'])
        old=self.get(m,40);m.accept(sample([dict(r,cpu=(r['pid']%10)) for r in rows],2))
        self.assertEqual(self.get(m,40)['slot'],old['slot'])
        m.accept(sample([dict(r,started=2.) if r['pid']==40 else r for r in rows],3))
        self.assertFalse(any(r['selected'] for r in self.shown(m)))
        self.assertFalse(any(r['key']==old['key'] for r in self.shown(m)))
    def test_dwell_then_replace_and_filter_immediate(self):
        rows=[row(i,cpu=100-i,memory=100-i) for i in range(40)]
        m=self.monitor(rows);initial={r['key'] for r in self.shown(m)}
        rows=[dict(r,cpu=200 if r['pid']==39 else r['cpu']) for r in rows]
        m.accept(sample(rows,2));self.assertEqual(initial,{r['key'] for r in self.shown(m)})
        m.accept(sample(rows,15));self.assertTrue(any(r['pid']==39 for r in self.shown(m)))
        m.setFilter('worker-39');self.assertEqual(len(self.shown(m)),1)
        m.setFilter('nothing-matches');self.assertEqual(m.stars.state['visibleCount'],0)
    def test_unknown_zero_partial_gpu_and_unknown_ram(self):
        m=self.monitor([row(1,cpu=None,memory=None),row(2,cpu=0,memory=0),row(3,gpu=200,count=3,known=1)])
        self.assertFalse(self.get(m,1)['known']);self.assertFalse(self.get(m,1)['ramKnown'])
        self.assertAlmostEqual(self.get(m,1)['radius'],6,delta=.05)
        self.assertNotEqual(self.get(m,1)['radius'],self.get(m,2)['radius'])
        self.assertTrue(self.get(m,2)['known']);self.assertTrue(self.get(m,2)['ramKnown'])
        self.assertNotEqual(self.get(m,1)['color'],self.get(m,2)['color'])
        m.setSort(2);r=self.get(m,3);self.assertTrue(r['partial']);self.assertEqual(m.stars.image.pixelColor(r['slot'],1).green(),128)
    def test_offset_guard_hold_replay_and_no_redundant_upload(self):
        m=self.monitor([row(1,2.)]);r=self.get(m,1)
        self.assertTrue(m.stars.setOffset(r['slot'],r['key'],5.))
        self.assertEqual(self.get(m,1)['phaseOffset'],5.)
        self.assertFalse(m.stars.setOffset(r['slot'],'wrong-identity',8.))
        rev=m.stars.revision;m.stars.refresh();self.assertEqual(rev,m.stars.revision)
        m.accept(sample([row(1,8.)],2));m.inspect(0);self.assertEqual(self.get(m,1)['value'],2.)
        self.assertEqual(self.get(m,1)['phaseOffset'],0.)
        self.assertFalse(m.stars.setOffset(r['slot'],r['key'],10.))
        m.replay={'host':'demo','samples':[sample([row(1,6)],4),sample([row(1,9)],5)]};m.position=0;m.publish()
        self.assertEqual(self.get(m,1)['value'],6);m.inspect(1);self.assertEqual(self.get(m,1)['value'],9)
    def test_inactive_model_skips_publications(self):
        m=self.monitor([row(1)]);rev=m.stars.revision;m.stars.setActive(False)
        m.accept(sample([row(2)],2));self.assertEqual(m.stars.revision,rev)
        m.stars.setActive(True);self.assertEqual(self.shown(m)[0]['pid'],2)
    def test_pin_release_preserves_readings_and_other_gpu_texels(self):
        m=self.monitor([row(i,cpu=i/10,memory=100+i) for i in range(40)])
        before=m.stars.state;image=m.stars.image.copy();r=self.shown(m)[0]
        self.assertTrue(m.stars.setOffset(r['slot'],r['key'],-5.))
        after=m.stars.state;updated=self.get(m,r['pid'])
        self.assertEqual(updated,dict(r,phaseOffset=235.))
        self.assertEqual(after['displaySlots'],before['displaySlots'])
        self.assertEqual(after['scopeRamMiB'],before['scopeRamMiB'])
        for y in range(5):
            for x in range(LIMIT):
                if (x,y)!=(r['slot'],4):self.assertEqual(image.pixel(x,y),m.stars.image.pixel(x,y))
        encoded=m.stars.image.pixelColor(r['slot'],4)
        self.assertAlmostEqual((encoded.red()*256+encoded.green())/65535*240,235.,delta=.004)
        revision=m.stars.revision
        self.assertTrue(m.stars.setOffset(r['slot'],r['key'],235.));self.assertEqual(m.stars.revision,revision)
    def test_geometry_pin_period_handoff_and_pick(self):
        engine=QJSEngine();engine.evaluate((Path(__file__).resolve().parents[1]/'themes/event-horizon/StarGeometry.js').read_text().replace('.pragma library',''))
        r=dict(slot=0,occupied=True,radius=6.,seed=0.,angle=.2,phaseOffset=0.)
        engine.evaluate('var row='+json.dumps(r)+';var pin={x:-1,y:0,z:-1,w:0};')
        a=engine.evaluate('point(row,40,0,700,390,pin)').toVariant();b=engine.evaluate('point(row,280,0,700,390,pin)').toVariant()
        self.assertAlmostEqual(a['x'],b['x']);self.assertAlmostEqual(a['y'],b['y'])
        alpha=engine.evaluate('point(row,1,0,700,390,pin).alpha+point(row,1,1,700,390,pin).alpha').toNumber();self.assertAlmostEqual(alpha,1.)
        engine.evaluate('pin.x=0;pin.y=40;')
        b=engine.evaluate('point(row,180,0,700,390,pin)').toVariant();self.assertAlmostEqual(a['x'],b['x'])
        self.assertEqual(engine.evaluate(f'pick({a["x"]},{a["y"]},[row],180,700,390,pin).slot').toInt(),0)
        self.assertTrue(engine.evaluate('pick(350,195,[row],180,700,390,pin)===null').toBool())
        engine.evaluate('pin.y=1;var copies={x:1,y:0};')
        self.assertEqual(engine.evaluate('point(row,180,0,700,390,pin,copies).alpha').toNumber(),0)
        self.assertEqual(engine.evaluate('point(row,180,1,700,390,pin,copies).alpha').toNumber(),1)

    def test_hold_current_preserves_population_and_offsets(self):
        rows=[row(i,cpu=100-i,memory=100-i) for i in range(40)]
        m=self.monitor(rows);r=self.get(m,0);m.stars.setOffset(r['slot'],r['key'],15.)
        rows[-1]['cpu']=200;m.accept(sample(rows,2))
        before=[r.get('key') for r in m.stars.state['slots']];m.toggleHold()
        self.assertFalse(m.stars.state['canonical']);self.assertEqual(before,[r.get('key') for r in m.stars.state['slots']])
        self.assertEqual(self.get(m,0)['phaseOffset'],15.)
        m.inspect(0);self.assertTrue(m.stars.state['canonical']);self.assertEqual(self.get(m,0)['phaseOffset'],0.)
        m.toggleHold();self.assertTrue(all(r['phaseOffset']==0 for r in self.shown(m)))
    def test_many_replay_identities_keep_maps_bounded_and_scope_explicit(self):
        m=self.monitor([row(i,cpu=float(i),memory=float(i+1)) for i in range(501)])
        self.assertEqual(m.stars.state['directoryCount'],500);self.assertEqual(len(self.shown(m)),32)
        self.assertEqual(m.stars.state['scopeRamMiB'],sum(r['memory'] for r in m.rows.rows))
        samples=[sample([row(i*100+j,started=float(i+1)) for j in range(40)],i+10) for i in range(40)]
        m.replay={'host':'demo','samples':samples}
        for i in range(40):
            m.position=i;m.publish()
            self.assertLessEqual(len(m.stars._offsets),32);self.assertLessEqual(len(m.stars._slots),32)
            self.assertEqual(len({r['key'] for r in self.shown(m)}),len(self.shown(m)))
