"""Incremental display rows: stable delegates, no nested history payloads in QML."""
from PySide6.QtCore import QAbstractListModel, QModelIndex, Qt

DISPLAY_FIELDS = ('pid','started','name','user','cpu','memory','gpuMemory','count','gpuKnown')


def display_record(row):
    return {key:row[key] for key in DISPLAY_FIELDS if key in row}


class RowsModel(QAbstractListModel):
    RecordRole = int(Qt.UserRole)+1
    def __init__(self, parent=None):
        super().__init__(parent)
        self.rows=[]

    def roleNames(self):
        return {self.RecordRole:b'record'}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self.rows)

    def data(self, index, role=Qt.DisplayRole):
        if index.isValid() and 0<=index.row()<len(self.rows) and role==self.RecordRole:
            return self.rows[index.row()]
        return None

    def set_rows(self, rows):
        target=[display_record(row) for row in rows]
        def identity(row):return row['pid'],row['started']
        wanted={identity(row) for row in target}
        for index in range(len(self.rows)-1,-1,-1):
            if identity(self.rows[index]) not in wanted:
                self.beginRemoveRows(QModelIndex(),index,index)
                self.rows.pop(index)
                self.endRemoveRows()
        positions = {identity(row): index for index, row in enumerate(self.rows)}
        for index, row in enumerate(target):
            key = identity(row)
            current = positions.get(key)
            if current is None:
                self.beginInsertRows(QModelIndex(), index, index)
                self.rows.insert(index, row)
                self.endInsertRows()
                for shifted in range(index + 1, len(self.rows)):
                    positions[identity(self.rows[shifted])] = shifted
            else:
                if current != index:
                    self.beginMoveRows(QModelIndex(), current, current, QModelIndex(), index)
                    self.rows.insert(index, self.rows.pop(current))
                    self.endMoveRows()
                    for shifted in range(index + 1, current + 1):
                        positions[identity(self.rows[shifted])] = shifted
                if self.rows[index] != row:
                    self.rows[index] = row
                    self.dataChanged.emit(self.index(index), self.index(index), [self.RecordRole])
            positions[key] = index
