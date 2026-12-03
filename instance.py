"""One GUI per preference profile; launcher actions reuse the existing window."""
from PySide6.QtCore import QObject,QLockFile,QThread
from PySide6.QtNetwork import QLocalServer,QLocalSocket


class InstanceGate(QObject):
    def __init__(self,paths,preferences):
        super().__init__();paths.ensure_runtime();self.path=str(paths.socket_path(preferences))
        self.lock=QLockFile(self.path+'.lock');self.lock.setStaleLockTime(0)
        self.server=QLocalServer(self);self.server.setSocketOptions(QLocalServer.UserAccessOption)
        self.handler=None;self.pending=[];self.connections={}
        self.server.newConnection.connect(self.accept)

    def start(self,command='show'):
        if not self.lock.tryLock(0):
            client=QLocalSocket()
            for _ in range(4):
                client.connectToServer(self.path)
                if client.waitForConnected(400):
                    client.write((command+'\n').encode());client.flush();client.waitForBytesWritten(300);client.disconnectFromServer();return False
                client.abort();QThread.msleep(100)
            raise RuntimeError('Observatory is starting or its profile is busy. Try again shortly.')
        QLocalServer.removeServer(self.path)
        if not self.server.listen(self.path):self.lock.unlock();raise RuntimeError(self.server.errorString())
        return True

    def bind(self,handler):
        self.handler=handler
        for command in self.pending:handler(command)
        self.pending.clear()

    def accept(self):
        while self.server.hasPendingConnections():
            socket=self.server.nextPendingConnection();self.connections[socket]=b''
            socket.readyRead.connect(lambda s=socket:self.read(s))
            socket.disconnected.connect(lambda s=socket:self.release(s))
            self.read(socket)

    def read(self,socket):
        data=self.connections.get(socket,b'')+bytes(socket.readAll())
        if len(data)>64:socket.disconnectFromServer();return
        self.connections[socket]=data
        if b'\n' not in data:return
        command=data.split(b'\n',1)[0].decode(errors='replace')
        if command in ('show','alerts','quit','background'):
            if self.handler:self.handler(command)
            else:self.pending.append(command)
        socket.disconnectFromServer()

    def release(self,socket):self.connections.pop(socket,None);socket.deleteLater()
    def stop(self):
        self.server.close();QLocalServer.removeServer(self.path);self.lock.unlock()
