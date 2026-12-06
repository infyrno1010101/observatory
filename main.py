#!/usr/bin/env python3
"""Native read-only observatory prototype. Independent from btop collectors."""
import argparse
import ctypes as C
import json
import os
import re
from pathlib import Path
import socket
import signal
import shutil
import sys
import time
import uuid
import queue
from collections import deque

import psutil
from PySide6.QtCore import QObject, Property, Signal, Slot, QThread, QTimer, QUrl, QCoreApplication, Qt, QMetaObject
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQuickControls2 import QQuickStyle

# Custom renderers own their controls; platform styles may assume TextInput internals.
QQuickStyle.setStyle("Basic")
from workloads import process_families, merge_gpu_records
from recordings import load_recording, save_recording
from histories import find_record, workload_history, io_history, io_devices, core_history
from rows_model import RowsModel, display_record
from process_sampler import ProcfsProcessSampler
from preferences import DEFAULTS, load_preferences, save_preferences
from alerts import AlertEngine, RULES
import theme_packages
from hardware import Hardware
from io_sampler import IOSampler
from pressure import PressureSampler, pressure_summary
from evidence import EvidenceStore
import alert_targets
import temperature
from process_details import inspect_process
from notifications import NotificationManager
from app_paths import AppPaths
from startup import StartupManager

ROOT = Path(__file__).resolve().parent
APP_VERSION = (ROOT / 'VERSION').read_text().strip()
BUNDLED_THEMES = theme_packages.BUNDLED
USER_PATHS=None
THEME_USER_ROOT=None


def load_theme(theme_id):
    folder=theme_packages.folder_for(ROOT,theme_id,THEME_USER_ROOT)
    data=theme_packages.manifest(folder,theme_id)
    data['instrumentUrl']=QUrl.fromLocalFile(str(folder/data['instrument'])).toString()
    data['layoutUrl']=QUrl.fromLocalFile(str(folder/data['entry'])).toString()
    return data


class GPU:
    TextBuffer = C.c_char * 128
    class Util(C.Structure):
        _fields_ = [('gpu', C.c_uint), ('memory', C.c_uint)]
    class Memory(C.Structure):
        _fields_ = [('total', C.c_ulonglong), ('free', C.c_ulonglong), ('used', C.c_ulonglong)]
    class Process(C.Structure):
        # nvmlProcessInfo_t from the installed NVIDIA nvml.h (v2/v3 APIs).
        _fields_ = [('pid', C.c_uint), ('usedGpuMemory', C.c_ulonglong),
                    ('gpuInstanceId', C.c_uint), ('computeInstanceId', C.c_uint)]

    def __init__(self):
        self.lib = None
        self._process_array_types = {}
        self._process_capacity = {}
        self.reason = 'NVML unavailable'
        try:
            lib = C.CDLL('libnvidia-ml.so.1')
            lib.nvmlInit_v2.restype = C.c_int
            if lib.nvmlInit_v2() != 0:
                raise RuntimeError('NVML initialization failed')
            self.lib = lib
        except (OSError, RuntimeError) as error:
            self.reason = str(error)

    def sample(self,index=0):
        result = {'available': False, 'name': 'GPU unavailable', 'reason': self.reason,
                  'util': None, 'used': None, 'total': None,
                  'temperature': None, 'power': None, 'powerLimit': None, 'fan': None,
                  'processMemory': {}, 'processSource': 'GPU process data unavailable','index':index,'id':'index:'+str(index)}
        if not self.lib:
            return result
        handle = C.c_void_p()
        if self.lib.nvmlDeviceGetHandleByIndex_v2(C.c_uint(index), C.byref(handle)) != 0:
            result['reason'] = 'GPU '+str(index)+' inaccessible'
            return result
        device_uuid=self.TextBuffer()
        uuid_call=getattr(self.lib,'nvmlDeviceGetUUID',None)
        if uuid_call and uuid_call(handle,device_uuid,C.c_uint(128))==0:result['id']=device_uuid.value.decode(errors='replace')
        name = self.TextBuffer()
        if self.lib.nvmlDeviceGetName(handle, name, C.c_uint(128)) == 0:
            result['name'] = name.value.decode(errors='replace')
        util, mem = self.Util(), self.Memory()
        if self.lib.nvmlDeviceGetUtilizationRates(handle, C.byref(util)) == 0:
            result['util'] = util.gpu
        if self.lib.nvmlDeviceGetMemoryInfo(handle, C.byref(mem)) == 0:
            result.update(used=round(mem.used / 2**30, 1), total=round(mem.total / 2**30, 1))
        for key, function, divisor in [('power', 'nvmlDeviceGetPowerUsage', 1000),
                                       ('powerLimit', 'nvmlDeviceGetEnforcedPowerLimit', 1000),
                                       ('fan', 'nvmlDeviceGetFanSpeed', 1)]:
            value = C.c_uint()
            call = getattr(self.lib, function, None)
            if call and call(handle, C.byref(value)) == 0:
                result[key] = round(value.value / divisor, 1)
        temperature = C.c_uint()
        call = getattr(self.lib, 'nvmlDeviceGetTemperature', None)
        if call and call(handle, C.c_uint(0), C.byref(temperature)) == 0:
            result['temperature'] = temperature.value
        result['available'] = result['util'] is not None or result['used'] is not None
        result['reason'] = 'NVML · device '+str(index) if result['available'] else 'NVML metrics unavailable'
        records, supported = [], []
        for kind in ('Compute', 'Graphics'):
            call = getattr(self.lib, 'nvmlDeviceGet'+kind+'RunningProcesses_v3', None)
            if not call:
                continue
            # Reuse capacity, not readings: NVML can fill a fresh buffer without
            # a separate count-only call. Retry if the live population grows.
            size = self._process_capacity.get(kind, 16)
            for _ in range(4):
                array_type=self._process_array_types.get(size)
                if array_type is None:
                    # Cache declarations, never readings or buffers. Bound the
                    # cache even when reported GPU process counts keep changing.
                    if len(self._process_array_types)>=64:self._process_array_types.pop(next(iter(self._process_array_types)))
                    array_type=self.Process*size;self._process_array_types[size]=array_type
                entries = array_type()
                count = C.c_uint(size)
                status = call(handle, C.byref(count), entries)
                if status == 0 and count.value <= size:
                    supported.append(kind.lower())
                    records.extend((entry.pid, entry.usedGpuMemory) for entry in entries[:count.value])
                    self._process_capacity[kind] = max(16, count.value)
                    break
                if status != 7 or not 0 < count.value <= 65536:
                    break
                size = count.value
        result['processMemory'] = merge_gpu_records(records)
        if supported:
            result['processSource'] = 'NVML device '+str(index)+' · '+ '/'.join(supported) + ' · PID snapshot'
        return result

    def sample_all(self):
        if not self.lib:return []
        count=C.c_uint()
        if self.lib.nvmlDeviceGetCount_v2(C.byref(count))!=0:return []
        return [self.sample(index) for index in range(min(count.value,64))]

    def close(self):
        if self.lib:
            self.lib.nvmlShutdown()


def software_retry_argv(executable, argv, frozen=False):
    return [executable, *(argv[1:] if frozen else argv), '--renderer', 'software']


def configure_render_loop(renderer, environment=None):
    """Keep Wayland GPU rendering timer-paced, honoring explicit Qt overrides.

    The basic loop still renders shaders on the GPU. It avoids the threaded
    loop's GUI/render rendezvous and high-refresh control-animation bursts.
    This must run before QApplication/scene-graph creation.
    """
    environment=os.environ if environment is None else environment
    platform=environment.get('QT_QPA_PLATFORM','')
    wayland=platform.startswith('wayland') if platform else environment.get('XDG_SESSION_TYPE')=='wayland'
    if renderer=='auto' and wayland:
        environment.setdefault('QSG_RENDER_LOOP','basic')


def capture_window(window, path, finished, timeout_ms=5000):
    """Capture without a synchronous render-thread wait; always settle once.

    Keep the grab result alive until ready (or timeout), then disconnect its
    Python closure. This is used only by explicit screenshot/smoke requests.
    """
    timer=QTimer(window);timer.setSingleShot(True)
    pending={'grab':None,'done':False}
    def complete(ok):
        if pending['done']:return
        pending['done']=True;timer.stop();timer.deleteLater()
        grab=pending.pop('grab',None)
        if grab is not None:grab.ready.disconnect(ready)
        finished(ok)
    def ready():
        complete(pending['grab'].saveToFile(str(path)))
    timer.timeout.connect(lambda:complete(False))
    pending['grab']=window.contentItem().grabToImage()
    if pending['grab'] is None:
        complete(False)
    else:
        pending['grab'].ready.connect(ready);timer.start(timeout_ms)


