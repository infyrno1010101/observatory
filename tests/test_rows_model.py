import sys
from pathlib import Path
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from PySide6.QtCore import QCoreApplication
from PySide6.QtTest import QSignalSpy, QAbstractItemModelTester
from rows_model import RowsModel
from main import Monitor


def row(pid,started=1.,cpu=0.):
    return dict(pid=pid,started=started,name='worker',user='user',cpu=cpu,memory=20.,gpuMemory=None,members=[{'large':'not a display field'}])


class RowsModelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])

    def test_updates_and_moves_without_resetting_delegates(self):
        model=RowsModel()
        tester=QAbstractItemModelTester(model,QAbstractItemModelTester.FailureReportingMode.Warning)
        resets=QSignalSpy(model.modelReset);changed=QSignalSpy(model.dataChanged);moved=QSignalSpy(model.rowsMoved)
        model.set_rows([row(1),row(2)])
        model.set_rows([row(1,cpu=3.),row(2)])
        self.assertEqual(changed.count(),1)
        model.set_rows([row(2),row(1,cpu=3.)])
        self.assertEqual(moved.count(),1)
        self.assertEqual(resets.count(),0)
        self.assertEqual([r['pid'] for r in model.rows],[2,1])
        self.assertNotIn('members',model.data(model.index(0),model.RecordRole))

    def test_reused_pid_removes_old_identity_and_inserts_new(self):
        model=RowsModel();model.set_rows([row(1)])
        removed=QSignalSpy(model.rowsRemoved);inserted=QSignalSpy(model.rowsInserted)
        model.set_rows([row(1,started=2.)])
        self.assertEqual(removed.count(),1);self.assertEqual(inserted.count(),1)
        self.assertEqual(model.rows[0]['started'],2.)

    def test_identical_snapshot_emits_no_row_changes(self):
        model=RowsModel();model.set_rows([row(1)])
        changed=QSignalSpy(model.dataChanged);moved=QSignalSpy(model.rowsMoved)
        model.set_rows([row(1)])
        self.assertEqual(changed.count()+moved.count(),0)

    def test_held_data_keeps_collecting_without_view_notifications(self):
        monitor=Monitor()
        def sample(index):return dict(cpu=0.,gpu={'util':None},time=str(index),monotonic=float(index),processes=[row(1,cpu=float(index))],families=[],gpuProcesses=[])
        monitor.accept(sample(1));monitor.toggleHold()
        notifications=QSignalSpy(monitor.changed)
        monitor.accept(sample(2));monitor.accept(sample(3))
        self.assertEqual(notifications.count(),0)
        self.assertEqual(len(monitor.history),3)
        self.assertEqual(monitor.state['monotonic'],1.)
        monitor.toggleHold()
        self.assertEqual(monitor.state['monotonic'],3.)
        self.assertEqual(monitor.rows.rows[0]['cpu'],3.)
        self.assertNotIn('processes',monitor.uiState)
        self.assertIn('processes',monitor.state)

    def test_notified_consumers_see_new_selection_not_cached_previous_state(self):
        monitor=Monitor()
        monitor.accept(dict(cpu=0.,gpu={'util':None},time='1',monotonic=1.,processes=[row(1)],families=[],gpuProcesses=[]))
        self.assertIsNone(monitor.uiState['selection'])  # Warm the cache.
        observed=[]
        monitor.changed.connect(lambda: observed.append(monitor.uiState['selection']))
        monitor.select(1,1.,'process')
        self.assertEqual(observed[-1]['pid'],1)


if __name__=='__main__':unittest.main()
