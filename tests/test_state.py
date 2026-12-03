"""Regression checks for live collection vs pinned historical inspection."""
import sys
import unittest
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from main import Monitor, load_theme


def sample(index):
    return {'time': str(index), 'monotonic': float(index), 'cpu': index % 100,
            'gpu': {'util': None}, 'processes': [], 'error': ''}


class HistoryTests(unittest.TestCase):
    def test_live_rollover_does_not_move_pinned_window(self):
        monitor = Monitor()
        for i in range(120):
            monitor.accept(sample(i))
        monitor.inspect(10)
        for i in range(120, 260):
            monitor.accept(sample(i))
        self.assertEqual(len(monitor.history), 120)
        self.assertEqual(monitor.state['monotonic'], 10)
        self.assertEqual(monitor.state['sampleTimes'][0], 0)
        monitor.inspect(119)
        self.assertEqual(monitor.state['monotonic'], 119)
        monitor.toggleHold()
        self.assertFalse(monitor.state['held'])
        self.assertEqual(monitor.state['monotonic'], 259)
        self.assertEqual(monitor.state['sampleTimes'][0], 140)

    def test_failure_is_visible_while_held_and_recovery_clears_it(self):
        monitor = Monitor()
        monitor.accept(sample(1))
        monitor.toggleHold()
        monitor.accept({'error': 'permission denied'})
        self.assertEqual(monitor.state['collectionError'], 'permission denied')
        self.assertEqual(monitor.state['monotonic'], 1)
        self.assertEqual(len(monitor.history), 1)
        monitor.accept(sample(2))
        self.assertEqual(monitor.state['collectionError'], '')
        self.assertEqual(monitor.state['monotonic'], 1)
        monitor.toggleHold()
        self.assertEqual(monitor.state['monotonic'], 2)

    def test_theme_switch_preserves_inspection(self):
        monitor = Monitor()
        monitor.accept(sample(1))
        monitor.inspect(0)
        monitor.setTheme('receiver')
        self.assertEqual(monitor.state['theme']['id'], 'receiver')
        self.assertTrue(monitor.state['held'])
        self.assertEqual(monitor.state['monotonic'], 1)

    def test_theme_paths_cannot_escape_bundled_directory(self):
        for value in ('../modern', '/tmp/example', 'modern/../../example'):
            with self.assertRaises(ValueError):
                load_theme(value)


if __name__ == '__main__':
    unittest.main()
