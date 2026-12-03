import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from histories import find_record, workload_history
from main import Monitor


def row(pid=10, started=1., cpu=4., memory=20.):
    return dict(pid=pid,started=started,name='worker',cpu=cpu,memory=memory,gpuMemory=None)


def sample(index, rows):
    return dict(monotonic=float(index),time=str(index),cpu=10.,gpu={'util':None},processes=rows,families=[],gpuProcesses=[])


class WorkloadHistoryTests(unittest.TestCase):
    def test_missing_rows_are_gaps_and_measured_zero_is_preserved(self):
        samples=[sample(1,[row(cpu=0.)]),sample(2,[]),sample(3,[row(cpu=8.)])]
        history=workload_history(samples,dict(pid=10,started=1.,kind='process'))
        self.assertEqual(history['cpu'],[0.,None,8.])
        self.assertEqual(history['retained'],2)
        self.assertEqual(history['gpuMemory'],[None,None,None])

    def test_reused_pid_cannot_inherit_history(self):
        samples=[sample(1,[row(started=.5)]),sample(2,[row(started=1.)])]
        result=workload_history(samples,dict(pid=10,started=1.,kind='process'))
        self.assertEqual(result['cpu'],[None,4.])

    def test_process_can_be_found_in_gpu_and_family_member_retention(self):
        first=sample(1,[]);first['gpuProcesses']=[row(cpu=2.)]
        second=sample(2,[]);second['families']=[dict(pid=20,started=0.,members=[row(cpu=3.)])]
        self.assertEqual(workload_history([first,second],dict(pid=10,started=1.,kind='process'))['cpu'],[2.,3.])

    def test_family_history_never_falls_back_to_individual_process(self):
        self.assertIsNone(find_record(sample(1,[row()]),dict(pid=10,started=1.,kind='family')))

    def test_selection_survives_inspection_and_theme_changes(self):
        monitor=Monitor()
        monitor.accept(sample(1,[row(cpu=2.)]));monitor.accept(sample(2,[row(cpu=6.)]))
        monitor.select(10,1.,'process')
        monitor.inspect(0);monitor.setTheme('receiver')
        self.assertEqual(monitor.state['selectedRecord']['cpu'],2.)
        self.assertEqual(monitor.state['selectedHistory']['cpu'],[2.,6.])
        monitor.clearSelection()
        self.assertIsNone(monitor.state['selectedRecord'])




class IOHistoryTests(unittest.TestCase):
    def test_hotplug_and_missing_counters_are_gaps(self):
        from histories import io_history
        result=io_history([{'disks':[{'id':'disk:a','readRate':0,'writeRate':2,'busy':0}]},
                           {'interfaces':[{'id':'net:b','rxRate':None,'txRate':5}]},
                           {'disks':[{'id':'disk:a','readRate':3,'writeRate':4,'busy':8}]}])
        self.assertEqual(result['disk:a']['readRate'],[0,None,3])
        self.assertEqual(result['net:b']['rxRate'],[None,None,None])
        self.assertEqual(result['net:b']['txRate'],[None,5,None])

    def test_io_inventory_union_uses_latest_label(self):
        from histories import io_devices
        result=io_devices([{'disks':[{'id':'disk:a','label':'old'}]}, {'disks':[{'id':'disk:a','label':'new'},{'id':'disk:b','label':'other'}]}, {}])
        self.assertEqual(result['disks'],[{'id':'disk:a','label':'new'},{'id':'disk:b','label':'other'}])
        self.assertEqual(result['interfaces'],[])

class SystemMemoryContextTests(unittest.TestCase):
    def test_memory_comparison_tracks_each_sample_capacity_and_hold(self):
        from test_recordings import sample as recording_sample
        monitor=Monitor()
        for index,percent,total in ((1,20.,10.),(2,40.,20.)):
            point=recording_sample(index);point.update(memory=percent,memoryTotal=total);monitor.accept(point)
        self.assertEqual(monitor.state['memoryHistory'],[20.,40.])
        self.assertEqual(monitor.state['memoryTotalMiBHistory'],[10240.,20480.])
        monitor.inspect(0)
        point=recording_sample(3);point.update(memory=70.,memoryTotal=30.);monitor.accept(point)
        self.assertEqual(monitor.state['memoryTotalMiBHistory'],[10240.,20480.])
        monitor.toggleHold()
        self.assertEqual(monitor.state['memoryTotalMiBHistory'],[10240.,20480.,30720.])

