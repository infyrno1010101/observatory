import QtQuick

Rectangle {
    id:wood
    color:'#59351f'
    gradient:Gradient { orientation:Gradient.Horizontal;GradientStop { position:0;color:'#1e130e' } GradientStop { position:.15;color:'#6b462b' } GradientStop { position:.6;color:'#835134' } GradientStop { position:1;color:'#2e1b11' } }
    Canvas {
        anchors.fill:parent
        onWidthChanged:requestPaint()
        onHeightChanged:requestPaint()
        onPaint:{
            var c=getContext('2d');c.reset();c.lineWidth=.7
            for(var i=0;i<18;i++){
                var x=i*width/18
                c.strokeStyle=i%3 ? 'rgba(23,10,3,0.34)':'rgba(215,160,102,0.24)'
                c.beginPath();c.moveTo(x,0);c.bezierCurveTo(x+6,height*.24,x-7,height*.65,x+2,height);c.stroke()
            }
        }
    }
    Rectangle { anchors.left:parent.left;width:1;height:parent.height;color:'#bd8e60';opacity:.5 }
    Rectangle { anchors.right:parent.right;width:2;height:parent.height;color:'#140e0a' }
}
