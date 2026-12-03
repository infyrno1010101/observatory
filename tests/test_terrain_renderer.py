import unittest
from PySide6.QtCore import QObject, Signal, QSize
from terrain_renderer import TerrainProvider


class TerrainMonitor(QObject):
    changed = Signal()
    terrainRevisionChanged = Signal()

    def __init__(self):
        super().__init__()
        self.theme_data = {'id': 'isobar'}
        self.samples = []

    def visibleSamples(self):
        return self.samples


class TerrainRendererTests(unittest.TestCase):
    def setUp(self):
        self.monitor = TerrainMonitor()
        self.provider = TerrainProvider(self.monitor)

    def test_zero_and_missing_readings_remain_distinct(self):
        self.monitor.samples = [{'cores': [0, None, 100], 'cpuIds': [0, 1, 2]}]
        self.provider.refresh()
        image = self.provider.requestImage('', QSize(), QSize())
        self.assertEqual(image.pixelColor(0, 0).green(), 255)
        self.assertEqual(image.pixelColor(0, 0).red(), 0)
        self.assertEqual(image.pixelColor(0, 1).green(), 0)
        self.assertEqual(image.pixelColor(0, 2).red(), 255)

    def test_core_identities_survive_reordering(self):
        self.monitor.samples = [
            {'cores': [20, 80], 'cpuIds': [0, 4]},
            {'cores': [90, 10], 'cpuIds': [4, 0]},
        ]
        self.provider.refresh()
        image = self.provider.image
        self.assertEqual(image.pixelColor(1, 0).red(), 26)
        self.assertEqual(image.pixelColor(1, 1).red(), 229)
        self.assertEqual(self.monitor._terrain_core_count, 2)

    def test_shorter_history_clears_stale_texture_cells(self):
        self.monitor.samples = [{'cores': [100]}] * 5
        self.provider.refresh()
        self.monitor.samples = [{'cores': [20]}]
        self.provider.refresh()
        self.assertEqual(self.provider.image.pixelColor(4, 0).alpha(), 0)
