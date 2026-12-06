import sys
import unittest
import json
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from workloads import process_families, merge_gpu_records


def proc(pid, ppid, name='worker', start=None, user='alice', gpu=None):
    return dict(pid=pid, ppid=ppid, name=name, started=pid if start is None else start,
                user=user, cpu=1., memory=10., gpuMemory=gpu)


class FamilyTests(unittest.TestCase):
    def test_default_members_remain_independent_of_mutable_input(self):
        rows=[proc(10,1),proc(11,10)]
        groups=process_families(rows)
        rows[0]['cpu']=99.
        self.assertEqual(groups[0]['members'][0]['cpu'],1.)
        self.assertEqual(groups[0]['cpu'],2.)

    def test_immutable_member_sharing_preserves_payload_and_old_snapshot(self):
        rows=[proc(10,1),proc(11,10,gpu=50)]
        groups=process_families(rows,copy_members=False)
        self.assertIs(groups[0]['members'][0],rows[0])
        self.assertEqual(json.loads(json.dumps(groups)),process_families(rows))
        next_rows=[dict(row,cpu=8.) for row in rows]
        latest=process_families(next_rows,copy_members=False)
        self.assertEqual(latest[0]['cpu'],16.)
        self.assertEqual(groups[0]['cpu'],2.)
        self.assertEqual(groups[0]['members'][0]['cpu'],1.)

    def test_grouping_has_exactly_one_owner_per_process(self):
        rows = [proc(1,0,'systemd',user='root'), proc(10,1,'browser',gpu=100),
                proc(11,10,gpu=50),proc(12,11),proc(20,1,'editor'),proc(21,20)]
        groups = process_families(list(reversed(rows)))
        self.assertEqual(sum(g['count'] for g in groups),len(rows))
        self.assertEqual(sum(g['cpu'] for g in groups),6.)
        browser = next(g for g in groups if g['pid']==10)
        self.assertEqual(browser['count'],3)
        self.assertEqual(browser['gpuMemory'],150.)
        self.assertEqual(browser['gpuKnown'],2)
        self.assertEqual({m['pid'] for m in browser['members']},{10,11,12})

    def test_newer_parent_pid_is_not_accepted_as_ancestry(self):
        groups = process_families([proc(10,1,start=100),proc(11,10,start=90)])
        self.assertEqual(len(groups),2)

    def test_user_and_shell_boundaries_are_preserved(self):
        rows=[proc(10,1,'bash'),proc(11,10),proc(12,11,user='bob')]
        self.assertEqual(len(process_families(rows)),3)

    def test_unknown_gpu_memory_remains_unknown(self):
        group=process_families([proc(10,1),proc(11,10)])[0]
        self.assertIsNone(group['gpuMemory'])
        self.assertEqual(group['gpuKnown'],0)

    def test_cyclic_or_missing_ancestry_terminates(self):
        rows=[proc(10,11,start=1),proc(11,10,start=1),proc(20,999)]
        groups=process_families(rows)
        self.assertEqual(sum(g['count'] for g in groups),3)
        self.assertEqual(len(groups),2)

    def test_compute_graphics_overlap_and_sentinel(self):
        result=merge_gpu_records([(1,100),(1,100),(1,150),(2,2**64-1),(3,None),(4,0)])
        self.assertEqual(result,{1:150,4:0})


if __name__ == '__main__':
    unittest.main()
