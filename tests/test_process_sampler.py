import sys
import tempfile
import os
import unittest
from pathlib import Path
from types import SimpleNamespace
from contextlib import contextmanager
import psutil
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from process_sampler import ProcessSampler,ProcfsProcessSampler,UserNames


class FakeProcess:
    def __init__(self,pid=1,started=1.,uid=1000):
        self.pid,self.started,self.uid=pid,started,uid
        self.active=False;self.reused=False;self.cpu_calls=0;self.events=[]
    def create_time(self):return self.started
    @contextmanager
    def oneshot(self):
        self.active=True
        try:yield
        finally:self.active=False
    def check(self,name):
        if not self.active:raise AssertionError(name+' outside oneshot')
        self.events.append(name)
    def ppid(self):
        self.check('identity/ppid')
        if self.reused:raise psutil.NoSuchProcess(self.pid)
        return 0
    def name(self):self.check('name');return 'worker'
    def memory_info(self):self.check('memory');return SimpleNamespace(rss=20*2**20)
    def cpu_percent(self):self.check('cpu');self.cpu_calls+=1;return 0. if self.cpu_calls==1 else 80.
    def uids(self):self.check('uids');return SimpleNamespace(real=self.uid)


class ProcessSamplerTests(unittest.TestCase):
    def test_grouped_reads_preserve_cpu_baseline_and_normalization(self):
        current=[FakeProcess()]
        sampler=ProcessSampler(iterator=lambda:iter(current),users=UserNames(lookup=lambda uid:SimpleNamespace(pw_name='alice')))
        first=sampler.sample(4,0)
        original=current[0]
        current[0]=FakeProcess()  # Same identity, a new iterator wrapper.
        second=sampler.sample(4,1)
        self.assertEqual(first[0]['cpu'],0.)
        self.assertEqual(second[0]['cpu'],20.)
        self.assertEqual(second[0]['memory'],20.)
        self.assertEqual(original.events[0],'identity/ppid')
        self.assertEqual(original.cpu_calls,2)
        self.assertFalse(original.active)

    def test_reused_identity_is_rejected_before_other_fields_are_read(self):
        process=FakeProcess();sampler=ProcessSampler(iterator=lambda:iter([process]))
        process.reused=True
        self.assertEqual(sampler.sample(4,0),[])
        self.assertEqual(process.events,['identity/ppid'])
        self.assertFalse(sampler.tracked)

    def test_uid_changes_are_observed_without_waiting_for_name_cache(self):
        process=FakeProcess();lookups=[]
        users=UserNames(lookup=lambda uid:(lookups.append(uid) or SimpleNamespace(pw_name=str(uid))))
        sampler=ProcessSampler(iterator=lambda:iter([process]),users=users)
        self.assertEqual(sampler.sample(4,0)[0]['user'],'1000')
        process.uid=2000
        self.assertEqual(sampler.sample(4,1)[0]['user'],'2000')
        self.assertEqual(lookups,[1000,2000])

    def test_username_cache_is_bounded_and_refreshes(self):
        calls=[]
        users=UserNames(ttl=60,limit=2,lookup=lambda uid:(calls.append(uid) or SimpleNamespace(pw_name=str(len(calls)))))
        self.assertEqual(users.get(1,0),'1')
        self.assertEqual(users.get(1,59),'1')
        self.assertEqual(users.get(1,60),'2')
        users.get(2,61);users.get(3,62)
        self.assertNotIn(1,users.entries)
        self.assertEqual(len(users.entries),2)

    def test_disappeared_processes_are_removed_from_tracking(self):
        current=[FakeProcess()]
        sampler=ProcessSampler(iterator=lambda:iter(current),users=UserNames(lookup=lambda uid:SimpleNamespace(pw_name='alice')))
        sampler.sample(4,0);current.clear();sampler.sample(4,1)
        self.assertFalse(sampler.tracked)


class ProcfsProcessSamplerTests(unittest.TestCase):
    def test_identity_cpu_and_memory_follow_kernel_counters(self):
        with tempfile.TemporaryDirectory() as root:
            process = Path(root) / '42'
            process.mkdir()
            sampler = ProcfsProcessSampler(root, UserNames(lookup=lambda uid: SimpleNamespace(pw_name=str(uid))))

            def write_stat(started, cpu):
                fields = ['0'] * 23
                fields[0] = 'S'
                fields[1] = '17'
                fields[11] = str(cpu)
                fields[19] = str(started)
                fields[21] = '1024'
                (process / 'stat').write_text('42 (worker ) name) ' + ' '.join(fields))

            (process / 'status').write_text('Name: worker\nUid:\t1000\t1001\n')
            write_stat(300, 0)
            self.assertEqual(sampler.sample(4, 1)[0]['cpu'], 0)
            write_stat(300, sampler.ticks)
            row = sampler.sample(4, 2)[0]
            self.assertEqual((row['name'], row['ppid'], row['user']), ('worker ) name', 17, '1000'))
            self.assertEqual(row['cpu'], 25)
            self.assertEqual(row['memory'], round(1024 * sampler.page_mib, 1))
            write_stat(900, 0)
            self.assertEqual(sampler.sample(4, 3)[0]['cpu'], 0)

    def test_creation_time_matches_psutil_for_inspection(self):
        row = next(row for row in ProcfsProcessSampler().sample(1) if row['pid'] == os.getpid())
        self.assertEqual(row['started'], psutil.Process().create_time())


if __name__=='__main__':unittest.main()