class Collector(QThread):
    # Snapshots are immutable after emission. Preserve Python objects across this
    # queued connection instead of converting the entire tree to/from QVariant.
    sampled = Signal(object)
    detailsSampled = Signal(object)
    def __init__(self):
        super().__init__();self.detail_requests=queue.Queue(maxsize=1)
        self.sample_wait_steps = 10

    @Slot(object)
    def requestDetails(self,identity):
        try:self.detail_requests.get_nowait()
        except queue.Empty:pass
        try:self.detail_requests.put_nowait(identity)
        except queue.Full:pass

    def run(self):
        gpu = GPU()
        processes = ProcfsProcessSampler()
        hardware = Hardware()
        io = IOSampler()
        pressure = PressureSampler()
        psutil.cpu_percent(percpu=True)
        detail_identity=None;detail_time=0
        try:
            while not self.isInterruptionRequested():
                try:
                    now = time.monotonic()
                    try:detail_identity=self.detail_requests.get_nowait();detail_time=0
                    except queue.Empty:pass
                    if detail_identity and now-detail_time>=5:
                        self.detailsSampled.emit(inspect_process(detail_identity));detail_time=now
                    cores = psutil.cpu_percent(percpu=True)
                    memory = psutil.virtual_memory()
                    rows = processes.sample(len(cores), now)
                    rows.sort(key=lambda row: (row['cpu'] if row['cpu'] is not None else -1, row['memory']), reverse=True)
                    gpu_samples=gpu.sample_all()
                    gpu_sample=gpu_samples[0] if gpu_samples else gpu.sample()
                    per_gpu_memory=[g['processMemory'] for g in gpu_samples]
                    gpu_rows = []
                    for row in rows:
                        readings=[mapping[row['pid']] for mapping in per_gpu_memory if row['pid'] in mapping]
                        raw_memory=sum(readings) if readings else None
                        # NVML identifies PIDs only: reject a known PID reuse before association.
                        if raw_memory is not None:
                            try:
                                if psutil.Process(row['pid']).create_time() != row['started']:
                                    raw_memory = None
                            except psutil.Error:
                                raw_memory = None
                        row['gpuMemory'] = round(raw_memory / 2**20, 1) if raw_memory is not None else None
                        if row['gpuMemory'] is not None:
                            gpu_rows.append(row)
                    for device in gpu_samples:device['reportedProcessCount']=len(device.pop('processMemory'))
                    if not gpu_samples:gpu_sample['reportedProcessCount']=len(gpu_sample.pop('processMemory'))
                    own_process = next((row for row in rows if row['pid'] == os.getpid()), None)
                    observer = {key: own_process[key] for key in ('cpu','memory','gpuMemory')} if own_process else {}
                    # These freshly built rows are immutable after publication.
                    # Share them with families instead of retaining duplicate
                    # dictionaries throughout the history window.
                    families = process_families(rows, copy_members=False)
                    try:disk = psutil.disk_usage('/')
                    except (OSError,psutil.Error):disk=None
                    io_sample = io.sample()
                    self.sampled.emit({'time': time.strftime('%H:%M:%S'), 'monotonic': now,
                        'cpu': round(sum(cores) / max(1, len(cores)), 1), 'cores': cores,
                        'memory': round(memory.percent, 1), 'memoryUsed': round((memory.total - memory.available) / 2**30, 1),
                        'memoryAvailable':round(memory.available / 2**30,1),'memoryTotal': round(memory.total / 2**30, 1), 'gpu': gpu_sample, 'gpus':gpu_samples,
                        **hardware.sample(cores),**io_sample,'pressure':pressure.sample(),'alertProcesses':rows,
                        'rx': io.aggregate_rate(io_sample['interfaces'],'rxRate'),
                        'tx': io.aggregate_rate(io_sample['interfaces'],'txRate'),
                        'disk': 100-disk.free/disk.total*100 if disk is not None and disk.total else None, 'processCount': len(rows), 'processes': rows[:100],
                        'families': families[:100], 'familyCount': len(families),
                        'gpuProcesses': sorted(gpu_rows, key=lambda row: row['gpuMemory'], reverse=True)[:100],
                        'observer': observer, 'sampleInterval':self.sample_wait_steps/10,
                        'collectionSeconds':time.monotonic()-now,
                        'error': ''})
                except (psutil.Error, OSError) as error:
                    self.sampled.emit({'error': str(error)})
                for _ in range(self.sample_wait_steps):
                    if self.isInterruptionRequested():
                        return
                    self.msleep(100)
        finally:
            gpu.close()


