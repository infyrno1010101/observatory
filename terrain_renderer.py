"""A compact immutable texture of identity-aligned measured CPU history."""
from PySide6.QtGui import QImage, qRgba
from PySide6.QtQuick import QQuickImageProvider
from histories import core_history


class TerrainProvider(QQuickImageProvider):
    def __init__(self, monitor):
        super().__init__(QQuickImageProvider.Image)
        self.monitor = monitor
        self.image = QImage(120, 64, QImage.Format_RGBA8888)
        self.image.fill(0)
        monitor.changed.connect(self.refresh)
        self.refresh()

    def refresh(self):
        if self.monitor.theme_data['id'] not in ('isobar', 'shared-isobar'):
            return
        samples = self.monitor.visibleSamples()
        series = core_history(samples)['series']
        image = QImage(120, 64, QImage.Format_RGBA8888)
        image.fill(0)
        for core, row in enumerate(series):
            for index, value in enumerate(row['values']):
                if type(value) in (int, float):
                    image.setPixel(index, core, qRgba(round(max(0, min(100, value)) * 2.55), 255, 0, 255))
        self.image = image
        self.monitor._terrain_core_count = len(series)
        self.monitor.terrainRevisionChanged.emit()

    def requestImage(self, identifier, size, requestedSize):
        if size is not None:
            size.setWidth(self.image.width())
            size.setHeight(self.image.height())
        return self.image.copy()
