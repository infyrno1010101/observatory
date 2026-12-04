"""The static fallback must retain the complete fold across motion/envelope bounds."""
from pathlib import Path
import unittest
from PySide6.QtCore import QCoreApplication
from PySide6.QtQml import QJSEngine


class LightfoldGeometryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app=QCoreApplication.instance() or QCoreApplication([])
        cls.engine=QJSEngine()
        source=(Path(__file__).resolve().parents[1]/'themes/attractor/LightfoldGeometry.js').read_text()
        cls.engine.evaluate(source.replace('.pragma library',''))
        cls.bounds=cls.engine.evaluate('''(function(w,h,phase,memory,known) {
            var b={left:1e9,right:-1e9,top:1e9,bottom:-1e9};
            for(var i=0;i<=96;i++)for(var j=-1;j<=1;j++){
                var p=point(i/96,j,w,h,phase,memory,known);
                b.left=Math.min(b.left,p.x);b.right=Math.max(b.right,p.x);
                b.top=Math.min(b.top,p.y);b.bottom=Math.max(b.bottom,p.y);
            }return b;
        })''')

    def test_curls_remain_inside_stage_at_extreme_ram_and_precession(self):
        for w,h in [(552,300),(874,440),(1070,440)]:
            for phase in range(0,141,10):
                for memory in (0,1):
                    b=self.bounds.call([w,h,phase,memory,True]).toVariant()
                    self.assertGreater(b['left'],2,(w,h,phase,memory,b))
                    self.assertLess(b['right'],w-2,(w,h,phase,memory,b))
                    self.assertGreater(b['top'],2,(w,h,phase,memory,b))
                    self.assertLess(b['bottom'],h-2,(w,h,phase,memory,b))

    def test_unknown_ram_uses_neutral_envelope(self):
        neutral=self.bounds.call([874,440,10,.5,True]).toVariant()
        unknown=self.bounds.call([874,440,10,0,False]).toVariant()
        self.assertEqual(unknown,neutral)