class Monitor(QObject):
    changed = Signal()
    alertsChanged = Signal()
    freshnessChanged = Signal()
    themesChanged = Signal()
    themeIndexChanged = Signal()
    activeThemeChanged = Signal()
    terrainRevisionChanged = Signal()
    alertTargetsChanged = Signal()
    deliveryChanged = Signal()
    backgroundChanged = Signal()
    startupChanged = Signal()
    detailsRequested = Signal(object)
    investigationChanged = Signal()
    temperatureUnitChanged = Signal()
    alertRaised = Signal(object)
    def __init__(self, theme_id='modern', live_enabled=True):
        super().__init__()
        self._theme_choices_cache=None;self._theme_choices_source=None
        self.themesChanged.connect(self._invalidateThemeChoices)
        self.themesChanged.connect(self.themeIndexChanged.emit)
        self.activeThemeChanged.connect(self.themeIndexChanged.emit)
        self.alerts=AlertEngine()
        self.alerts.on_event=self.alertRaised.emit
        self.alerts.capture=self.captureAlertEvidence
        self.temperature_unit='C'
        self.startup_hidden=False
        self.startup=None
        self.tray=None
        self.notifier=NotificationManager(root=ROOT,enabled=False)
        self.notifier.changed.connect(self.deliveryChanged.emit)
        self.alertRaised.connect(self.notifier.enqueue)
        self.alert_targets = None
        self.alert_catalog_sample = {}
        self.last_target_scan=-float('inf')
        self.alert_message=''
        self.display_gpu_id=''
        self.display_temperature_id='@gpu'
        self.theme_message=''
        self.history = deque(maxlen=120)
        self.current = {}
        self.frozen = None
        self.position = 0
        self.frozen_samples = None
        self.collection_error = ''
        self.last_received=None;self.sample_interval=1.;self._alert_sample=None
        self._evidence_time=None;self._evidence_id=None
        self.evidence=EvidenceStore((USER_PATHS.events.parent if USER_PATHS else ROOT/'artifacts')/'alert-evidence')
        self.freshness_timer=QTimer(self);self.freshness_timer.setInterval(1000)
        self.freshness_timer.timeout.connect(self.freshnessChanged.emit);self.freshness_timer.start()
        self.live_processes=[];self.pins=[];self.process_details={}
        self.selection = None
        self.view_mode = 0
        self.sort_mode = 0
        self.filter_text = ''
        self.family_focus = None
        self.rows = RowsModel(self)
        self._state_cache = None
        self._orbit_state_cache = None
        self._terrain_revision = 0
        self._terrain_core_count = 0
        self.terrainRevisionChanged.connect(self.advanceTerrainRevision)
        self.theme_data = load_theme(theme_id)
        self.live_enabled = live_enabled
        self.replay = None
        self.playing = False
        self.notice = ''
        self.replay_path = ''
        self.recording_dir = USER_PATHS.recordings if USER_PATHS else ROOT/'recordings'
        self.player = QTimer(self)
        self.player.setInterval(50)
        self.player.timeout.connect(self.playTick)
        from phase_portrait import PortraitModel
        self.portrait = PortraitModel(self)
        from workload_flow import WorkloadFlow
        self.flow = WorkloadFlow(self)
        from process_stars import ProcessStars
        self.stars = ProcessStars(self)

    def visibleSamples(self):
        if self.replay is not None:
            return self.replay['samples']
        return self.frozen_samples if self.frozen_samples is not None else list(self.history)

    def visibleSample(self):
        return self.replay['samples'][self.position] if self.replay is not None else self.frozen if self.frozen is not None else self.current

    def publish(self):
        self.freshnessChanged.emit()
        self.invalidate()
        self.changed.emit()
        self.investigationChanged.emit()

    def invalidate(self):
        self._state_cache = None
        self._orbit_state_cache = None
        self.refreshRows()

    def refreshRows(self):
        sample = self.visibleSample()
        if self.view_mode == 3:
            family = find_record(sample, self.family_focus)
            rows = family.get('members', []) if family else []
        else:
            rows = self.live_processes if self.view_mode==0 and self.filter_text and self.replay is None and self.frozen is None else sample.get(('processes','families','gpuProcesses')[self.view_mode], [])
        rows = [row for row in rows if not self.filter_text or self.filter_text in row['name'].casefold() or self.filter_text in str(row['pid'])]
        field = 'gpuMemory' if self.view_mode == 2 or self.sort_mode == 2 else 'memory' if self.sort_mode == 1 else 'cpu'
        rows = sorted(rows, key=lambda row: (row.get(field) if row.get(field) is not None else -1, row.get('memory') if row.get('memory') is not None else -1), reverse=True)
        self.rows.set_rows(rows[:500])
        if hasattr(self, "flow"):self.flow.refresh()
        if hasattr(self, "stars"):self.stars.refresh()

    @Property(str, constant=True)
    def appVersion(self):return APP_VERSION

    @Property(QObject, constant=True)
    def rowsModel(self):
        return self.rows

    @Slot(int)
    def setView(self, mode):
        if mode not in range(4):
            return
        self.view_mode = mode
        self.refreshRows()

    @Slot(int)
    def setSort(self, mode):
        if mode not in range(3):
            return
        self.sort_mode = mode
        self.refreshRows()

    @Slot(str)
    def setFilter(self, text):
        self.filter_text = text.casefold()
        self.refreshRows()

    @Slot(int, float)
    def focusFamily(self, pid, started):
        self.family_focus = {'pid':pid, 'started':started, 'kind':'family'}
        self.refreshRows()

    @Property('QVariantMap', notify=changed)
    def state(self):
        return self.build_state()

    def build_state(self, orbit_only=False):
        if not orbit_only and self._state_cache is not None:
            return self._state_cache
        samples = self.visibleSamples()
        result = dict(samples[self.position] if self.replay is not None else self.frozen if self.frozen is not None else self.current)
        devices=alert_targets.gpu_list(result)
        gpu_choice=self.display_gpu_id
        if not gpu_choice and self.theme_data['id'] in ('attractor','shared-attractor','event-horizon','shared-event-horizon'):
            gpu_choice=self.portrait.state.get('gpuId','')
        selected_gpu=next((g for g in devices if g.get('id','index:0')==gpu_choice),None)
        if selected_gpu is None and not gpu_choice:selected_gpu=devices[0] if devices else result.get('gpu')
        if selected_gpu is None:selected_gpu={'available':False,'name':'Selected GPU unavailable','reason':'Selected GPU is missing in this sample','id':gpu_choice}
        result['gpu']=selected_gpu
        gpu_identity=selected_gpu.get('id','index:0') if selected_gpu else 'index:0'
        def gpu_value(sample, key='util'):
            device=next((g for g in alert_targets.gpu_list(sample) if g.get('id','index:0')==gpu_identity),None)
            return device.get(key) if device else None
        sensor_inventory={row['id']:row['label'] for sample in samples for row in sample.get('temperatures',[])} if not orbit_only or self.display_temperature_id != '@gpu' else {}
        thermal_choices=[{'id':'@gpu','name':'GPU · '+selected_gpu.get('name','Unavailable')}]+[{'id':key,'name':label} for key,label in sensor_inventory.items()]
        if self.display_temperature_id=='@gpu':
            thermal_record={'id':'@gpu','label':selected_gpu.get('name','GPU'),'temperature':selected_gpu.get('temperature'),'high':None,'critical':None}
            thermal_values=[gpu_value(sample,'temperature') for sample in samples] if not orbit_only else []
        else:
            thermal_record=next((row for row in result.get('temperatures',[]) if row['id']==self.display_temperature_id),{'id':self.display_temperature_id,'label':sensor_inventory.get(self.display_temperature_id,'Selected sensor unavailable'),'temperature':None,'high':None,'critical':None})
            thermal_values=[next((row.get('temperature') for row in sample.get('temperatures',[]) if row['id']==self.display_temperature_id),None) for sample in samples]
        result.update(thermalChoices=thermal_choices,thermalSelection=self.display_temperature_id,thermalRecord=thermal_record,thermalHistory=thermal_values)
        def gpu_memory_percent(sample):
            used,total=gpu_value(sample,'used'),gpu_value(sample,'total')
            return used/total*100 if type(used) in (int,float) and type(total) in (int,float) and total>0 else None
        selected_record=find_record(result,self.selection)
        if self.replay is None and self.frozen is None and self.selection and self.selection['kind']=='process':
            selected_record=next((r for r in self.live_processes if r['pid']==self.selection['pid'] and r['started']==self.selection['started']),selected_record)
        result.update(selection=self.selection,
                      selectedRecord=selected_record,
                      selectedHistory=workload_history(samples, self.selection),
                      ioSourceKey=('replay:'+self.replay['host']+':'+self.replay_path) if self.replay is not None else 'live:'+socket.gethostname())
        result.update(host=self.replay['host'] if self.replay is not None else socket.gethostname(),
                      held=not self.playing if self.replay is not None else self.frozen is not None,
                      replaying=self.replay is not None, playing=self.playing, liveAvailable=self.live_enabled,
                      recordingName=Path(self.replay_path).name, notice=self.notice,
                      samples=len(samples), position=self.position if self.replay is not None or self.frozen is not None else max(0, len(samples)-1),
                      cpuHistory=[s['cpu'] for s in samples],
                      memoryHistory=[s.get('memory') for s in samples],
                      gpuHistory=[gpu_value(s) for s in samples],
                      sampleTimes=[s['monotonic'] for s in samples],
                      sampleLabels=[s.get('time','') for s in samples],
                      historyStart=samples[0]['time'] if samples else '',
                      historyEnd=samples[-1]['time'] if samples else '',
                      collectionError='' if self.replay is not None else self.collection_error, temperatureUnit=self.temperature_unit, theme=self.theme_data)
        if not orbit_only:
            result['pressureSummary']=pressure_summary(result.get('pressure',{}))
            result.update(ioHistory=io_history(samples), ioDevices=io_devices(samples),
                      memoryTotalMiBHistory=[s['memoryTotal']*1024 if type(s.get('memoryTotal')) in (int,float) else None for s in samples],
                      coreHistory=core_history(samples),
                      gpuMemoryPercentHistory=[gpu_memory_percent(s) for s in samples],
                      gpuTemperatureHistory=[gpu_value(s,'temperature') for s in samples],
                      gpuPowerHistory=[gpu_value(s,'power') for s in samples],
                      gpuFanHistory=[gpu_value(s,'fan') for s in samples])
        if self.theme_data['id'] in ('process-orbit', 'shared-process-orbit', 'isobar', 'shared-isobar', 'meridian', 'shared-meridian', 'attractor', 'shared-attractor', 'event-horizon', 'shared-event-horizon'):
            families = result.get('families', [])
            position = result['position']
            prior = samples[position - 1].get('families', []) if position > 0 else []
            previous_cpu = {(row['pid'], row['started']): row['cpu'] for row in prior}
            ranked = sorted((row for row in families if row.get('cpu') is not None), key=lambda row: row['cpu'], reverse=True)[:8]
            result['orbitWorkloads'] = {
                'total': sum(row['cpu'] for row in families if row.get('cpu') is not None),
                'count': len(families),
                'previousTotal': sum(row['cpu'] for row in prior if row.get('cpu') is not None) if any(row.get('cpu') is not None for row in prior) else None,
                'rows': [
                    dict(display_record(row), previousCpu=previous_cpu.get((row['pid'], row['started'])))
                    for row in ranked
                ],
            }
        if not orbit_only:
            self._state_cache = result
        return result

    @Property(int, notify=terrainRevisionChanged)
    def terrainRevision(self):
        return self._terrain_revision

    @Slot()
    def advanceTerrainRevision(self):
        self._terrain_revision += 1

    @Property('QVariantMap', notify=activeThemeChanged)
    def activeTheme(self):
        return self.theme_data

    @Property('QVariantMap', notify=changed)
    def desktopStatus(self):
        return {
            'selection': self.selection,
            'replaying': self.replay is not None,
            'held': self.frozen is not None,
        }

    @Property('QVariantMap', notify=changed)
    def uiState(self):
        # Full snapshots stay in Python for replay/TUI. QML receives only summary
        # fields, selected history and a small selected display record.
        state = {key:value for key,value in self.state.items() if key not in ('processes','families','gpuProcesses','selectedRecord')}
        selected = self.state['selectedRecord']
        state['selectedRecord'] = display_record(selected) if selected else None
        return state

    @Property('QVariantMap', notify=changed)
    def orbitState(self):
        if self._orbit_state_cache is not None:return self._orbit_state_cache
        state = self.build_state(orbit_only=True)
        keys = (
            'collectionError', 'cores', 'cpu', 'cpuHistory', 'cpuIds', 'disk',
            'gpu', 'gpuHistory', 'held', 'host', 'ioSourceKey', 'liveAvailable',
            'memory', 'memoryHistory', 'notice', 'orbitWorkloads', 'playing',
            'position', 'processCount', 'replaying', 'sampleLabels', 'sampleTimes',
            'samples', 'selectedHistory', 'selection', 'temperatureUnit',
            'thermalRecord', 'time', 'coreCount',
        )
        result = {key: state[key] for key in keys if key in state}
        result['coreCount'] = self._terrain_core_count
        selected = state['selectedRecord']
        result['selectedRecord'] = display_record(selected) if selected else None
        self._orbit_state_cache = result
        return result

    @Slot(object)
    def accept(self, sample):
        if not sample.get('error') and time.monotonic()-self.last_target_scan>=5:
            self.last_target_scan=time.monotonic()
            self.alert_catalog_sample = sample
            self.alert_targets = None
            self.alertTargetsChanged.emit()
        self._alert_sample=sample
        if self.alerts.evaluate(sample):self.alertsChanged.emit()
        self._alert_sample=None
        if not sample.get('error'):
            self.live_processes=sample.get('alertProcesses',sample.get('processes',[]))
            pinned=[dict(row) for row in self.live_processes if any(row['pid']==p['pid'] and row['started']==p['started'] for p in self.pins)]
            if pinned:sample=dict(sample,pinnedProcesses=pinned)
        sample={key:value for key,value in sample.items() if key!='alertProcesses'}
        previous_error = self.collection_error
        if sample.get('error'):
            self.collection_error = sample['error']
        else:
            self.collection_error = ''
            self.current = sample
            self.last_received=time.monotonic()-max(0,sample.get('collectionSeconds',0))
            self.sample_interval=sample.get('sampleInterval',self.sample_interval)
            self.history.append(sample)
        if self.replay is None and (self.frozen is None or previous_error != self.collection_error):
            self.publish()
        else:self.investigationChanged.emit()

    @Property('QVariantMap', notify=freshnessChanged)
    def freshness(self):
        age=max(0,time.monotonic()-self.last_received) if self.last_received is not None else None
        mode='REPLAY' if self.replay is not None else 'HOLD' if self.frozen is not None else 'LIVE'
        stale=mode=='LIVE' and (bool(self.collection_error) or age is None or age>3*self.sample_interval)
        return {'age':age,'mode':mode,'stale':stale,'error':self.collection_error,
                'label':(mode+' · '+str(self.visibleSample().get('time','selected sample'))) if mode!='LIVE' else ('WAITING' if age is None else ('STALE' if stale else 'LIVE')+' · '+str(round(age,1))+' s ago')}

    def captureAlertEvidence(self, context):
        sample=self._alert_sample
        if not sample or sample.get('error'):return None
        samples=list(self.history)
        if not samples or sample['monotonic']>samples[-1]['monotonic']:samples.append(sample)
        try:
            if sample['monotonic']!=self._evidence_time:
                self._evidence_id=self.evidence.capture(samples)
                self._evidence_time=sample['monotonic']
            identity=self._evidence_id
            return dict(context,id=identity,pressure=pressure_summary(sample.get('pressure',{})),
                        families=[display_record(r) for r in sample.get('families',[])[:3]])
        except (OSError,ValueError) as error:
            self.alert_message='Could not capture alert evidence: '+str(error)
            return None

    @Slot(str)
    def openAlertEvidence(self, identity):
        try:
            self.evidence.load(identity)
            self.openRecording(self.evidence.path(identity))
            self.inspect(len(self.replay['samples'])-1)
        except (OSError,ValueError) as error:
            self.alert_message='Evidence unavailable or expired: '+str(error)
            self.alertsChanged.emit()

    @Slot()
    def toggleHold(self):
        if self.replay is not None:
            if self.playing:
                self.playing = False
                self.player.stop()
            else:
                if self.position == len(self.replay['samples'])-1:
                    self.position = 0
                self.playing = True
                self.play_origin = time.monotonic()
                self.sample_origin = self.replay['samples'][self.position]['monotonic']
                self.player.start()
            self.publish()
            return
        if not self.current:
            return
        if self.frozen is None:
            self.frozen = dict(self.current)
            self.frozen_samples = list(self.history)
            self.position = max(0, len(self.history)-1)
        else:
            self.frozen = None
            self.frozen_samples = None
        self.publish()

    @Slot(int)
    def inspect(self, index):
        if self.replay is not None:
            self.player.stop()
            self.playing = False
            self.position = max(0, min(index, len(self.replay['samples'])-1))
            self.publish()
            return
        if not self.history:
            return
        if self.frozen_samples is None:
            self.frozen_samples = list(self.history)
        self.position = max(0, min(index, len(self.frozen_samples)-1))
        self.frozen = dict(self.frozen_samples[self.position])
        self.publish()

    @Slot(str)
    def setTheme(self, theme_id):
        if theme_id not in [row['id'] for row in self.themeChoices]:
            raise ValueError('Theme is not installed')
        self.theme_data = load_theme(theme_id)
        self.publish()
        self.activeThemeChanged.emit()

    @Property('QVariantList', notify=themesChanged)
    def themeChoices(self):
        source=(ROOT,THEME_USER_ROOT)
        if self._theme_choices_cache is None or source!=self._theme_choices_source:
            self._theme_choices_cache=theme_packages.choices(*source)
            self._theme_choices_source=source
        return self._theme_choices_cache

    @Slot()
    def _invalidateThemeChoices(self):
        self._theme_choices_cache=None

    @Slot()
    def refreshThemes(self):
        self.themesChanged.emit()

    @Property(int, notify=themeIndexChanged)
    def themeIndex(self):
        return next((i for i,row in enumerate(self.themeChoices) if row['id']==self.theme_data['id']),0)

    @Property('QVariantList',notify=changed)
    def gpuChoices(self):
        return [{'id':g.get('id','index:0'),'name':'GPU '+str(g.get('index',0))+' · '+g.get('name','Unknown')} for g in alert_targets.gpu_list(self.visibleSample())]

    @Property(int,notify=changed)
    def gpuIndex(self):
        return next((i for i,g in enumerate(self.gpuChoices) if g['id']==self.display_gpu_id),0 if not self.display_gpu_id else -1)

    @Property(int,notify=changed)
    def thermalIndex(self):return next((i for i,row in enumerate(self.state['thermalChoices']) if row['id']==self.display_temperature_id),-1)

    @Slot(str)
    def selectTemperatureSensor(self,identity):
        if identity not in [row['id'] for row in self.state['thermalChoices']]:return
        self.display_temperature_id=identity;self.publish()

    @Slot(str)
    def selectGPU(self,identity):
        if identity not in [g['id'] for g in self.gpuChoices]:return
        self.display_gpu_id=identity;self.publish()

    @Property(str,notify=temperatureUnitChanged)
    def temperatureUnit(self):return self.temperature_unit

    @Slot(str)
    def setTemperatureUnit(self,unit):
        if unit not in ('C','F') or unit==self.temperature_unit:return
        self.temperature_unit=unit;self.alerts.temperature_unit=unit
        self.temperatureUnitChanged.emit();self.alertsChanged.emit();self.alertTargetsChanged.emit();self.publish()

    @Slot('QVariant',str,result=str)
    def formatTemperature(self,value,unit):return temperature.formatted(value,unit)

    @Slot(float,str,result=float)
    def displayTemperature(self,value,unit):return temperature.display(value,unit)

    @Slot(float,str,result=float)
    def temperatureCelsius(self,value,unit):return temperature.celsius(value,unit)

    @Property('QVariantMap', notify=alertsChanged)
    def alertState(self):
        def presentation(rule,is_temperature,maximum):
            return dict(rule,displayThreshold=temperature.display(rule['threshold'],self.temperature_unit) if is_temperature else rule['threshold'],
                        minimum=temperature.display(1,self.temperature_unit) if is_temperature else (0.1 if rule.get('metric') in ('rxRate','txRate') else 1),
                        maximum=temperature.display(maximum,self.temperature_unit) if is_temperature else maximum)
        rules=[]
        for key,spec in RULES.items():
            rule=dict(self.alerts.config['rules'][key],key=key,label=spec[0],unit='°'+self.temperature_unit if key=='temperature' else spec[1],duration=self.alerts.config['rules'][key].get('duration',self.alerts.config['dwell']))
            rules.append(presentation(rule,key=='temperature',spec[3]))
        custom=[]
        for rule in self.alerts.config['custom']:
            data=dict(rule,unit='°'+self.temperature_unit if rule['metric']=='temperature' else alert_targets.METRICS[rule['metric']][1],active=('custom:'+rule['id']) in self.alerts.active)
            maximum=100 if rule['metric']=='cpu' and rule['target']['kind'] not in ('process','process-name') else alert_targets.METRICS[rule['metric']][2]
            custom.append(presentation(data,rule['metric']=='temperature',maximum))
        return {'rules':rules,'dwell':self.alerts.config['dwell'],'active':len(self.alerts.active),'unread':self.alerts.unread,
                'events':list(reversed(self.alerts.events)), 'custom':custom,'message':self.alert_message,'error':self.alerts.error}

    @Slot(str,bool,float)
    def configureAlert(self,key,enabled,threshold):
        if key not in RULES:return
        config=json.loads(json.dumps(self.alerts.config))
        config['rules'][key].update(enabled=enabled,threshold=threshold)
        self.alerts.configure(config);self.alertsChanged.emit()

    @Property(bool,constant=True)
    def startHiddenRequested(self):return self.startup_hidden

    @Property('QVariantMap',notify=startupChanged)
    def startupState(self):
        return {'available':bool(self.startup and self.startup.available()),'enabled':bool(self.startup and self.startup.enabled()),'error':self.startup.error if self.startup else ''}

    @Slot(bool)
    def setStartAtLogin(self,enabled):
        if self.startup:self.startup.set_enabled(enabled)
        self.startupChanged.emit()

    @Property(bool,notify=backgroundChanged)
    def trayAvailable(self):return bool(self.tray and self.tray.available)

    @Slot(result=bool)
    def hideToTray(self):return self.tray.hide_window() if self.tray else False

    @Slot()
    def updateBackgroundPolicy(self):
        if self.tray:self.tray.update_policy()

    @Slot()
    def quitApplication(self):
        if self.tray:self.tray.quit()
        else:QCoreApplication.quit()

    @Property('QVariantMap',notify=deliveryChanged)
    def deliveryState(self):return self.notifier.state()

    @Slot(str,bool)
    def configureDelivery(self,key,value):
        if key not in ('desktop','sound','backgroundOnly','recoveries'):return
        self.notifier.configure(dict(self.notifier.config,**{key:value}))

    @Slot(int,int)
    def configureDeliveryLevels(self,volume,cooldown):
        self.notifier.configure(dict(self.notifier.config,volume=volume,cooldown=cooldown))

    @Slot()
    def testDesktopAlert(self):self.notifier.test_desktop()

    @Slot()
    def testAlertSound(self):self.notifier.test_sound()

    def current_alert_targets(self):
        if self.alert_targets is None:
            self.alert_targets = alert_targets.catalog(self.alert_catalog_sample)
        return self.alert_targets

    @Property('QVariantList',notify=alertTargetsChanged)
    def alertTargets(self):
        result=[]
        for row in self.current_alert_targets():
            metrics=[]
            for metric in row['metrics']:
                data=dict(metric,minimum=metric.get('minimum',1))
                if metric['id']=='temperature':data.update(unit='°'+self.temperature_unit,minimum=temperature.display(1,self.temperature_unit),maximum=temperature.display(metric['maximum'],self.temperature_unit))
                metrics.append(data)
            result.append(dict(row,metrics=metrics))
        return result

    @Slot(str,int)
    def configureAlertDuration(self,key,duration):
        if key not in RULES:return
        config=json.loads(json.dumps(self.alerts.config));config['rules'][key]['duration']=duration
        self.alerts.configure(config);self.alertsChanged.emit()

    @Slot(str,str,float,int)
    def addTargetAlert(self,target_id,metric,threshold,duration):
        target=next((row for row in self.current_alert_targets() if row['id']==target_id),None)
        if target is None:
            self.alert_message='Target is no longer available. Refresh the target selection.'
        elif len(self.alerts.config['custom'])>=64:
            self.alert_message='The maximum is 64 targeted rules.'
        else:
            config=json.loads(json.dumps(self.alerts.config))
            title=next((m['name'] for m in target['metrics'] if m['id']==metric),'')
            config['custom'].append({'id':uuid.uuid4().hex,'label':target['label']+' / '+title,'target':target['target'],'metric':metric,'threshold':threshold,'duration':duration,'enabled':True})
            before=len(self.alerts.config['custom']);self.alerts.configure(config)
            self.alert_message='Rule added.' if len(self.alerts.config['custom'])>before else 'Invalid threshold, duration or metric.'
        self.alertsChanged.emit()

    @Slot(str,float,int)
    def updateTargetAlert(self,identity,threshold,duration):
        config=json.loads(json.dumps(self.alerts.config))
        for rule in config['custom']:
            if rule['id']==identity:rule.update(threshold=threshold,duration=duration)
        self.alerts.configure(config);self.alertsChanged.emit()

    @Slot(str,bool)
    def enableTargetAlert(self,identity,enabled):
        config=json.loads(json.dumps(self.alerts.config))
        for rule in config['custom']:
            if rule['id']==identity:rule['enabled']=enabled
        self.alerts.configure(config);self.alertsChanged.emit()

    @Slot(str)
    def removeTargetAlert(self,identity):
        config=json.loads(json.dumps(self.alerts.config));config['custom']=[r for r in config['custom'] if r['id']!=identity]
        self.alerts.configure(config);self.alertsChanged.emit()

    @Slot(int)
    def setAlertDwell(self,seconds):
        config=dict(self.alerts.config,dwell=seconds)
        self.alerts.configure(config);self.alertsChanged.emit()

    @Slot()
    def markAlertsRead(self):
        self.alerts.unread=0;self.alertsChanged.emit()

    @Slot()
    def clearAlertHistory(self):
        try:
            self.evidence.clear()
            self._evidence_time=None;self._evidence_id=None
            self.alerts.clear()
        except OSError as error:self.alerts.error=str(error)
        self.alertsChanged.emit()

    @Property(str, notify=themesChanged)
    def themeMessage(self):return self.theme_message

    @Slot(str,bool)
    def installTheme(self,url,trusted):
        if not trusted:
            self.theme_message='Confirm that you trust the theme author before installing executable QML.'
        else:
            try:
                theme_id=theme_packages.install(ROOT,QUrl(url).toLocalFile(),THEME_USER_ROOT)
                self.theme_message='Installed '+theme_id+'. Select it from the theme list.'
            except Exception as error:self.theme_message='Install failed: '+str(error)
        self.themesChanged.emit()

    @Slot(str,str,str)
    def createTheme(self,url,theme_id,name):
        try:
            destination=Path(QUrl(url).toLocalFile())/theme_id
            path=theme_packages.create(ROOT,destination,theme_id,name)
            self.theme_message='Starter created at '+str(path)+'. Edit its QML, then package the folder.'
        except Exception as error:self.theme_message='Create failed: '+str(error)
        self.themesChanged.emit()

    @Slot(str,str)
    def packTheme(self,source,url):
        try:
            path=theme_packages.export(QUrl(source).toLocalFile(),QUrl(url).toLocalFile())
            self.theme_message='Packaged '+str(path)
        except Exception as error:self.theme_message='Package failed: '+str(error)
        self.themesChanged.emit()

    @Slot(str)
    def exportTheme(self,url):
        try:
            path=theme_packages.export(theme_packages.folder_for(ROOT,self.theme_data['id'],THEME_USER_ROOT),QUrl(url).toLocalFile(),ROOT)
            self.theme_message='Exported '+str(path)
        except Exception as error:self.theme_message='Export failed: '+str(error)
        self.themesChanged.emit()

    @Slot(int, float, str)
    def select(self, pid, started, kind):
        if kind not in ('family', 'process'):
            return
        identity = {'pid': pid, 'started': started, 'kind': kind}
        visible = self.replay['samples'][self.position] if self.replay is not None else self.frozen if self.frozen is not None else self.current
        record = find_record(visible, identity)
        if kind=='process' and self.replay is None and self.frozen is None:
            record=next((r for r in self.live_processes if r['pid']==pid and r['started']==started),record)
        if record is None:record=next((p for p in self.pins if p['pid']==pid and p['started']==started),None)
        identity['name'] = record['name'] if record else str(pid)
        self.selection = identity
        self.process_details={}
        if kind=='process' and self.replay is None and self.frozen is None:self.detailsRequested.emit(dict(identity))
        else:self.detailsRequested.emit(None)
        self.investigationChanged.emit()
        self.publish()

    @Slot(object)
    def acceptDetails(self,details):
        if self.selection and self.selection['kind']=='process' and details['pid']==self.selection['pid'] and details['started']==self.selection['started']:
            self.process_details=details;self.investigationChanged.emit()

    @Property('QVariantMap',notify=investigationChanged)
    def investigationState(self):
        identity=self.selection or {}
        live=self.replay is None and self.frozen is None
        row=next((r for r in self.live_processes if r['pid']==identity.get('pid') and r['started']==identity.get('started')),None) if live else None
        parent=next((r for r in self.live_processes if row and r['pid']==row.get('ppid') and r['started']<=row['started']),None)
        children=[display_record(r) for r in self.live_processes if row and r.get('ppid')==row['pid'] and r['started']>=row['started']][:200]
        details=self.process_details if live else {}
        return {'cpuOneCore':row.get('cpuOneCore',row['cpu']*max(1,len(self.current.get('cores',[]))) if row.get('cpu') is not None else None) if row else None,'collectionError':self.collection_error,'live':live,'process':identity.get('kind')=='process','row':display_record(row) if row else {},'details':details,
                'uptime':max(0,int(time.time()-row['started'])) if row else None,'parent':display_record(parent) if parent else {},'children':children,
                'pinned':self.replay is None and any(p['pid']==identity.get('pid') and p['started']==identity.get('started') for p in self.pins),
                'pins':[dict(p,alive=any(r['pid']==p['pid'] and r['started']==p['started'] for r in self.live_processes)) for p in self.pins],
                'pinCount':len(self.pins),'liveCount':len(self.live_processes),
                'searchingAll':live and self.view_mode==0 and bool(self.filter_text)}

    @Slot(int,float)
    def selectLiveProcess(self,pid,started):
        if self.replay is not None or self.frozen is not None:
            if not self.live_enabled:return
            self.goLive()
        self.select(pid,started,'process')

    @Slot(int,float)
    def unpinProcess(self,pid,started):
        self.pins=[p for p in self.pins if not (p['pid']==pid and p['started']==started)]
        self.investigationChanged.emit()

    @Slot()
    def toggleProcessPin(self):
        identity=self.selection
        if not identity or identity['kind']!='process':return
        existing=next((p for p in self.pins if p['pid']==identity['pid'] and p['started']==identity['started']),None)
        if existing:self.pins.remove(existing)
        elif self.replay is None and self.frozen is None and any(r['pid']==identity['pid'] and r['started']==identity['started'] for r in self.live_processes):
            if len(self.pins)>=8:self.notice='At most 8 processes can be pinned.';self.publish();return
            self.pins.append(dict(identity))
        self.investigationChanged.emit()

    @Slot()
    def clearSelection(self):
        self.selection = None
        self.process_details={};self.detailsRequested.emit(None);self.investigationChanged.emit()
        self.publish()

    def openRecording(self, path):
        recording = load_recording(path)  # Validate completely before changing visible state.
        self.player.stop()
        self.playing = False
        self.frozen = None
        self.frozen_samples = None
        self.selection = None
        self.process_details={};self.detailsRequested.emit(None);self.investigationChanged.emit()
        self.family_focus = None
        self.replay = recording
        self.replay_path = str(path)
        self.position = 0
        self.notice = 'Recorded session · '+Path(path).name
        self.publish()

    @Slot()
    def replayLatest(self):
        try:
            paths = list(self.recording_dir.glob('*.obs.json'))
            if not paths:
                raise ValueError('No saved windows yet. Save a window first.')
            self.openRecording(max(paths, key=lambda path: path.stat().st_mtime_ns))
        except (OSError, ValueError) as error:
            self.notice = str(error)
            self.publish()

    @Slot()
    def saveWindow(self):
        try:
            name = time.strftime('window-%Y%m%d-%H%M%S-')+uuid.uuid4().hex[:6]+'.obs.json'
            path = save_recording(self.recording_dir / name, self.state['host'], self.visibleSamples())
            self.notice = 'Saved '+path.name
        except (OSError, ValueError) as error:
            self.notice = 'Save failed: '+str(error)
        self.publish()

    @Slot()
    def goLive(self):
        if not self.live_enabled:
            return
        self.player.stop()
        self.playing = False
        self.replay = None
        self.frozen = None
        self.frozen_samples = None
        self.selection = None
        self.process_details={};self.detailsRequested.emit(None);self.investigationChanged.emit()
        self.family_focus = None
        self.notice = ''
        self.publish()

    @Slot(int)
    def step(self, amount):
        self.inspect(int(self.state['position'])+amount)

    def playTick(self):
        if not self.playing or self.replay is None:
            return
        target = self.sample_origin + time.monotonic()-self.play_origin
        samples = self.replay['samples']
        previous = self.position
        while self.position+1 < len(samples) and samples[self.position+1]['monotonic'] <= target:
            self.position += 1
        if self.position == len(samples)-1:
            self.playing = False
            self.player.stop()
        if previous != self.position or not self.playing:
            self.publish()


