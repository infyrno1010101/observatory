from pathlib import Path
import tempfile
import unittest
import sys
from unittest.mock import patch
from PySide6.QtTest import QTest
from PySide6.QtCore import QCoreApplication
from alerts import AlertEngine
from notifications import NotificationManager,clean_delivery

ROOT=Path(__file__).resolve().parents[1]


class NotificationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])
    def setUp(self):
        self.calls=[];self.background=True
        self.manager=NotificationManager(root=ROOT,foreground=lambda:not self.background,runner=lambda *args:self.calls.append(args),clock=lambda:100)
    def tearDown(self):self.manager.stop()
    def event(self,kind='triggered',message='CPU reached 100%'):return {'kind':kind,'message':message,'time':'now'}

    def test_batch_once_and_escape_notification_body(self):
        self.manager.enqueue(self.event(message='<worker>& CPU'))
        self.manager.enqueue(self.event())
        self.manager.flush()
        self.assertEqual(len(self.calls),1)
        self.assertEqual(self.calls[0][1],'notify-send')
        self.assertIn('&lt;worker&gt;&amp;',self.calls[0][2][-1])
        self.assertIn('2 alert events',self.calls[0][2][-2])
        self.assertFalse(self.manager.pending)

    def test_foreground_policy_checked_at_enqueue_and_delivery(self):
        self.background=False;self.manager.enqueue(self.event());self.assertFalse(self.manager.pending)
        self.background=True;self.manager.enqueue(self.event());self.background=False;self.manager.flush()
        self.assertFalse(self.calls)

    def test_recovery_opt_in_and_configuration_silent(self):
        self.manager.enqueue(self.event('recovered'));self.manager.enqueue(self.event('configuration'));self.assertFalse(self.manager.pending)
        self.manager.configure(dict(self.manager.config,recoveries=True))
        self.manager.enqueue(self.event('recovered'));self.manager.flush();self.assertEqual(len(self.calls),1)

    def test_sound_optional_independent_and_volume(self):
        self.manager.configure(dict(self.manager.config,desktop=False,sound=True,volume=50))
        self.manager.enqueue(self.event());self.manager.flush()
        self.assertEqual(self.calls[0][1],'paplay');self.assertEqual(self.calls[0][2][0],'--volume=32768')
        self.calls.clear();self.manager.configure(dict(self.manager.config,volume=0));self.manager.play_sound();self.assertFalse(self.calls)

    def test_disable_clears_pending_and_isolated_sessions_are_quiet(self):
        self.manager.enqueue(self.event());self.manager.configure(dict(self.manager.config,desktop=False,sound=False))
        self.assertFalse(self.manager.pending);self.assertFalse(self.manager.timer.isActive())
        self.manager.enabled=False;self.manager.test_desktop();self.manager.test_sound();self.assertFalse(self.calls)

    def test_bounded_queue_summarizes_overflow(self):
        for _ in range(120):self.manager.enqueue(self.event())
        self.assertEqual(len(self.manager.pending),100);self.assertEqual(self.manager.overflow,20)
        self.manager.flush();self.assertIn('120 alert events',self.calls[0][2][-2]);self.assertIn('+115 more',self.calls[0][2][-1])

    def test_alert_crossing_dispatches_once_and_history_does_not_replay(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'events.json'
            engine=AlertEngine({'dwell':0,'rules':{'cpu':{'enabled':True,'threshold':90}}},path)
            engine.on_event=self.manager.enqueue
            for t in range(5):engine.evaluate({'monotonic':t,'cpu':95,'memory':10})
            self.assertEqual(len(self.manager.pending),1)
            self.manager.flush();self.assertEqual(len(self.calls),1)
            restored=AlertEngine(path=path);restored.on_event=self.manager.enqueue
            self.assertEqual(len(restored.events),1);self.assertFalse(self.manager.pending)

    def test_cooldown_change_reschedules_pending_without_losing_events(self):
        self.manager.enqueue(self.event());self.manager.flush()
        self.manager.enqueue(self.event());self.assertEqual(self.manager.next_allowed,110)
        self.manager.configure(dict(self.manager.config,cooldown=30))
        self.assertEqual(self.manager.next_allowed,130);self.assertEqual(len(self.manager.pending),1)

    def test_missing_helper_failure_is_visible(self):
        self.manager.runner=None
        with patch('notifications.shutil.which',return_value=None):self.manager.test_desktop()
        self.assertIn('not installed',self.manager.state()['error'])

    def test_helper_nonzero_exit_is_visible(self):
        self.manager.runner=None
        with patch('notifications.shutil.which',return_value=sys.executable):
            self.manager.run_command('desktop','fake-helper',['-c',"import sys;sys.stderr.write('backend unavailable');sys.exit(7)"])
        QTest.qWait(150)
        self.assertIn('backend unavailable',self.manager.state()['error']);self.assertFalse(self.manager.running)

    def test_hung_helper_is_killed_and_reported(self):
        self.manager.runner=None
        with patch('notifications.shutil.which',return_value=sys.executable):
            self.manager.run_command('desktop','fake-helper',['-c','import time;time.sleep(2)'])
        for info in self.manager.running.values():info['timeout'].start(5)
        QTest.qWait(150)
        self.assertIn('timed out',self.manager.state()['error']);self.assertFalse(self.manager.running)

    def test_bad_settings_fall_back(self):
        result=clean_delivery({'sound':'yes','volume':101,'cooldown':-1,'desktop':False})
        self.assertFalse(result['sound']);self.assertFalse(result['desktop']);self.assertEqual(result['volume'],35)
