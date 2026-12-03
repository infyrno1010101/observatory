import QtQuick
import QtQuick.Controls

ToolTip {
    id:tip
    property var tokens:({text:'#e0eef4',line:'#243746'})
    delay:250;padding:9
    implicitWidth:Math.min(430,contentItem.implicitWidth+leftPadding+rightPadding)
    contentItem:Text { text:tip.text;textFormat:Text.PlainText;color:tip.tokens.text;font.family:'monospace';font.pixelSize:11;wrapMode:Text.WordWrap }
    background:Rectangle { color:'#112330';border.color:tip.tokens.line;radius:2 }
}