def terminal(theme='modern', view='families', replay_path=None, temperature_unit='C'):
    if sys.stdin.isatty() and sys.stdout.isatty():
        from terminal_ui import run_terminal
        return run_terminal(Collector, Monitor, theme, view, replay_path,temperature_unit)
    app = QCoreApplication([])
    collector = None if replay_path else Collector()
    recording = load_recording(replay_path) if replay_path else None
    tty = sys.stdout.isatty()
    received = 1 if recording else 0
    def draw(s):
        nonlocal received
        received += 1
        if received < 2:
            return
        if s.get('error'):
            print('Collection error:', s['error'])
            return
        width, height = shutil.get_terminal_size((100, 30))
        gpu = s['gpu']
        utilization = str(gpu['util'])+'%' if gpu['util'] is not None else 'N/A'
        vram = str(gpu['used'])+' / '+str(gpu['total'])+' GiB' if gpu['used'] is not None else 'N/A'
        host = recording['host'] if recording else socket.gethostname()
        lines = [f"OBSERVATORY    {host}    {s['time']}    {'RECORDED' if recording else 'LIVE'}",
                 '-' * min(width, 100),
                 f"CPU {s['cpu']:5.1f}%    RAM {s['memoryUsed']} / {s['memoryTotal']} GiB",
                 f"GPU {utilization}    VRAM {vram}    TEMP {temperature.formatted(gpu.get('temperature'),temperature_unit)}",
                 gpu['reason'],
                 f"NET down {s['rx']} MiB/s   up {s['tx']} MiB/s", '',
                 f"{'PID':>7}  {'PROCESS':<30} {'CPU %':>8} {'RSS MiB':>10} {'GPU MiB':>9}"]
        for row in s['families' if view == 'families' else 'gpuProcesses' if view == 'gpu' else 'processes'][:max(0,height-12)]:
            gpu_memory = 'N/A' if row.get('gpuMemory') is None else str(row['gpuMemory'])
            label = row['name'] + (' / '+str(row['count']) if 'count' in row else '')
            lines.append(f"{row['pid']:>7}  {label[:30]:<30} {str(row['cpu']) if row['cpu'] is not None else '—':>8} {row['memory']:>10.1f} {gpu_memory:>9}")
        lines += ['', 'Read-only prototype / CPU normalized to machine capacity / Ctrl+C exit']
        print(('\x1b[H\x1b[2J' if tty else '') + '\n'.join(line[:width] for line in lines), flush=True)
        if not tty:
            app.quit()
    if collector:
        collector.sampled.connect(draw)
    def stop():
        if collector:
            collector.requestInterruption()
            collector.wait()
    app.aboutToQuit.connect(stop)
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    pulse = QTimer()
    pulse.timeout.connect(lambda: None)
    pulse.start(200)
    if collector:
        collector.start()
    else:
        QTimer.singleShot(0, lambda: draw(recording['samples'][0]))
    return app.exec()


