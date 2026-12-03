import tempfile
from pathlib import Path
from types import SimpleNamespace
import unittest
from alerts import AlertEngine,clean_config
from alert_targets import catalog,reading
from hardware import Hardware
from main import GPU,Monitor


def sample(t):
    return {'monotonic':t,'cpu':50,'cores':[100,0,100,0],'cpuIds':[0,1,8,9],'memory':30,
            'cpus':[{'id':'0','label':'CPU package 0','threads':2,'util':50},{'id':'1','label':'CPU package 1','threads':2,'util':50}],
            'gpus':[{'id':'uuid-A','index':0,'name':'A','available':True,'util':100,'used':4,'total':8},
                    {'id':'uuid-B','index':1,'name':'B','available':True,'util':0,'used':2,'total':24}],
            'temperatures':[{'id':'coretemp:Package id 1:0','label':'coretemp / Package id 1','temperature':85}],
            'alertProcesses':[{'pid':41,'started':100.,'name':'worker','cpu':25,'memory':512},
                              {'pid':42,'started':101.,'name':'worker','cpu':12.5,'memory':256}]}


def custom(identity,target,metric='util',threshold=100,duration=0):
    return {'id':identity,'target':target,'metric':metric,'threshold':threshold,'duration':duration,'enabled':True,'label':identity}


