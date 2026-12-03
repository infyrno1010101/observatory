import copy
from pathlib import Path
import sys
import tempfile
import unittest
from types import SimpleNamespace as NS
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from io_sampler import IOSampler
from recordings import validate
from test_recordings import sample


class Provider:
    def __init__(self):
        self.disk={'sda':NS(read_bytes=100,write_bytes=200,busy_time=500)}
        self.net={'eth0':NS(bytes_recv=300,bytes_sent=400)}
    def disk_io_counters(self,**kwargs):return self.disk
    def net_io_counters(self,**kwargs):return self.net
    def net_if_stats(self):return {'eth0':NS(isup=True,speed=1000,mtu=1500)}
    def disk_partitions(self,**kwargs):return [NS(device='/dev/sda1',mountpoint='/',fstype='ext4'),NS(device='server:/share',mountpoint='/net',fstype='nfs')]
    def disk_usage(self,mount):
        assert mount=='/','Remote mount must not be queried'
        return NS(total=1000,used=600,free=350)


class IOTests(unittest.TestCase):
    def test_initial_unknown_rates_then_elapsed_rates_and_busy(self):
        p=Provider();s=IOSampler(p,None);first=s.sample(10)
        self.assertIsNone(first['disks'][0]['readRate']);self.assertIsNone(first['interfaces'][0]['rxRate'])
        p.disk={'sda':NS(read_bytes=500,write_bytes=800,busy_time=1500)}
        p.net={'eth0':NS(bytes_recv=2300,bytes_sent=1400)}
        result=s.sample(12)
        self.assertEqual(result['disks'][0],dict(id='disk:sda',label='sda',readRate=200,writeRate=300,busy=50))
        self.assertEqual(result['interfaces'][0]['rxRate'],1000)
        self.assertTrue(result['interfaces'][0]['isUp'])
        self.assertEqual(result['volumes'][0]['freePercent'],35)

    def test_reset_disappearance_reappearance_and_clock_reset_are_unknown(self):
        p=Provider();s=IOSampler(p,None);s.sample(10)
        p.net={'eth0':NS(bytes_recv=1,bytes_sent=2)}
        self.assertIsNone(s.sample(11)['interfaces'][0]['rxRate'])
        p.net={};s.sample(12)
        p.net={'eth0':NS(bytes_recv=10,bytes_sent=20)}
        self.assertIsNone(s.sample(13)['interfaces'][0]['rxRate'])
        self.assertIsNone(s.sample(13)['disks'][0]['readRate'])

    def test_partition_counters_excluded_and_unknown_busy_supported(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'sda1').mkdir();(root/'sda1/partition').write_text('1')
            p=Provider();p.disk['sda1']=NS(read_bytes=100,write_bytes=200)
            p.disk['sda']=NS(read_bytes=100,write_bytes=200)
            s=IOSampler(p,root);s.sample(1);r=s.sample(2)
            self.assertEqual(len(r['disks']),1);self.assertIsNone(r['disks'][0]['busy'])

    def test_replacement_with_same_kernel_name_resets_baseline(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'sda/device').mkdir(parents=True)
            serial=root/'sda/device/serial';serial.write_text('first-drive')
            p=Provider();sampler=IOSampler(p,root);first=sampler.sample(1)
            serial.write_text('replacement-drive')
            p.disk={'sda':NS(read_bytes=10000,write_bytes=20000,busy_time=3000)}
            second=sampler.sample(2)
            self.assertNotEqual(first['disks'][0]['id'],second['disks'][0]['id'])
            self.assertIsNone(second['disks'][0]['readRate'])
            self.assertNotIn('replacement-drive',second['disks'][0]['id'])
            self.assertIsNotNone(sampler.sample(3)['disks'][0]['readRate'])

    def test_inventory_read_errors_do_not_prevent_other_metrics(self):
        p=Provider()
        def denied(*args,**kwargs):raise PermissionError('denied')
        p.disk_io_counters=denied;p.net_if_stats=denied;p.disk_partitions=denied
        result=IOSampler(p,None).sample(1)
        self.assertEqual(result['disks'],[]);self.assertEqual(result['volumes'],[])
        self.assertIsNone(result['interfaces'][0]['isUp'])
        self.assertIsNone(result['interfaces'][0]['rxRate'])

    def test_live_counter_families_use_their_own_read_time(self):
        p=Provider();times=iter((10.,10.2,12.,12.7))
        sampler=IOSampler(p,None,clock=lambda:next(times));sampler.sample()
        # External process work / disk identity reads can vary independently of
        # the time that network counters are observed.
        p.disk={'sda':NS(read_bytes=500,write_bytes=800,busy_time=1500)}
        p.net={'eth0':NS(bytes_recv=2800,bytes_sent=1650)}
        result=sampler.sample()
        self.assertEqual(result['disks'][0]['readRate'],200.)
        self.assertAlmostEqual(result['interfaces'][0]['rxRate'],1000.)
        self.assertAlmostEqual(result['interfaces'][0]['txRate'],500.)

    def test_long_mount_path_does_not_break_recording_or_alert_identity(self):
        p=Provider();mount='/'+('/long-directory'*100)
        p.disk_partitions=lambda **kwargs:[NS(device='/dev/sda1',mountpoint=mount,fstype='ext4')]
        p.disk_usage=lambda mount:NS(total=1000,used=600,free=350)
        payload=sample(1);payload.update(IOSampler(p,None).sample(1))
        volume=payload['volumes'][0]
        self.assertLessEqual(len(volume['id']),500)
        self.assertLessEqual(len(volume['label']),600)
        self.assertEqual(volume['mount'],mount)
        self.assertIs(validate(dict(format='observatory-window',version=1,host='host',samples=[payload]))['samples'][0],payload)

    def test_down_and_unknown_interfaces_and_reset_aggregate_are_unknown(self):
        p=Provider();sampler=IOSampler(p,None);sampler.sample(1)
        p.net={'eth0':NS(bytes_recv=1048876,bytes_sent=1048976)}
        result=sampler.sample(2)
        self.assertEqual(sampler.aggregate_rate(result['interfaces'],'rxRate'),1.)
        p.net_if_stats=lambda:{'eth0':NS(isup=False,speed=1000,mtu=1500)}
        result=sampler.sample(3)
        self.assertIsNone(result['interfaces'][0]['rxRate'])
        self.assertIsNone(sampler.aggregate_rate(result['interfaces'],'rxRate'))
        self.assertIsNone(sampler.aggregate_rate([{'isUp':True,'rxRate':None}],'rxRate'))
        self.assertIsNone(sampler.aggregate_rate([{'isUp':None,'rxRate':1}],'rxRate'))
        payload=sample(1);payload.update(rx=None,tx=None)
        self.assertTrue(validate(dict(format='observatory-window',version=1,host='host',samples=[payload])))

    def test_optional_recording_io_roundtrip_and_reject_bad_values(self):
        payload=sample(1);payload.update(IOSampler(Provider(),None).sample(1))
        document=dict(format='observatory-window',version=1,host='host',samples=[payload])
        self.assertIs(validate(document),document)
        for key,field,value in [('disks','busy',101),('interfaces','isUp','yes'),('volumes','freePercent',-1),('disks','readRate',float('nan')),('interfaces','rxRate',10**1000)]:
            bad=copy.deepcopy(document);bad['samples'][0][key][0][field]=value
            with self.assertRaises(ValueError):validate(bad)
        bad=copy.deepcopy(document);bad['samples'][0]['disks']*=2
        with self.assertRaises(ValueError):validate(bad)
        bad=copy.deepcopy(document);bad['samples'][0]['interfaces'][0]['id']=bad['samples'][0]['disks'][0]['id']
        with self.assertRaises(ValueError):validate(bad)
        self.assertTrue(validate(dict(format='observatory-window',version=1,host='host',samples=[sample(1)])))

if __name__=='__main__':unittest.main()
