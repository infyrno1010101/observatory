import copy,tempfile,unittest
from pathlib import Path
from contextlib import nullcontext
from PySide6.QtCore import QCoreApplication
import psutil
from main import Monitor
from process_details import inspect_process
from histories import workload_history
from recordings import save_recording,load_recording


def row(pid,started=100.,name='quiet-process'):
 return {'pid':pid,'started':started,'ppid':1,'name':name,'user':'test','cpu':0.,'cpuOneCore':0.,'memory':2.,'gpuMemory':None}

def sample(t,full):
 return {'monotonic':t,'time':'now','cpu':0.,'cores':[0.],'memory':10.,'memoryUsed':1.,'memoryTotal':10.,'rx':0.,'tx':0.,'disk':1.,'processCount':len(full),'familyCount':0,
         'processes':[row(1,name='busy')],'families':[],'gpuProcesses':[],'alertProcesses':full,
         'gpu':{'available':False,'name':'GPU','reason':'unsupported','processSource':'unavailable','util':None,'used':None,'total':None,'temperature':None,'power':None,'powerLimit':None,'fan':None}}


class InvestigationTests(unittest.TestCase):
 @classmethod
 def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])
 def test_full_search_selects_process_outside_retained_table(self):
  m=Monitor();m.accept(sample(0,[row(1),row(999)]));m.setFilter('quiet-process')
  self.assertEqual(m.rows.rowCount(),2)
  m.setFilter('999');self.assertEqual(m.rows.rows[0]['pid'],999)
  m.select(999,100.,'process');self.assertEqual(m.selection['name'],'quiet-process')
  self.assertNotIn('alertProcesses',m.current)
 def test_pin_retains_future_history_and_pid_reuse_is_unknown(self):
  m=Monitor();m.accept(sample(0,[row(1),row(999)]));m.select(999,100.,'process');m.toggleProcessPin()
  m.accept(sample(1,[row(1),row(999)]));m.accept(sample(2,[row(1),row(999,200.)]))
  history=workload_history(m.visibleSamples(),m.selection)
  self.assertEqual(history['cpu'],[None,0.,None]);self.assertEqual(len(m.pins),1)
  m.unpinProcess(999,100.);self.assertFalse(m.pins)
 def test_hold_search_uses_retained_source_not_current_live(self):
  m=Monitor();m.accept(sample(0,[row(1),row(999)]));m.toggleHold();m.setFilter('999')
  self.assertEqual(m.rows.rowCount(),0);self.assertFalse(m.investigationState['live'])
 def test_pin_limit_and_stale_metadata(self):
  m=Monitor();m.accept(sample(0,[row(i) for i in range(1,12)]))
  for i in range(2,11):m.select(i,100.,'process');m.toggleProcessPin()
  self.assertEqual(len(m.pins),8)
  m.acceptDetails({'pid':2,'started':100.,'available':True,'cmdline':'wrong'})
  self.assertFalse(m.process_details)
 def test_pins_roundtrip_without_private_metadata(self):
  m=Monitor();m.accept(sample(0,[row(999)]));m.select(999,100.,'process');m.toggleProcessPin();m.accept(sample(1,[row(999)]))
  m.acceptDetails({'pid':999,'started':100.,'cmdline':'private --secret','available':True})
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'test.obs.json';save_recording(p,'test',m.visibleSamples());loaded=load_recording(p)
   self.assertEqual(loaded['samples'][-1]['pinnedProcesses'][0]['pid'],999)
   self.assertNotIn('private',p.read_text())
 def test_metadata_identity_and_access_denied(self):
  class Process:
   def create_time(self):return 100.
   def oneshot(self):return nullcontext()
   def ppid(self):return 1
   def exe(self):raise psutil.AccessDenied()
   def cmdline(self):return ['test','space argument']
   def num_threads(self):return 3
   def status(self):return 'sleeping'
  result=inspect_process({'pid':10,'started':100.},lambda pid:Process())
  self.assertTrue(result['available']);self.assertIn('exe: AccessDenied',result['errors']);self.assertEqual(result['cmdline'],"test 'space argument'")
  self.assertFalse(inspect_process({'pid':10,'started':99.},lambda pid:Process())['available'])