class TargetAlertTests(unittest.TestCase):
    def test_two_gpu_rules_have_independent_durations_and_uuid_identity(self):
        a=AlertEngine({'custom':[custom('fast',{'kind':'gpu','selector':'uuid-A'}),custom('slow',{'kind':'gpu','selector':'uuid-A'},duration=3)]})
        a.evaluate(sample(0));self.assertEqual(set(a.active),{'custom:fast'})
        for t in (1,2,3):
            s=sample(t);s['gpus'].reverse();a.evaluate(s)
        self.assertEqual(set(a.active),{'custom:fast','custom:slow'})
        self.assertEqual(len(a.events),2)

    def test_cpu_packages_logical_ids_and_temperature_sensor(self):
        s=sample(0)
        self.assertEqual(reading(s,{'kind':'cpu-package','selector':'1'},'cpu'),50)
        self.assertEqual(reading(s,{'kind':'cpu-core','selector':'8'},'cpu'),100)
        self.assertIsNone(reading(s,{'kind':'cpu-core','selector':'2'},'cpu'))
        self.assertEqual(reading(s,{'kind':'sensor','selector':s['temperatures'][0]['id']},'temperature'),85)
        self.assertIn('gpu:uuid-B',[t['id'] for t in catalog(s)])

    def test_process_cpu_one_core_scale_memory_and_pid_reuse(self):
        s=sample(0);target={'kind':'process','pid':41,'started':100.}
        self.assertEqual(reading(s,target,'cpu'),100)
        self.assertEqual(reading(s,{'kind':'process-name','selector':'worker'},'cpu'),150)
        self.assertEqual(reading(s,{'kind':'process-name','selector':'worker'},'rss'),768)
        s['alertProcesses'][0]['started']=200.
        self.assertIsNone(reading(s,target,'cpu'))

    def test_missing_gpu_records_unknown_not_zero_or_recovery(self):
        a=AlertEngine({'custom':[custom('card',{'kind':'gpu','selector':'uuid-A'})]})
        a.evaluate(sample(0));s=sample(1);s['gpus']=[];a.evaluate(s)
        self.assertFalse(a.active);self.assertEqual(a.events[-1]['kind'],'unavailable')

    def test_per_quick_rule_duration_overrides_default(self):
        a=AlertEngine({'dwell':20,'rules':{'cpu':{'enabled':True,'threshold':50,'duration':0},'memory':{'enabled':True,'threshold':30,'duration':2}}})
        a.evaluate(sample(0));self.assertIn('cpu',a.active);self.assertNotIn('memory',a.active)
        a.evaluate(sample(1));a.evaluate(sample(2));self.assertIn('memory',a.active)

    def test_invalid_custom_rules_rejected_and_rule_count_bounded(self):
        bad=custom('bad',{'kind':'gpu','selector':'uuid-A'},metric='rss')
        self.assertEqual(clean_config({'custom':[bad]})['custom'],[])
        rules=[custom(str(i),{'kind':'gpu','selector':'uuid-A'}) for i in range(80)]
        self.assertEqual(len(clean_config({'custom':rules})['custom']),64)

    def test_io_catalog_units_and_low_free_space(self):
        s=sample(0);s.update(disks=[{'id':'disk:nvme0n1','label':'nvme0n1','busy':95}],
            volumes=[{'id':'volume:/dev/nvme0n1p1:/','label':'/','freePercent':8}],
            interfaces=[{'id':'net:eth0','label':'eth0','rxRate':10*1048576,'txRate':2.5*1048576,'isUp':True}])
        targets={t['id']:t for t in catalog(s)}
        self.assertEqual(targets['net:eth0']['metrics'][0]['unit'],'MiB/s')
        self.assertEqual(reading(s,targets['disk:nvme0n1']['target'],'busy'),95)
        self.assertEqual(reading(s,targets['volume:/dev/nvme0n1p1:/']['target'],'spaceUsed'),92)
        self.assertEqual(reading(s,targets['net:eth0']['target'],'txRate'),2.5)
        s['interfaces'][0]['isUp']=False
        self.assertIsNone(reading(s,targets['net:eth0']['target'],'rxRate'))

    def test_io_dwell_hysteresis_disconnect_and_invalid_rates(self):
        target={'kind':'interface','selector':'net:eth0'}
        a=AlertEngine({'custom':[custom('traffic',target,'rxRate',2.5,2)]})
        def traffic(t,rate=3,up=True):
            s=sample(t);s['interfaces']=[{'id':'net:eth0','label':'eth0','isUp':up,'rxRate':rate*1048576 if rate is not None else None}];return s
        a.evaluate(traffic(0));a.evaluate(traffic(1));self.assertFalse(a.active)
        a.evaluate(traffic(2));self.assertTrue(a.active)
        a.evaluate(traffic(3,2.4));self.assertTrue(a.active)
        a.evaluate(traffic(4,2.2));self.assertFalse(a.active);self.assertEqual(a.events[-1]['kind'],'recovered')
        for t in (5,6,7):a.evaluate(traffic(t))
        self.assertTrue(a.active);a.evaluate(traffic(8,up=False))
        self.assertEqual(a.events[-1]['kind'],'unavailable')
        for value in (None,float('nan'),float('inf'),-1):self.assertIsNone(reading(traffic(9,value),target,'rxRate'))
        self.assertIsNone(reading(sample(10),target,'rxRate'))
        for value in (float('nan'),float('inf'),0,1048577):
            self.assertFalse(clean_config({'custom':[custom('invalid',target,'rxRate',value)]})['custom'])

    def test_small_network_threshold_can_recover_above_zero(self):
        target={'kind':'interface','selector':'net:slow'}
        a=AlertEngine({'custom':[custom('slow',target,'rxRate',0.1)]})
        self.assertEqual(a.config['custom'][0]['threshold'],0.1)
        def at(t,rate):return dict(sample(t),interfaces=[{'id':'net:slow','isUp':True,'rxRate':rate*1048576}])
        a.evaluate(at(0,0.11));self.assertTrue(a.active)
        a.evaluate(at(1,0.09));self.assertTrue(a.active)
        a.evaluate(at(2,0.07));self.assertFalse(a.active)
        self.assertEqual(a.events[-1]['kind'],'recovered')
        self.assertFalse(clean_config({'custom':[custom('tiny',target,'rxRate',0.01)]})['custom'])

    def test_monitor_preserves_fractional_catalogue_and_edit_minima(self):
        m=Monitor(live_enabled=False)
        s=sample(0);s['interfaces']=[{'id':'net:slow','label':'slow link','isUp':True,'rxRate':0,'txRate':0}]
        m.alert_targets=catalog(s)
        target=next(t for t in m.alertTargets if t['id']=='net:slow')
        self.assertTrue(all(metric['minimum']==0.1 and metric['unit']=='MiB/s' for metric in target['metrics']))
        m.addTargetAlert('net:slow','rxRate',0.5,2)
        rule=m.alertState['custom'][0]
        self.assertEqual(rule['minimum'],0.1)
        self.assertEqual(rule['displayThreshold'],0.5)
        m.updateTargetAlert(rule['id'],0.1,5)
        edited=m.alertState['custom'][0]
        self.assertEqual((edited['threshold'],edited['displayThreshold'],edited['minimum'],edited['duration']),(0.1,0.1,0.1,5))

    def test_low_free_alert_trigger_recovery_and_unknown_boundaries(self):
        target={'kind':'volume','selector':'volume:disk:/data'}
        a=AlertEngine({'custom':[custom('space',target,'spaceUsed',90)]})
        def at(t,free):return dict(sample(t),volumes=[{'id':target['selector'],'freePercent':free}])
        a.evaluate(at(0,10));self.assertTrue(a.active)
        a.evaluate(at(1,12.9));self.assertTrue(a.active)
        a.evaluate(at(2,13));self.assertFalse(a.active)
        self.assertEqual(a.events[-1]['kind'],'recovered')
        a.evaluate(at(3,9));self.assertTrue(a.active)
        a.evaluate(at(4,None));self.assertFalse(a.active)
        self.assertEqual(a.events[-1]['kind'],'unavailable')
        for free in (-1,101,float('nan'),float('inf')):
            self.assertIsNone(reading(at(5,free),target,'spaceUsed'))

    def test_topology_respects_non_contiguous_ids(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            for identity,package in ((0,0),(1,0),(8,1),(9,1)):
                file=root/f'cpu{identity}/topology/physical_package_id';file.parent.mkdir(parents=True);file.write_text(str(package))
            reading_data=SimpleNamespace(label='Package id 1',current=82,high=90,critical=100)
            hardware=Hardware(root,lambda:{'coretemp':[reading_data]},stat_path=None)
            result=hardware.sample([0,0,100,100])
            self.assertEqual(result['cpuIds'],[0,1,8,9]);self.assertEqual(result['cpus'][1]['util'],100)
            self.assertEqual(result['temperatures'][0]['label'],'coretemp / Package id 1 [channel 0]')

    def test_custom_rule_configuration_survives_restart(self):
        from preferences import save_preferences,load_preferences
        config=clean_config({'custom':[custom('second-card',{'kind':'gpu','selector':'uuid-B'},duration=30)]})
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'prefs.json';save_preferences(path,{'alerts':config})
            restored=load_preferences(path)['alerts']['custom'][0]
            self.assertEqual(restored['target']['selector'],'uuid-B');self.assertEqual(restored['duration'],30)

    def test_hwmon_devices_with_same_labels_have_distinct_stable_ids(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);cpu=root/'cpu';cpu.mkdir();hwmon=root/'hwmon';hwmon.mkdir()
            for index in (0,1):
                chip=hwmon/f'hwmon{index}';chip.mkdir();device=root/f'nvme{index}';device.mkdir()
                (chip/'device').symlink_to(device,target_is_directory=True)
                (chip/'name').write_text('nvme');(chip/'temp1_input').write_text('50000');(chip/'temp1_label').write_text('Composite')
            temperatures=Hardware(cpu,stat_path=None,hwmon_root=hwmon).sample([])['temperatures']
            self.assertNotEqual(temperatures[0]['id'],temperatures[1]['id'])
            self.assertNotEqual(temperatures[0]['label'],temperatures[1]['label'])

    def test_gpu_enumeration_reads_each_device(self):
        gpu=GPU.__new__(GPU)
        def count(pointer):pointer._obj.value=2;return 0
        gpu.lib=SimpleNamespace(nvmlDeviceGetCount_v2=count)
        gpu.sample=lambda index:{'index':index}
        self.assertEqual(gpu.sample_all(),[{'index':0},{'index':1}])
