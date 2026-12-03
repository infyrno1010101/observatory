import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id:io
    required property var snapshot
    required property var tokens
    property bool receiver:false
    property bool compact:false
    property bool motionEnabled:true
    property var selectionState:null
    property bool selectionReady:false
    property int diskRangeIndex:0
    property int netRangeIndex:0
    readonly property var rangeBytes:[0,1048576,10485760,104857600,1048576000,10485760000]
    readonly property real diskMeterDivisor:diskRangeIndex>0 ? 1048576:diskDivisor
    readonly property real netMeterDivisor:netRangeIndex>0 ? 1048576:netDivisor
    readonly property real diskMeterMaximum:diskRangeIndex>0 ? rangeBytes[diskRangeIndex]/1048576:meterCeiling(diskRead.ceiling)
    readonly property real netMeterMaximum:netRangeIndex>0 ? rangeBytes[netRangeIndex]/1048576:meterCeiling(netRx.ceiling)
    onDiskRangeIndexChanged:retainSelection()
    onNetRangeIndexChanged:retainSelection()
    readonly property bool keyboardBusy:diskRange.activeFocus || netRange.activeFocus || diskPicker.activeFocus || diskPicker.popup.visible || volumePicker.activeFocus || volumePicker.popup.visible || networkPicker.activeFocus || networkPicker.popup.visible
    property string sourceKey:snapshot.ioSourceKey || ''
    property var diskSamples:snapshot.disks || []
    property var volumeSamples:snapshot.volumes || []
    property var interfaceSamples:snapshot.interfaces || []
    property var disks:snapshot.ioDevices ? snapshot.ioDevices.disks:diskSamples
    property var volumes:snapshot.ioDevices ? snapshot.ioDevices.volumes:volumeSamples
    property var interfaces:snapshot.ioDevices ? snapshot.ioDevices.interfaces:interfaceSamples
    property string diskId:''
    property string netId:''
    property string volumeId:''
    function retainSelection(){
        if(selectionReady && selectionState){selectionState.diskId=diskId;selectionState.netId=netId;selectionState.volumeId=volumeId;selectionState.sourceKey=sourceKey;selectionState.diskRangeIndex=diskRangeIndex;selectionState.netRangeIndex=netRangeIndex}
    }
    function restoreSelection(){
        selectionReady=false
        var saved=selectionState
        if(saved && saved.sourceKey===sourceKey){diskId=saved.diskId || '';netId=saved.netId || '';volumeId=saved.volumeId || '';diskRangeIndex=saved.diskRangeIndex || 0;netRangeIndex=saved.netRangeIndex || 0}
        else {diskId='';netId='';volumeId='';diskRangeIndex=0;netRangeIndex=0}
        initializeDisks();initializeNetwork();initializeVolumes()
        selectionReady=true;retainSelection()
    }
    function initializeDisks(){
        if(diskId || !disks.length)return
        var chosen=0
        for(var i=0;i<disks.length;i++)if(!/^(loop|ram|dm-|sr)/.test(disks[i].label)){chosen=i;break}
        diskId=disks[chosen].id
    }
    function initializeNetwork(){
        if(netId || !interfaces.length)return
        var chosen=0,rank=-1
        for(var i=0;i<interfaces.length;i++){
            var row=record(interfaceSamples,interfaces[i].id),physical=/^(en|eth|wl)/.test(interfaces[i].label)
            var score=(row.isUp ? 4:0)+(interfaces[i].label!=='lo' ? 2:0)+(physical ? 1:0)
            if(score>rank){rank=score;chosen=i}
        }
        netId=interfaces[chosen].id
    }
    function initializeVolumes(){if(!volumeId && volumes.length)volumeId=volumes[0].id}
    onDisksChanged:initializeDisks()
    onInterfacesChanged:initializeNetwork()
    onVolumesChanged:initializeVolumes()
    onSourceKeyChanged:{if(selectionReady)restoreSelection()}
    onDiskIdChanged:retainSelection()
    onNetIdChanged:retainSelection()
    onVolumeIdChanged:retainSelection()
    Component.onCompleted:restoreSelection()
    function indexOf(rows,id){if(!id)return rows.length ? 0:-1;for(var i=0;i<rows.length;i++)if(rows[i].id===id)return i;return -1}
    function record(rows,id){var i=indexOf(rows,id);return i>=0 ? rows[i]:({})}
    property int diskIndex:indexOf(disks,diskId)
    property int netIndex:indexOf(interfaces,netId)
    property int volumeIndex:indexOf(volumes,volumeId)
    property var disk:record(diskSamples,diskId)
    property var net:record(interfaceSamples,netId)
    property var volume:record(volumeSamples,volumeId)
    function rawSeries(id,key){var h=(snapshot.ioHistory || {})[id];return h && h[key] ? h[key]:[]}
    function ratePeak(id,first,second){var a=rawSeries(id,first),b=rawSeries(id,second),peak=0;for(var i=0;i<a.length;i++)if(typeof a[i]==='number')peak=Math.max(peak,a[i]);for(var j=0;j<b.length;j++)if(typeof b[j]==='number')peak=Math.max(peak,b[j]);return peak}
    property real diskDivisor:ratePeak(diskId,'readRate','writeRate')>=1048576 ? 1048576:ratePeak(diskId,'readRate','writeRate')>=1024 ? 1024:1
    property real netDivisor:ratePeak(netId,'rxRate','txRate')>=1048576 ? 1048576:ratePeak(netId,'rxRate','txRate')>=1024 ? 1024:1
    function rateUnit(divisor){return divisor===1048576 ? 'MiB/s':divisor===1024 ? 'KiB/s':'B/s'}
    function series(id,key,divisor){return rawSeries(id,key).map(function(v){return typeof v==='number' ? v/divisor:null})}
    function rate(v){if(typeof v!=='number')return '—';var divisor=v>=1048576 ? 1048576:v>=1024 ? 1024:1;return (v/divisor).toFixed(divisor===1 ? 1:2)+' '+rateUnit(divisor)}
    function capacity(v){return typeof v==='number' ? (v/1073741824).toFixed(1)+' GiB':'—'}
    function pct(v){return typeof v==='number' ? v.toFixed(1)+'%':'—'}
    function meterCeiling(value){if(!(value>0))return 1;var power=Math.pow(10,Math.floor(Math.log(value)/Math.LN10)),n=value/power;return (n<=1 ? 1:n<=2 ? 2:n<=5 ? 5:10)*power}
    function ceiling(a,b){var peak=0;for(var i=0;i<a.length;i++)if(typeof a[i]==='number')peak=Math.max(peak,a[i]);for(var j=0;j<b.length;j++)if(typeof b[j]==='number')peak=Math.max(peak,b[j]);return peak>0 ? peak*1.15:1}
    property var plotTokens:receiver ? ({line:'#35452f',muted:'#a9bb94',accent:'#d2df9f',secondary:'#e2ad77',text:'#e3ebc5'}):tokens
    property color foreground:receiver ? '#e3ebc5':tokens.text
    property color muted:receiver ? '#a9bb94':tokens.muted
    implicitHeight:cards.implicitHeight+(receiver ? 52:0)
    component Copy:Text { textFormat:Text.PlainText;color:io.foreground;font.pixelSize:12;wrapMode:Text.WordWrap }
    component Heading:Copy {
        Layout.fillWidth:true;font.pixelSize:10;font.letterSpacing:1.4;color:io.receiver ? '#34402e':io.plotTokens.accent
        topPadding:io.receiver ? 6:0;bottomPadding:io.receiver ? 6:0;leftPadding:io.receiver ? 8:0
        Rectangle { visible:io.receiver;anchors.fill:parent;z:-1;border.color:'#7c896d';radius:1
            gradient:Gradient { GradientStop { position:0;color:'#e1e5d2' } GradientStop { position:.18;color:'#c0cab0' } GradientStop { position:1;color:'#9eae8e' } }
        }
    }
    component DevicePicker:ComboBox {
        id:picker
        Layout.fillWidth:true;textRole:'label';font.pixelSize:12;padding:9;rightPadding:26
        contentItem:Text { text:picker.displayText;textFormat:Text.PlainText;color:io.foreground;font:picker.font;elide:Text.ElideMiddle;verticalAlignment:Text.AlignVCenter }
        indicator:Text { text:'⌄';color:io.plotTokens.accent;x:picker.width-22;anchors.verticalCenter:parent.verticalCenter }
        background:Rectangle { color:io.receiver ? '#172219':io.tokens.background;radius:io.receiver ? 2:5;border.color:picker.activeFocus ? io.plotTokens.accent:io.plotTokens.line;border.width:io.receiver ? 2:1 }
        popup:Popup {
            y:picker.height;width:picker.width;padding:1;implicitHeight:Math.min(250,contentItem.implicitHeight+2)
            contentItem:ListView { clip:true;implicitHeight:contentHeight;model:picker.popup.visible ? picker.delegateModel:null;currentIndex:picker.highlightedIndex;ScrollBar.vertical:ScrollBar {} }
            background:Rectangle { color:io.receiver ? '#172219':io.tokens.surface;border.color:io.plotTokens.line }
        }
        delegate:ItemDelegate {
            required property var modelData
            required property int index
            width:picker.width;highlighted:picker.highlightedIndex===index
            contentItem:Text { text:modelData.label;textFormat:Text.PlainText;color:io.foreground;elide:Text.ElideMiddle;font.pixelSize:12 }
            background:Rectangle { color:parent.highlighted ? (io.receiver ? '#34472d':io.tokens.raised):'transparent' }
        }
    }
    component InspectArea:MouseArea {
        required property var trace
        anchors.fill:parent;cursorShape:Qt.PointingHandCursor
        onClicked:function(mouse){var index=trace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)}
    }
    component Face:Rectangle {
        id:chassis
        color:io.receiver ? '#142018':io.tokens.surface;radius:io.receiver ? 4:8;border.color:io.receiver ? '#78856d':io.tokens.line;border.width:io.receiver ? 2:1
        Rectangle { visible:io.receiver;x:3;y:3;width:parent.width-6;height:2;color:'#071009' }
        Rectangle { visible:io.receiver;anchors.fill:parent;anchors.margins:1;color:'transparent';radius:3;border.color:'#a1ae91' }
        Repeater { model:io.receiver ? 4:0
            Rectangle { required property int index;width:6;height:6;radius:3;x:index%2 ? chassis.width-10:4;y:index<2 ? 4:chassis.height-10;border.color:'#59664e'
                gradient:Gradient { GradientStop { position:0;color:'#dde3ca' } GradientStop { position:.5;color:'#7f8e6e' } GradientStop { position:1;color:'#b5c1a0' } }
                Rectangle { anchors.centerIn:parent;width:4;height:1;color:'#455139';rotation:index%2 ? 20:-15 }
            }
        }
        Rectangle { visible:!io.receiver;anchors.left:parent.left;anchors.top:parent.top;anchors.leftMargin:16;width:40;height:2;color:io.plotTokens.accent }
    }
    Rectangle {
        visible:io.receiver;width:parent.width;height:44;radius:3;border.color:'#738365'
        gradient:Gradient { GradientStop { position:0;color:'#e0e5d1' } GradientStop { position:.12;color:'#c2ccb2' } GradientStop { position:1;color:'#9cab8c' } }
        RowLayout { anchors.fill:parent;anchors.leftMargin:16;anchors.rightMargin:16;spacing:12
            Text { text:'INPUT / OUTPUT';color:'#2c3e25';font.pixelSize:12;font.letterSpacing:2;font.bold:true;Layout.fillWidth:true }
            Text { text:io.motionEnabled ? 'NEEDLE RESPONSE / SMOOTH':'NEEDLE RESPONSE / DIRECT';color:'#3a4e30';font.pixelSize:9 }
        }
    }
    GridLayout {
        id:cards;y:io.receiver ? 52:0;width:parent.width;columns:width<850 ? 1:2;columnSpacing:14;rowSpacing:14
        Face {
            objectName:'diskIoPanel';Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredHeight:diskContent.implicitHeight+32;Layout.alignment:Qt.AlignTop
            ColumnLayout {
                id:diskContent;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:16;spacing:10
                Heading { text:io.receiver ? 'STORAGE / DEVICE MONITOR':'04 / STORAGE TELEMETRY' }
                DevicePicker { id:diskPicker;objectName:'diskDevicePicker';model:io.disks;currentIndex:io.diskIndex;onActivated:function(index){io.diskId=io.disks[index].id};Accessible.name:'Disk device';displayText:currentIndex<0 ? 'Disk unavailable':currentText+(io.disk.id ? '':' · unavailable at this moment') }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'READ  '+io.rate(io.disk.readRate);color:io.plotTokens.accent;Layout.fillWidth:true }
                    Copy { text:'WRITE  '+io.rate(io.disk.writeRate);color:io.plotTokens.secondary;Layout.fillWidth:true }
                }
                VintageRangeControl { id:diskRange;objectName:'diskMeterRange';visible:io.receiver;Layout.fillWidth:true;currentIndex:io.diskRangeIndex;motionEnabled:io.motionEnabled;onActivated:function(index){io.diskRangeIndex=index} }
                RowLayout { visible:io.receiver;Layout.fillWidth:true;spacing:10
                    VintageIOMeter { objectName:'receiverDiskReadMeter';Layout.fillWidth:true;Layout.preferredHeight:178;label:'DISK READ';unit:io.rateUnit(io.diskMeterDivisor);maximum:io.diskMeterMaximum;reading:typeof io.disk.readRate==='number' ? io.disk.readRate/io.diskMeterDivisor:null;display:io.rate(io.disk.readRate);motionEnabled:io.motionEnabled }
                    VintageIOMeter { objectName:'receiverDiskWriteMeter';Layout.fillWidth:true;Layout.preferredHeight:178;label:'DISK WRITE';unit:io.rateUnit(io.diskMeterDivisor);maximum:io.diskMeterMaximum;reading:typeof io.disk.writeRate==='number' ? io.disk.writeRate/io.diskMeterDivisor:null;display:io.rate(io.disk.writeRate);motionEnabled:io.motionEnabled }
                }
                Copy { visible:io.receiver;text:'THROUGHPUT · '+(io.diskRangeIndex===0 ? 'AUTO':'FIXED')+' · 0–'+io.diskMeterMaximum.toFixed(1)+' '+io.rateUnit(io.diskMeterDivisor);font.pixelSize:9;color:io.muted;Layout.fillWidth:true }
                Copy { text:'Device active time  '+io.pct(io.disk.busy);Accessible.name:'Disk active time';Layout.fillWidth:true }
                Rectangle { Layout.fillWidth:true;height:4;color:io.plotTokens.line;radius:2
                    Rectangle { width:parent.width*(typeof io.disk.busy==='number' ? Math.max(0,Math.min(100,io.disk.busy))/100:0);height:parent.height;radius:2;color:io.plotTokens.accent }
                }
                Item { Layout.fillWidth:true;Layout.preferredHeight:100
                    SignalTrace { id:diskRead;objectName:'diskIoHistory';anchors.fill:parent;values:io.series(io.diskId,'readRate',io.diskDivisor);times:io.snapshot.sampleTimes || [];tokens:io.plotTokens;showAxis:true;axisWidth:42;fillArea:true;ceiling:io.ceiling(values,diskWrite.values);cursor:io.snapshot.held || io.snapshot.replaying ? io.snapshot.position:-1 }
                    SignalTrace { id:diskWrite;anchors.fill:parent;values:io.series(io.diskId,'writeRate',io.diskDivisor);times:io.snapshot.sampleTimes || [];tokens:io.plotTokens;axisWidth:42;drawGrid:false;tint:io.plotTokens.secondary;ceiling:diskRead.ceiling }
                    InspectArea { objectName:'diskRatesInspect';trace:diskRead }
                }
                Copy { text:'History · '+io.rateUnit(io.diskDivisor)+' · read / write · click to inspect';font.pixelSize:10;color:io.muted }
                SignalTrace {
                    id:diskBusy;objectName:'diskBusyHistory';Layout.fillWidth:true;Layout.preferredHeight:66
                    values:io.rawSeries(io.diskId,'busy');times:io.snapshot.sampleTimes || [];tokens:io.plotTokens;showAxis:true;axisWidth:42;unit:'%';ceiling:100
                    cursor:io.snapshot.held || io.snapshot.replaying ? io.snapshot.position:-1
                    InspectArea { objectName:'diskBusyInspect';trace:diskBusy }
                }
                Copy { text:'History · device active time · 0–100%';font.pixelSize:10;color:io.muted }
                DevicePicker { id:volumePicker;objectName:'volumeDevicePicker';model:io.volumes;currentIndex:io.volumeIndex;onActivated:function(index){io.volumeId=io.volumes[index].id};Accessible.name:'Mounted filesystem';displayText:currentIndex<0 ? 'Filesystem unavailable':currentText+(io.volume.id ? '':' · unavailable at this moment') }
                Copy { text:'FREE  '+io.capacity(io.volume.free)+' / '+io.capacity(io.volume.total)+'  ·  '+io.pct(io.volume.freePercent);Layout.fillWidth:true }
                Row { visible:io.receiver;Layout.fillWidth:true;spacing:3
                    Repeater { model:24
                        Rectangle { required property int index;width:Math.max(2,(diskContent.width-69)/24);height:8
                            color:typeof io.volume.freePercent==='number' && index<(100-io.volume.freePercent)/100*24 ? (index>=21 ? '#d6a471':'#c8d59b'):'#293a27'
                            border.color:'#43513a';border.width:1
                        }
                    }
                }
                Copy { visible:io.receiver;text:'FILESYSTEM USED · SEGMENTED CAPACITY INDICATOR';font.pixelSize:9;color:io.muted }
                Copy { text:'Device: '+(io.volume.device || 'unavailable')+' · mount: '+(io.volume.mount || 'unavailable');color:io.muted;font.pixelSize:10;Layout.fillWidth:true }
                Copy { text:'Active time measures I/O requests in progress, not disk fullness. Filesystem capacity is separate; partitions and layered devices may overlap. Rates and activity are unknown on the first sample or after a counter reset.';color:io.muted;font.pixelSize:10;Layout.fillWidth:true }
            }
        }
        Face {
            objectName:'networkIoPanel';Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredHeight:netContent.implicitHeight+32;Layout.alignment:Qt.AlignTop
            ColumnLayout {
                id:netContent;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:16;spacing:10
                Heading { text:io.receiver ? 'NETWORK / SIGNAL MONITOR':'05 / NETWORK TELEMETRY' }
                DevicePicker { id:networkPicker;objectName:'networkDevicePicker';model:io.interfaces;currentIndex:io.netIndex;onActivated:function(index){io.netId=io.interfaces[index].id};Accessible.name:'Network interface';displayText:currentIndex<0 ? 'Interface unavailable':currentText+(io.net.id ? '':' · unavailable at this moment') }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'RECEIVE  '+io.rate(io.net.rxRate);color:io.plotTokens.accent;Layout.fillWidth:true }
                    Copy { text:'SEND  '+io.rate(io.net.txRate);color:io.plotTokens.secondary;Layout.fillWidth:true }
                }
                VintageRangeControl { id:netRange;objectName:'networkMeterRange';visible:io.receiver;Layout.fillWidth:true;currentIndex:io.netRangeIndex;motionEnabled:io.motionEnabled;onActivated:function(index){io.netRangeIndex=index} }
                RowLayout { visible:io.receiver;Layout.fillWidth:true;spacing:10
                    VintageIOMeter { objectName:'receiverNetworkRxMeter';Layout.fillWidth:true;Layout.preferredHeight:178;label:'NETWORK RECEIVE';unit:io.rateUnit(io.netMeterDivisor);maximum:io.netMeterMaximum;reading:typeof io.net.rxRate==='number' ? io.net.rxRate/io.netMeterDivisor:null;display:io.rate(io.net.rxRate);motionEnabled:io.motionEnabled }
                    VintageIOMeter { objectName:'receiverNetworkTxMeter';Layout.fillWidth:true;Layout.preferredHeight:178;label:'NETWORK SEND';unit:io.rateUnit(io.netMeterDivisor);maximum:io.netMeterMaximum;reading:typeof io.net.txRate==='number' ? io.net.txRate/io.netMeterDivisor:null;display:io.rate(io.net.txRate);motionEnabled:io.motionEnabled }
                }
                Copy { visible:io.receiver;text:'THROUGHPUT · '+(io.netRangeIndex===0 ? 'AUTO':'FIXED')+' · 0–'+io.netMeterMaximum.toFixed(1)+' '+io.rateUnit(io.netMeterDivisor);font.pixelSize:9;color:io.muted;Layout.fillWidth:true }
                RowLayout { Layout.fillWidth:true
                    Rectangle { width:io.receiver ? 10:6;height:width;radius:width/2;color:io.net.isUp===true ? io.plotTokens.accent:io.muted;border.width:io.receiver ? 2:0;border.color:'#0b120b' }
                    Copy { text:io.net.isUp===true ? 'INTERFACE UP':io.net.isUp===false ? 'INTERFACE DOWN':'STATUS UNKNOWN';Layout.fillWidth:true }
                    Copy { text:typeof io.net.speed==='number' && io.net.speed>0 ? io.net.speed+' Mb/s link':'Link speed unknown';font.pixelSize:10;color:io.muted }
                }
                Item { Layout.fillWidth:true;Layout.preferredHeight:100
                    SignalTrace { id:netRx;objectName:'networkIoHistory';anchors.fill:parent;values:io.series(io.netId,'rxRate',io.netDivisor);times:io.snapshot.sampleTimes || [];tokens:io.plotTokens;showAxis:true;axisWidth:42;fillArea:true;ceiling:io.ceiling(values,netTx.values);cursor:io.snapshot.held || io.snapshot.replaying ? io.snapshot.position:-1 }
                    SignalTrace { id:netTx;anchors.fill:parent;values:io.series(io.netId,'txRate',io.netDivisor);times:io.snapshot.sampleTimes || [];tokens:io.plotTokens;axisWidth:42;drawGrid:false;tint:io.plotTokens.secondary;ceiling:netRx.ceiling }
                    InspectArea { objectName:'networkRatesInspect';trace:netRx }
                }
                Copy { text:'History · '+io.rateUnit(io.netDivisor)+' · receive / send · click to inspect';font.pixelSize:10;color:io.muted }
                Copy { text:'Device: '+(io.net.label || 'unavailable')+'  ·  MTU '+(typeof io.net.mtu==='number' ? io.net.mtu:'—');Layout.fillWidth:true }
                Copy { text:'Interface up means enabled, not verified internet access. Traffic includes all activity reported by this interface; virtual adapters and loopback may overlap. B/s, KiB/s and MiB/s measure bytes per second; link Mb/s measures bits per second. Gaps mean unavailable data.';color:io.muted;font.pixelSize:10;Layout.fillWidth:true }
                Copy { text:io.snapshot.held || io.snapshot.replaying ? 'HISTORICAL SNAPSHOT · selectors include devices in this history window':'LIVE DEVICES · use selectors to inspect each device';font.pixelSize:10;color:io.plotTokens.accent;Layout.fillWidth:true }
            }
        }
    }
}
