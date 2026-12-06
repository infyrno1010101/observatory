"""Exercise nearest-sample picking against the visible chart positions."""
import json,random,sys
from pathlib import Path
from PySide6.QtCore import QUrl,QPoint,Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine,QQmlComponent,QQmlExpression
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

root=Path(__file__).resolve().parents[1]
app=QGuiApplication([]);engine=QQmlEngine();errors=[]
engine.warnings.connect(lambda ws:errors.extend(str(w) for w in ws))
component=QQmlComponent(engine,QUrl.fromLocalFile(str(root/'themes/attractor/HistoryPlot.qml')))
plot=component.create();assert plot,component.errors()
window=QQuickWindow();window.resize(760,160);plot.setParentItem(window.contentItem());plot.setHeight(100)
rng=random.Random(7326);checked=0
datasets=[[],[1.],[1.,2.],[i*1.5+(i%3)*.01 for i in range(120)],list(range(119))+[1e20]]
for times in datasets:
    plot.setProperty('times',times)
    for width in (0,2,4,760,1440):
        plot.setWidth(width)
        positions=plot.property('sampleX')
        if hasattr(positions,'toVariant'):positions=positions.toVariant()
        queries=[-100.,0.,float(width),float(width)+100.]+[rng.uniform(-20,width+20) for _ in range(200)]
        queries+=positions[:len(times)]
        queries += [(a+b)/2 for a,b in zip(positions[:len(times)-1],positions[1:len(times)])]
        expression=QQmlExpression(engine.rootContext(),plot,'('+json.dumps(queries)+').map(x=>indexAt(x))')
        result,undefined=expression.evaluate();assert not expression.hasError(),expression.error().toString()
        actual=result.toVariant() if hasattr(result,'toVariant') else result
        expected=[min(range(len(times)),key=lambda i:abs(positions[i]-x)) if times else -1 for x in queries]
        assert actual==expected,(times,width,next((q,a,b) for q,a,b in zip(queries,actual,expected) if a!=b))
        checked+=len(queries)

# Real pointer and click handlers, with missing readings and an irregular gap.
plot.setWidth(760);times=[1.,2.,3.,20.,21.]
plot.setProperty('times',times);plot.setProperty('labels',['one','two','three','gap','last'])
plot.setProperty('traces',[dict(name='CPU',values=[1.,None,3.,None,5.],color='#98d9ff')])
picked=[];plot.inspected.connect(picked.append);window.show();window.requestActivate();QTest.qWait(60)
for x in (3,40,300,700,757):
    QTest.mouseMove(window,QPoint(x,40));QTest.qWait(10)
    positions=plot.property('sampleX')
    if hasattr(positions,'toVariant'):positions=positions.toVariant()
    expected=min(range(len(times)),key=lambda i:abs(positions[i]-x))
    assert plot.property('hovered')==expected
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(x,40));QTest.qWait(5)
    assert picked[-1]==expected,picked
assert not errors,errors
print(json.dumps(dict(nearest_positions_checked=checked,hover_and_click_checks=len(picked),errors=errors)))
window.close()