class GPUInstrumentHistoryTests(unittest.TestCase):
    def test_thermal_power_fan_history_follows_identity_gaps_and_hold(self):
        monitor=Monitor()
        for i in (1,2,3):
            point=sample(i,[])
            point['gpus']=[dict(id='gpu:a',available=True,util=10,temperature=40+i,power=100+i,fan=0)] if i!=2 else []
            point['gpu']=point['gpus'][0] if point['gpus'] else {'id':'gpu:b','util':99,'temperature':90}
            monitor.accept(point)
        monitor.display_gpu_id='gpu:a';monitor.publish()
        self.assertEqual(monitor.state['gpuTemperatureHistory'],[41,None,43])
        self.assertEqual(monitor.state['gpuPowerHistory'],[101,None,103])
        self.assertEqual(monitor.state['gpuFanHistory'],[0,None,0])
        monitor.inspect(0)
        point=sample(4,[]);point['gpus']=[dict(id='gpu:a',available=True,temperature=60,power=200,fan=50)];monitor.accept(point)
        self.assertEqual(monitor.state['gpuTemperatureHistory'],[41,None,43])
        monitor.toggleHold()
        self.assertEqual(monitor.state['gpuTemperatureHistory'],[41,None,43,60])

class CoreHistoryTests(unittest.TestCase):
    def test_ids_survive_reordering_missing_cores_and_legacy_slots(self):
        from histories import core_history
        result=core_history([{'cpuIds':[2,8],'cores':[0,30]}, {'cpuIds':[8,2],'cores':[40,10]}, {'cpuIds':[8],'cores':[50]}, {'cores':[90]}])
        series={row['id']:row['values'] for row in result['series']}
        self.assertEqual(series['cpu:2'],[0,10,None,None])
        self.assertEqual(series['cpu:8'],[30,40,50,None])
        self.assertEqual(series['slot:0'],[None,None,None,90])
        self.assertEqual(core_history([{'cores':list(range(100))}])['total'],100)
        self.assertEqual(len(core_history([{'cores':list(range(100))}])['series']),64)

    def test_core_history_uses_held_window(self):
        monitor=Monitor()
        for index in (1,2):
            point=sample(index,[]);point.update(cpuIds=[4],cores=[index]);monitor.accept(point)
        monitor.inspect(0)
        point=sample(3,[]);point.update(cpuIds=[4],cores=[3]);monitor.accept(point)
        self.assertEqual(monitor.state['coreHistory']['series'][0]['values'],[1,2])
        monitor.toggleHold()
        self.assertEqual(monitor.state['coreHistory']['series'][0]['values'],[1,2,3])

class SelectedSensorTests(unittest.TestCase):
    def test_sensor_identity_gaps_limits_and_hold(self):
        monitor=Monitor()
        for index in (1,2,3):
            point=sample(index,[])
            point['temperatures']=[{'id':'sensor:cpu','label':'Fixture CPU package','temperature':index-6,'high':85,'critical':95}] if index!=2 else []
            monitor.accept(point)
        monitor.selectTemperatureSensor('sensor:cpu')
        self.assertEqual(monitor.state['thermalHistory'],[-5,None,-3])
        self.assertEqual(monitor.state['thermalRecord']['critical'],95)
        monitor.setTemperatureUnit('F');self.assertEqual(monitor.state['thermalHistory'],[-5,None,-3])
        monitor.inspect(0);point=sample(4,[]);point['temperatures']=[{'id':'sensor:cpu','label':'Fixture CPU package','temperature':50,'high':90,'critical':100}];monitor.accept(point)
        self.assertEqual(monitor.state['thermalRecord']['high'],85)
        self.assertEqual(monitor.state['thermalHistory'],[-5,None,-3])
        monitor.setTheme('receiver');self.assertEqual(monitor.state['thermalSelection'],'sensor:cpu')
        monitor.toggleHold();self.assertEqual(monitor.state['thermalRecord']['high'],90)
        monitor.selectTemperatureSensor('missing');self.assertEqual(monitor.state['thermalSelection'],'sensor:cpu')

    def test_gpu_memory_history_follows_device_and_preserves_zero(self):
        monitor=Monitor()
        for index in (1,2,3):
            point=sample(index,[]);point['gpus']=[{'id':'gpu:a','used':0 if index==1 else 2,'total':8,'util':1}]
            if index!=2:point['gpus'].append({'id':'gpu:b','used':4,'total':16,'util':2})
            point['gpu']=point['gpus'][0];monitor.accept(point)
        monitor.selectGPU('gpu:b');self.assertEqual(monitor.state['gpuMemoryPercentHistory'],[25,None,25])
        monitor.selectGPU('gpu:a');self.assertEqual(monitor.state['gpuMemoryPercentHistory'],[0,25,25])

if __name__=='__main__':unittest.main()
