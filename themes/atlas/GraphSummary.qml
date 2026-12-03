import QtQuick
import QtQuick.Layouts

RowLayout {
    id:rail
    required property var stats
    required property var tokens
    property string unit:''
    property string deltaUnit:unit
    property color tint:tokens.accent
    implicitHeight:33;spacing:8
    function number(value,suffix){return typeof value==='number' && isFinite(value) ? value.toFixed(Math.abs(value)<1 ? 2:1)+suffix:'—'}
    Repeater {
        model:[{label:'LOW',value:rail.number(rail.stats.minimum,rail.unit)}, {label:'MEAN',value:rail.number(rail.stats.mean,rail.unit)}, {label:'HIGH',value:rail.number(rail.stats.maximum,rail.unit)}, {label:'Δ PREVIOUS',value:(typeof rail.stats.delta==='number' && rail.stats.delta>0 ? '+':'')+rail.number(rail.stats.delta,rail.deltaUnit)}]
        ColumnLayout { required property var modelData;Layout.fillWidth:true;spacing:3
            Text { text:modelData.label;color:rail.tokens.muted;font.family:'monospace';font.pixelSize:7;font.letterSpacing:.7 }
            Text { text:modelData.value;color:rail.tint;font.family:'monospace';font.pixelSize:10;Layout.fillWidth:true;elide:Text.ElideRight }
        }
    }
}
