"""Steady telemetry must not rediscover static inventories or cache readings."""
import tempfile
import unittest
import errno
from pathlib import Path
from unittest.mock import patch
from PySide6.QtCore import QCoreApplication
import main
from hardware import Hardware


class RenderLoopTests(unittest.TestCase):
    def test_native_wayland_gpu_uses_basic_unless_explicitly_overridden(self):
        for env in ({'QT_QPA_PLATFORM':'wayland'}, {'QT_QPA_PLATFORM':'wayland-egl'}, {'XDG_SESSION_TYPE':'wayland'}):
            main.configure_render_loop('auto',env);self.assertEqual(env['QSG_RENDER_LOOP'],'basic')
        env={'QT_QPA_PLATFORM':'wayland','QSG_RENDER_LOOP':'threaded'}
        main.configure_render_loop('auto',env);self.assertEqual(env['QSG_RENDER_LOOP'],'threaded')

    def test_software_and_explicit_other_platform_keep_qt_defaults(self):
        for renderer,env in [('software',{'QT_QPA_PLATFORM':'wayland'}),('auto',{'XDG_SESSION_TYPE':'wayland','QT_QPA_PLATFORM':'offscreen'}),('auto',{'XDG_SESSION_TYPE':'wayland','QT_QPA_PLATFORM':'xcb'}),('auto',{})]:
            main.configure_render_loop(renderer,env);self.assertNotIn('QSG_RENDER_LOOP',env)


class ThemeInventoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):cls.app=QCoreApplication.instance() or QCoreApplication([])

    def test_telemetry_keeps_inventory_cached_and_index_signals_specific(self):
        choices=main.theme_packages.choices
        with patch('main.theme_packages.choices',wraps=choices) as discover:
            m=main.Monitor('event-horizon');changes=[]
            m.themeIndexChanged.connect(lambda:changes.append(True))
            initial=m.themeChoices;index=m.themeIndex
            for _ in range(100):m.publish();self.assertEqual(m.themeIndex,index)
            self.assertEqual(discover.call_count,1)
            self.assertEqual(changes,[])
            m.setTheme('modern');self.assertEqual(m.themeIndex,0)
            self.assertEqual(discover.call_count,1)
            self.assertEqual(len(changes),1)
            m.refreshThemes();self.assertEqual(m.themeChoices,initial)
            self.assertEqual(discover.call_count,2)
            self.assertEqual(len(changes),2)

    def test_changed_theme_root_is_discovered(self):
        m=main.Monitor();m.themeChoices
        with tempfile.TemporaryDirectory() as directory,patch.object(main,'THEME_USER_ROOT',Path(directory)):
            with patch('main.theme_packages.choices',return_value=[{'id':'custom','name':'Custom'}]) as discover:
                self.assertEqual(m.themeChoices,[{'id':'custom','name':'Custom'}]);m.themeChoices
                self.assertEqual(discover.call_count,1)

    def test_compact_state_reused_until_publication_including_hold(self):
        m=main.Monitor('event-horizon')
        def sample(t,cpu):
            return dict(time=str(t),monotonic=float(t),cpu=cpu,cores=[cpu],memory=20.,gpu={},processes=[],families=[],gpuProcesses=[])
        m.accept(sample(1,10.))
        with patch.object(m,'build_state',wraps=m.build_state) as build:
            for _ in range(100):self.assertEqual(m.orbitState['cpu'],10.)
            self.assertEqual(build.call_count,1)
            m.accept(sample(2,30.));self.assertEqual(m.orbitState['cpu'],30.)
            self.assertEqual(build.call_count,2)
            m.toggleHold();self.assertEqual(m.orbitState['cpu'],30.)
            m.accept(sample(3,80.));self.assertEqual(m.orbitState['cpu'],30.)
            m.inspect(0);self.assertEqual(m.orbitState['cpu'],10.)
            m.toggleHold();self.assertEqual(m.orbitState['cpu'],80.)


class SensorInventoryTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name);self.hwmon=self.root/'class';self.hwmon.mkdir()

    def chip(self,name,driver='demo',value=42000):
        device=self.root/'devices'/name;physical=device/'hwmon'/('hwmon'+name)
        physical.mkdir(parents=True);(physical/'device').symlink_to(device,target_is_directory=True)
        for file,text in [('name',driver),('temp1_label','Package'),('temp1_input',str(value)),('temp1_max','85000'),('temp1_crit','95000')]:
            (physical/file).write_text(text)
        link=self.hwmon/('hwmon'+name);link.symlink_to(physical,target_is_directory=True)
        return physical,link

    def hardware(self):
        h=Hardware(root=self.root/'no-cpus',stat_path=None,hwmon_root=self.hwmon)
        h.read_temperatures=lambda:{}
        return h

    def test_inventory_cached_but_temperature_and_limits_are_live(self):
        physical,_=self.chip('0');h=self.hardware();reads=[];read_text=Path.read_text
        def read(path,*a,**kw):reads.append(path.name);return read_text(path,*a,**kw)
        with patch.object(Path,'read_text',read):
            first=h.sample([],now=0)['temperatures'][0]
            (physical/'temp1_input').write_text('47000');(physical/'temp1_max').write_text('90000')
            latest=h.sample([],now=1)['temperatures'][0]
        self.assertEqual(reads.count('temp1_label'),1)
        self.assertEqual(reads.count('temp1_input'),2)
        self.assertEqual(first['temperature'],42.)
        self.assertEqual(latest['temperature'],47.);self.assertEqual(latest['high'],90.)
        self.assertEqual(first['id'],latest['id'])

    def test_recycled_class_symlink_cannot_alias_old_sensor_identity(self):
        old,link=self.chip('0');h=self.hardware();identity=h.sample([],now=0)['temperatures'][0]['id']
        new,newlink=self.chip('1',driver='other',value=55000)
        newlink.unlink();link.unlink();link.symlink_to(new,target_is_directory=True);(old/'temp1_input').unlink()
        self.assertEqual(h.sample([],now=1)['temperatures'],[])
        newrow=h.sample([],now=2)['temperatures'][0]
        self.assertEqual(newrow['temperature'],55.);self.assertNotEqual(newrow['id'],identity)

    def test_new_sensor_is_discovered_within_inventory_interval(self):
        self.chip('0');h=self.hardware();self.assertEqual(len(h.sample([],now=0)['temperatures']),1)
        self.chip('1');self.assertEqual(len(h.sample([],now=1)['temperatures']),1)
        self.assertEqual(len(h.sample([],now=5)['temperatures']),2)

    def test_unavailable_reading_keeps_inventory_but_is_retried(self):
        physical,_=self.chip('0');h=self.hardware();original=Path.read_text
        denied=True;reads=[]
        def read(path,*args,**kwargs):
            reads.append(path.name)
            if path==physical/'temp1_input' and denied:
                raise OSError(errno.ENODATA,'No reading available')
            return original(path,*args,**kwargs)
        with patch.object(Path,'read_text',read):
            self.assertEqual(h.sample([],now=0)['temperatures'],[])
            self.assertEqual(h.sample([],now=1)['temperatures'],[])
            denied=False
            self.assertEqual(h.sample([],now=2)['temperatures'][0]['temperature'],42.)
        self.assertEqual(reads.count('temp1_input'),3)
        self.assertEqual(reads.count('temp1_label'),1)
