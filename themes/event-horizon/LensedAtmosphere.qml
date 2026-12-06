import QtQuick

// Static art only: geometry follows layout/scroll, never the animation clock.
Item {
    id:atmosphere
    objectName:"horizonAtmosphere"
    required property var view
    readonly property rect scene:view.sceneBounds
    readonly property real railWidth:view.small ? 220 : 275
    readonly property real plotTop:view.starsMode ? 78 : 50
    readonly property real fieldWidth:Math.max(1,scene.width-railWidth-12)
    readonly property real fieldHeight:Math.max(1,scene.height-plotTop)
    readonly property real centerX:scene.x+fieldWidth/2
    readonly property real centerY:scene.y+plotTop+fieldHeight/2

    Image {
        id:dust
        objectName:"horizonDustTexture"
        x:atmosphere.centerX-width/2;y:atmosphere.centerY-height*.55
        width:Math.max(620,atmosphere.fieldWidth*1.25);height:width*2/3
        source:"dust-atmosphere.png";sourceSize:Qt.size(1536,1024)
        fillMode:Image.PreserveAspectFit;cache:true;smooth:true;asynchronous:true
        opacity:.48
    }
    // Quiet areas follow the live layout instead of text masks baked into art.
    // Ordinary gradient quads; no intermediate layer, blur, or opacity mask.
    Rectangle {
        x:0;y:Math.max(0,atmosphere.scene.y+atmosphere.scene.height-12)
        width:parent.width;height:Math.max(1,parent.height-y)
        gradient:Gradient {
            GradientStop { position:0;color:"#00040609" }
            GradientStop { position:Math.min(1,110/Math.max(1,atmosphere.height-y));color:atmosphere.view.background }
            GradientStop { position:1;color:atmosphere.view.background }
        }
    }
    Rectangle {
        x:atmosphere.scene.x+atmosphere.fieldWidth-32;y:0
        width:Math.max(1,parent.width-x);height:parent.height
        gradient:Gradient {
            orientation:Gradient.Horizontal
            GradientStop { position:0;color:"#00040609" }
            GradientStop { position:.12;color:atmosphere.view.background }
            GradientStop { position:1;color:atmosphere.view.background }
        }
    }
}