def capture(path, seconds):
    app = QCoreApplication([])
    monitor = Monitor()
    collector = Collector()
    collector.sampled.connect(monitor.accept)
    monitor.detailsRequested.connect(collector.requestDetails)
    collector.detailsSampled.connect(monitor.acceptDetails)
    def finish():
        try:
            save_recording(path, socket.gethostname(), monitor.history)
            print(json.dumps({'saved': str(path), 'samples': len(monitor.history)}))
            app.exit(0)
        except (OSError, ValueError) as error:
            print(str(error), file=sys.stderr)
            app.exit(1)
    def stop():
        collector.requestInterruption()
        collector.wait()
    app.aboutToQuit.connect(stop)
    collector.start()
    QTimer.singleShot(seconds*1000, finish)
    return app.exec()


def main():
    global USER_PATHS,THEME_USER_ROOT
    parser = argparse.ArgumentParser()
    parser.add_argument('--version',action='version',version='Observatory '+APP_VERSION)
    parser.add_argument('--view', choices=['processes', 'families', 'gpu'], default=None, help='Initial workload view (otherwise saved preference)')
    parser.add_argument('--temperature-unit',choices=['C','F'],help='Display temperatures in Celsius or Fahrenheit')
    parser.add_argument('--terminal', action='store_true', help='Read-only terminal companion using the same collector')
    parser.add_argument('--theme', default=None, help='Installed desktop theme (otherwise saved preference)')
    parser.add_argument('--smoke', action='store_true', help='Exit after a real sample and report QML errors')
    parser.add_argument('--screenshot', help='Save a screenshot after collection')
    parser.add_argument('--compact', action='store_true', default=None, help='Use compact desktop spacing and rows')
    parser.add_argument('--renderer', choices=['auto','software'], default='auto', help='Qt scene renderer (default auto; software forces Canvas for Process Orbit)')
    parser.add_argument('--window-size', metavar='WIDTHxHEIGHT', help='Initial desktop size, minimum 760x600')
    parser.add_argument('--preferences', type=Path, default=None, help='Desktop preferences file')
    parser.add_argument('--profile',type=Path,help='Isolated user profile directory (default uses XDG folders)')
    parser.add_argument('--start-hidden',action='store_true',help='Start in the tray if supported; otherwise show the window')
    parser.add_argument('--autostart',action='store_true',help='Login startup: honor the saved start-hidden choice')
    parser.add_argument('--show-alerts',action='store_true',help='Open the event center, reusing an existing instance')
    parser.add_argument('--quit',action='store_true',help='Quit the running GUI for this profile')
    parser.add_argument('--no-preferences', action='store_true', help='Use defaults and do not read or save preferences')
    source = parser.add_mutually_exclusive_group()
    source.add_argument('--replay', help='Open a recorded telemetry window without starting collectors')
    source.add_argument('--capture', help='Record a telemetry window to this path without opening a GUI')
    parser.add_argument('--seconds', type=int, default=10, choices=range(1,121), metavar='1..120', help='Capture duration (default 10)')
    packages=parser.add_mutually_exclusive_group()
    packages.add_argument('--theme-list',action='store_true')
    packages.add_argument('--theme-create',nargs=2,metavar=('ID','DIRECTORY'))
    packages.add_argument('--theme-pack',nargs=2,metavar=('DIRECTORY','ARCHIVE'))
    packages.add_argument('--theme-install',metavar='ARCHIVE')
    packages.add_argument('--theme-export',nargs=2,metavar=('ID','ARCHIVE'))
    parser.add_argument('--trust-theme',action='store_true',help='Acknowledge that installed QML themes execute code')
    args = parser.parse_args()
    USER_PATHS=AppPaths(args.profile);THEME_USER_ROOT=USER_PATHS.themes
    custom_preferences=args.preferences is not None
    if args.preferences is None:args.preferences=USER_PATHS.preferences
    try:
        if args.theme_list:print(json.dumps(theme_packages.choices(ROOT,THEME_USER_ROOT),indent=2));return 0
        if args.theme_create:
            theme_id,directory=args.theme_create
            print(theme_packages.create(ROOT,directory,theme_id,theme_id.replace('-',' ').title()));return 0
        if args.theme_pack:print(theme_packages.export(*args.theme_pack));return 0
        if args.theme_export:
            theme_id,archive=args.theme_export
            print(theme_packages.export(theme_packages.folder_for(ROOT,theme_id,THEME_USER_ROOT),archive,ROOT));return 0
        if args.theme_install:
            if not args.trust_theme:parser.error('Themes execute QML code. Use --trust-theme only for authors you trust.')
            print(theme_packages.install(ROOT,args.theme_install,THEME_USER_ROOT));return 0
    except Exception as error:
        print(str(error),file=sys.stderr);return 2
    persist_preferences = not (args.no_preferences or args.smoke or args.screenshot or args.terminal or args.capture)
    migration={'copied':[],'errors':[]}
    if persist_preferences and not args.profile and not custom_preferences:migration=USER_PATHS.migrate(ROOT)
    prefs = load_preferences(args.preferences) if persist_preferences else dict(DEFAULTS)
    if args.theme is None:
        args.theme=prefs['theme'] if prefs['theme'] in [row['id'] for row in theme_packages.choices(ROOT,THEME_USER_ROOT)] else 'modern'
    try:load_theme(args.theme)
    except (OSError,ValueError) as error:parser.error(str(error))
    args.temperature_unit=args.temperature_unit or (load_preferences(args.preferences)['temperatureUnit'] if args.terminal and not args.no_preferences else prefs['temperatureUnit'])
    args.view = args.view or ['processes','families','gpu'][prefs['viewMode']]
    if args.compact is None:
        args.compact = prefs['compact']
    if args.window_size:
        if not re.fullmatch(r'\d{3,4}x\d{3,4}', args.window_size):
            parser.error('Window size must be WIDTHxHEIGHT')
        dimensions = tuple(int(value) for value in args.window_size.split('x'))
        if not (760 <= dimensions[0] <= 4096 and 600 <= dimensions[1] <= 4096):
            parser.error('Window size must be between 760x600 and 4096x4096')
    if args.capture:
        return capture(args.capture, args.seconds)
    if args.terminal:
        try:
            return terminal(args.theme, args.view, args.replay,args.temperature_unit)
        except (OSError, ValueError) as error:
            print(str(error), file=sys.stderr)
            return 2
    configure_render_loop(args.renderer)
    if args.renderer == 'software':
        QQuickWindow.setSceneGraphBackend('software')
    from PySide6.QtWidgets import QApplication
    app = QApplication(sys.argv[:1])
    app.setApplicationName('Observatory')
    app.setApplicationVersion((ROOT/'VERSION').read_text().strip())
    app.setDesktopFileName('observatory')
    gate=None
    if persist_preferences:
        from instance import InstanceGate
        try:
            gate=InstanceGate(USER_PATHS,args.preferences)
            primary=gate.start('quit' if args.quit else 'alerts' if args.show_alerts else 'background' if args.autostart or args.start_hidden else 'show')
            if not primary:return 0
            if args.quit:gate.stop();return 0
        except (OSError,RuntimeError) as error:
            print(str(error),file=sys.stderr);return 2
    app.setWindowIcon(QIcon(str(ROOT/'assets/observatory.svg')))
    monitor = Monitor(args.theme, live_enabled=not args.replay)
    monitor.startup_hidden=bool(persist_preferences and not args.show_alerts and (args.start_hidden or (args.autostart and prefs['startHidden'])))
    monitor.startup=StartupManager(USER_PATHS)
    if migration['copied']:monitor.notice='Migrated existing preferences and data to standard user folders.'
    if migration['errors']:monitor.notice='Some legacy data could not be migrated: '+'; '.join(migration['errors'])
    signal.signal(signal.SIGTERM,lambda *_:monitor.quitApplication())
    signal.signal(signal.SIGINT,lambda *_:monitor.quitApplication())
    monitor.alerts=AlertEngine(prefs['alerts'],(args.preferences.parent/'events.json' if custom_preferences else USER_PATHS.events) if persist_preferences else None)
    monitor.alerts.on_event=monitor.alertRaised.emit
    monitor.alerts.capture=monitor.captureAlertEvidence
    monitor.setTemperatureUnit(args.temperature_unit)
    monitor.notifier.enabled=persist_preferences
    monitor.notifier.configure(prefs['delivery'])
    app.aboutToQuit.connect(monitor.notifier.stop)
    if args.replay:
        try:
            monitor.openRecording(args.replay)
        except (OSError, ValueError) as error:
            print(str(error), file=sys.stderr)
            return 2
    engine = QQmlApplicationEngine()
    from terrain_renderer import TerrainProvider
    engine.addImageProvider('terrain', TerrainProvider(monitor))
    from phase_portrait import PortraitProvider
    engine.addImageProvider('portrait', PortraitProvider(monitor.portrait))
    engine.rootContext().setContextProperty('portrait', monitor.portrait)
    from workload_flow import WorkloadFlowProvider
    engine.addImageProvider('workloadflow', WorkloadFlowProvider(monitor.flow))
    engine.rootContext().setContextProperty('workloadFlow', monitor.flow)
    from process_stars import ProcessStarsProvider
    engine.addImageProvider('processstars', ProcessStarsProvider(monitor.stars))
    engine.rootContext().setContextProperty('processStars', monitor.stars)
    engine.rootContext().setContextProperty('monitor', monitor)
    errors = []
    engine.warnings.connect(lambda warnings: errors.extend(str(w) for w in warnings))
    engine.load(QUrl.fromLocalFile(str(ROOT / 'Shell.qml')))
    if not engine.rootObjects():
        print('\n'.join(errors), file=sys.stderr)
        return 1
    engine.rootObjects()[0].setProperty('viewMode', ['processes', 'families', 'gpu'].index(args.view))
    engine.rootObjects()[0].setProperty('compact', args.compact)
    window = engine.rootObjects()[0]
    renderer_failed = False

    def retry_with_software(_error, message):
        nonlocal renderer_failed
        if renderer_failed:
            return
        renderer_failed = True
        print(f'Qt graphics initialization failed ({message}). Retrying with software rendering.', file=sys.stderr)
        app.quit()

    if args.renderer == 'auto':
        window.sceneGraphError.connect(retry_with_software, Qt.ConnectionType.QueuedConnection)
        # Fault injection is limited to smoke mode so CI can exercise frozen re-exec.
        if args.smoke and os.environ.get('OBSERVATORY_TEST_RENDERER_RETRY')=='1':
            QTimer.singleShot(50,lambda:retry_with_software(None,'injected smoke-test failure'))

    window.setProperty('layoutPreset', prefs['layoutPreset'])
    window.setProperty('sortMode', prefs['sortMode'])
    window.setProperty('motionEnabled', prefs['motionEnabled'])
    window.setProperty('atlasQuality',prefs['atlasQuality'])
    window.setProperty('closeToTray',prefs['closeToTray'])
    window.setProperty('startHidden',prefs['startHidden'])
    window.resize(*(dimensions if args.window_size else (prefs['width'], prefs['height'])))
    monitor.notifier.foreground=lambda:window.isVisible() and window.windowState()!=Qt.WindowMinimized and app.applicationState()==Qt.ApplicationActive
    def store_preferences():
        if not persist_preferences:
            return
        values = {key:window.property(key) for key in ('compact','motionEnabled','atlasQuality','closeToTray','startHidden','layoutPreset','sortMode','viewMode','width','height')}
        # Member inspection is transient; reopen its parent Families view.
        if values['viewMode'] == 3:
            values['viewMode'] = 1
        values['theme'] = monitor.theme_data['id']
        values['temperatureUnit']=monitor.temperatureUnit
        values['alerts']=monitor.alerts.config
        values['delivery']=monitor.notifier.config
        try:
            save_preferences(args.preferences, values)
        except OSError as error:
            print('Could not save preferences: '+str(error), file=sys.stderr)
    app.aboutToQuit.connect(store_preferences)
    if persist_preferences:
        from tray import TrayController
        monitor.tray=TrayController(app,window,monitor,ROOT,store_preferences)
        monitor.tray.availabilityChanged.connect(monitor.backgroundChanged.emit)
        monitor.backgroundChanged.emit()
    collector = None if args.replay else Collector()
    if collector:
        def update_sample_interval():
            collector.sample_wait_steps = 15 if monitor.theme_data['id'] in ('process-orbit', 'shared-process-orbit', 'isobar', 'shared-isobar', 'meridian', 'shared-meridian', 'attractor', 'shared-attractor', 'event-horizon', 'shared-event-horizon') else 10

        update_sample_interval()
        monitor.activeThemeChanged.connect(update_sample_interval)
        collector.sampled.connect(monitor.accept)
        monitor.detailsRequested.connect(collector.requestDetails)
        collector.detailsSampled.connect(monitor.acceptDetails)
        collector.start()
    def stop():
        if collector:
            collector.requestInterruption()
            collector.wait()
    app.aboutToQuit.connect(stop)
    if monitor.startup_hidden:
        if monitor.tray and monitor.tray.available:
            monitor.tray.hide_window()
        else:window.showNormal();monitor.notice='Start-hidden requested, but no supported tray is available; showing the window.';monitor.publish()
    if gate:
        def instance_action(command):
            if command=='quit':monitor.quitApplication()
            elif command!='background':
                if monitor.tray:monitor.tray.show_window()
                else:window.showNormal();window.requestActivate()
                if command=='alerts':QTimer.singleShot(0,lambda:QMetaObject.invokeMethod(window,'openAlerts'))
        gate.bind(instance_action);app.aboutToQuit.connect(gate.stop)
    if args.show_alerts:QTimer.singleShot(0,lambda:QMetaObject.invokeMethod(window,'openAlerts'))
    if args.smoke or args.screenshot:
        def finish():
            if args.smoke:
                from PySide6.QtTest import QTest
                from PySide6.QtQuick import QQuickItem
                from PySide6.QtCore import Qt, QPointF, QMetaObject, Q_ARG
                window = engine.rootObjects()[0]
                window.requestActivate()
                QTest.qWait(100)
                if not window.property('activeLayout'):
                    errors.append('Theme layout failed to load')
                QMetaObject.invokeMethod(window, 'scrollToWorkloads')
                QTest.qWait(120)
                def visual_item(name):
                    if window.property('activeLayout') in ('process-orbit', 'isobar', 'meridian', 'attractor', 'event-horizon'):
                        # Avoid traversing dynamic Orbit delegates through PySide type discovery.
                        return window.findChild(QQuickItem, name)
                    pending = [window.contentItem()]
                    while pending:
                        item = pending.pop()
                        if item.objectName() == name:
                            return item
                        pending.extend(item.childItems())
                    return None
                row = visual_item('processRow0')
                if row:
                    point = row.mapToScene(QPointF(row.width()/2, row.height()/2))
                    QTest.mouseClick(window, Qt.LeftButton, pos=point.toPoint())
                    QTest.qWait(50)
                    if not window.property('selected'):
                        errors.append('Process row selection failed')
                    if window.property('viewMode') == 1:
                        original_selection = window.property('selected')
                        QMetaObject.invokeMethod(window, 'scrollToInspector')
                        QTest.qWait(120)
                        members_button = visual_item('inspectMembers')
                        if members_button and members_button.isVisible():
                            point = members_button.mapToScene(QPointF(members_button.width()/2, members_button.height()/2))
                            QTest.mouseClick(window, Qt.LeftButton, pos=point.toPoint())
                            QTest.qWait(40)
                            if window.property('viewMode') != 3 or visual_item('processList').property('count') == 0:
                                errors.append('Family member drill-down failed')
                            window.setProperty('viewMode', 1)
                            monitor.select(original_selection['pid'], original_selection['started'], original_selection['kind'])
                            QTest.qWait(40)
                        else:
                            errors.append('Family drill-down control missing')
                elif (window.property('activeLayout') not in ('process-orbit', 'isobar', 'meridian', 'attractor', 'event-horizon') and
                      visual_item('processList') and visual_item('processList').property('count')):
                    errors.append('Process delegate not found')
                QMetaObject.invokeMethod(window, 'scrollToWorkloads')
                QTest.qWait(120)
                process_filter = visual_item('processFilter')
                if process_filter:
                    process_filter.setProperty('text', '__observatory_nonexistent_process__')
                    QTest.qWait(40)
                    view = visual_item('processList')
                    if view and view.property('count') != 0:
                        errors.append('Process filtering failed')
                    process_filter.setProperty('text', '')
                else:
                    errors.append('Process filter not found')
                # Test the global Hold shortcut independently of a focused key.
                focus_target = visual_item('processList')
                if focus_target:
                    focus_target.forceActiveFocus()
                if monitor.replay is None:
                    QTest.keyClick(window, Qt.Key_Space)
                    if not monitor.state['held']:
                        errors.append('Space did not hold the timeline')
                    monitor.inspect(0)
                    if monitor.state.get('monotonic') != monitor.history[0]['monotonic']:
                        errors.append('Historical sample selection failed')
                    QTest.keyClick(window, Qt.Key_Space)
                    if monitor.state['held']:
                        errors.append('Space did not resume live state')
                else:
                    QTest.keyClick(window, Qt.Key_Space)
                    if not monitor.playing:
                        errors.append('Space did not start replay')
                    QTest.keyClick(window, Qt.Key_Space)
                    if monitor.playing:
                        errors.append('Space did not pause replay')
                # Exercise the same save/replay contract used by both interfaces.
                import tempfile
                original_replay = monitor.replay_path if monitor.replay is not None else None
                original_selection = monitor.selection
                original_dir = monitor.recording_dir
                expected_time = monitor.visibleSamples()[0]['monotonic']
                with tempfile.TemporaryDirectory() as temporary:
                    monitor.recording_dir = Path(temporary)
                    monitor.saveWindow()
                    monitor.replayLatest()
                    if not monitor.state['replaying'] or monitor.state['monotonic'] != expected_time:
                        errors.append('Saved-window replay failed')
                    monitor.step(1)
                    if monitor.state['position'] != min(1, len(monitor.visibleSamples())-1):
                        errors.append('Replay stepping failed')
                    if original_replay:
                        monitor.openRecording(original_replay)
                    else:
                        monitor.goLive()
                monitor.recording_dir = original_dir
                if original_selection:
                    monitor.select(original_selection['pid'], original_selection['started'], original_selection['kind'])
                original_theme = monitor.theme_data['id']
                monitor.setTheme('receiver' if original_theme == 'modern' else 'modern')
                QTest.qWait(80)
                monitor.setTheme(original_theme)
                QTest.qWait(80)
                original_view = window.property('viewMode')
                window.setProperty('viewMode', 2)
                QTest.qWait(40)
                window.setProperty('viewMode', original_view)
                original_density = window.property('compact')
                window.setProperty('compact', not original_density)
                QTest.qWait(60)
                window.setProperty('compact', original_density)
                motion_switch = visual_item('needleMotionSwitch')
                if motion_switch:
                    original_motion = window.property('motionEnabled')
                    QMetaObject.invokeMethod(motion_switch, 'clicked')
                    if window.property('motionEnabled') == original_motion:
                        errors.append('Needle motion control failed')
                    QMetaObject.invokeMethod(motion_switch, 'clicked')
                QMetaObject.invokeMethod(window, 'scrollToTop')
                QTest.qWait(60)
                QMetaObject.invokeMethod(window, 'scrollToChart')
                QTest.qWait(40)
                dial = visual_item('tuningDial')
                if dial and len(monitor.visibleSamples()) > 1:
                    was_replay = monitor.replay is not None
                    old_position = monitor.state['position']
                    QMetaObject.invokeMethod(dial, 'moved', Q_ARG('double', 1.0))
                    if monitor.state['position'] != 1 or not monitor.state['held']:
                        errors.append('Rotary timeline control failed')
                    if was_replay:
                        monitor.inspect(old_position)
                    else:
                        monitor.toggleHold()
                    QTest.qWait(40)
                QMetaObject.invokeMethod(window, 'scrollToOverview')
                QTest.qWait(120)
                chart = visual_item('overviewTrace')
                if chart and monitor.visibleSamples():
                    was_replay = monitor.replay is not None
                    old_position = monitor.state['position']
                    point = chart.mapToScene(QPointF(41, chart.height()/2))
                    QTest.mouseClick(window, Qt.LeftButton, pos=point.toPoint())
                    if monitor.state['position'] != 0 or not monitor.state['held']:
                        errors.append('Chart click-to-inspect failed')
                    if was_replay:
                        monitor.inspect(old_position)
                    else:
                        monitor.toggleHold()
                    QTest.qWait(40)
                QMetaObject.invokeMethod(window, 'scrollToTop')
                QTest.qWait(40)
            actual_renderer = str(engine.rootObjects()[0].rendererInterface().graphicsApi())
            if args.smoke and args.renderer == 'software' and actual_renderer != 'GraphicsApi.Software':
                errors.append('Requested software renderer was not selected')
            def complete(captured=True):
                if not captured:errors.append('Screenshot capture failed or timed out')
                print(json.dumps({'samples': len(monitor.visibleSamples()), 'errors': errors,
                                  'replaying': monitor.replay is not None,
                                  'graphics_api': actual_renderer,
                                  'gpu': monitor.state.get('gpu'), 'processes': monitor.state.get('processCount')}))
                app.exit(1 if errors or not monitor.visibleSamples() else 0)
            if args.screenshot:
                capture_window(engine.rootObjects()[0],args.screenshot,complete)
            else:complete()
        QTimer.singleShot(3500, finish)
    status = app.exec()
    if renderer_failed:
        os.execv(sys.executable, software_retry_argv(sys.executable, sys.argv, getattr(sys, 'frozen', False)))
    return status


if __name__ == '__main__':
    sys.exit(main())
