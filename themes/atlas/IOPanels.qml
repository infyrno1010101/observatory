import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id:io
    property var linkedCursor:null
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
    readonly property real diskMeterMaximum:diskRangeIndex>0 ? rangeBytes[diskRangeIndex]/1048576:meterCeiling(diskReadChannel.ceiling)
    readonly property real netMeterMaximum:netRangeIndex>0 ? rangeBytes[netRangeIndex]/1048576:meterCeiling(netReceiveChannel.ceiling)
    onDiskRangeIndexChanged:retainSelection()
    onNetRangeIndexChanged:retainSelection()
    readonly property bool keyboardBusy:diskPicker.activeFocus || diskPicker.popup.visible || volumePicker.activeFocus || volumePicker.popup.visible || networkPicker.activeFocus || networkPicker.popup.visible || diskHelp.activeFocus || networkHelp.activeFocus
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
    function totalSeries(id,a,b,divisor){var first=rawSeries(id,a),second=rawSeries(id,b),result=[];for(var i=0;i<first.length;i++)result.push(typeof first[i]==='number' && typeof second[i]==='number' ? (first[i]+second[i])/divisor:null);return result}
    function rate(v){if(typeof v!=='number')return '—';var divisor=v>=1048576 ? 1048576:v>=1024 ? 1024:1;return (v/divisor).toFixed(divisor===1 ? 1:2)+' '+rateUnit(divisor)}
    function capacity(v){return typeof v==='number' ? (v/1073741824).toFixed(1)+' GiB':'—'}
    function pct(v){return typeof v==='number' ? v.toFixed(1)+'%':'—'}
    function meterCeiling(value){if(!(value>0))return 1;var power=Math.pow(10,Math.floor(Math.log(value)/Math.LN10)),n=value/power;return (n<=1 ? 1:n<=2 ? 2:n<=5 ? 5:10)*power}
    function ceiling(a,b){var peak=0;for(var i=0;i<a.length;i++)if(typeof a[i]==='number')peak=Math.max(peak,a[i]);for(var j=0;j<b.length;j++)if(typeof b[j]==='number')peak=Math.max(peak,b[j]);return peak>0 ? peak*1.15:1}
    property var plotTokens:receiver ? ({line:'#35452f',muted:'#a9bb94',accent:'#d2df9f',secondary:'#e2ad77',text:'#e3ebc5'}):tokens
    property color foreground:receiver ? '#e3ebc5':tokens.text
    property color muted:receiver ? '#a9bb94':tokens.muted
    implicitHeight:cards.implicitHeight
    signal explain(string title,string body)
    readonly property real diskCeiling:meterCeiling(ceiling(series(diskId,'readRate',diskDivisor),series(diskId,'writeRate',diskDivisor)))
    readonly property real networkCeiling:meterCeiling(ceiling(series(netId,'rxRate',netDivisor),series(netId,'txRate',netDivisor)))
    function scaled(value,divisor){return typeof value==='number' && isFinite(value) ? value/divisor:null}
    component Copy:Text { textFormat:Text.PlainText;color:io.tokens.text;font.family:'monospace';font.pixelSize:10;wrapMode:Text.WordWrap }
    component DevicePicker:ComboBox {
        id:picker;Layout.fillWidth:true;textRole:'label';font.pixelSize:10;font.family:'monospace';padding:6;rightPadding:22
        contentItem:Text { text:picker.displayText;textFormat:Text.PlainText;color:io.tokens.text;font:picker.font;elide:Text.ElideMiddle;verticalAlignment:Text.AlignVCenter }
        indicator:Text { text:'⌄';color:io.tokens.accent;x:picker.width-16;anchors.verticalCenter:parent.verticalCenter }
        background:Rectangle { color:'#0b1722';border.color:picker.activeFocus ? io.tokens.accent:io.tokens.line }
        popup:Popup {
            y:picker.height;width:picker.width;padding:1;implicitHeight:Math.min(250,contentItem.implicitHeight+2)
            contentItem:ListView { clip:true;implicitHeight:contentHeight;model:picker.popup.visible ? picker.delegateModel:null;currentIndex:picker.highlightedIndex;ScrollBar.vertical:ScrollBar {} }
            background:Rectangle { color:'#0b1722';border.color:io.tokens.line }
        }
        delegate:ItemDelegate {
            required property var modelData;required property int index
            width:picker.width;highlighted:picker.highlightedIndex===index
            contentItem:Text { text:modelData.label;textFormat:Text.PlainText;color:io.tokens.text;elide:Text.ElideMiddle;font.family:'monospace';font.pixelSize:10 }
            background:Rectangle { color:parent.highlighted ? '#203747':'transparent' }
        }
    }
    component Help:Button {
        id:button;text:'Guide';padding:5
        contentItem:Text { text:button.text;color:io.tokens.accent;font.family:'monospace';font.pixelSize:9 }
        background:Rectangle { color:button.hovered ? '#1b303d':'#0b1722';border.color:button.activeFocus ? io.tokens.accent:io.tokens.line }
    }
    component Face:Rectangle {
        color:'#09131e';border.color:io.tokens.line
        Rectangle { x:0;y:0;width:28;height:1;color:io.tokens.accent }
    }
    GridLayout {
        id:cards;width:parent.width;columns:width<1000 ? 1:2;columnSpacing:8;rowSpacing:8
        Face {
            objectName:'diskIoPanel';Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredHeight:diskContent.implicitHeight+24;Layout.alignment:Qt.AlignTop
            ColumnLayout {
                id:diskContent;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;spacing:8
                RowLayout { Layout.fillWidth:true
                    Copy { text:'04 / STORAGE INSTRUMENTS';color:io.tokens.accent;Layout.fillWidth:true;font.letterSpacing:1 }
                    Help { id:diskHelp;objectName:'atlasDiskGuide';Accessible.name:'Explain storage instruments';onClicked:io.explain('Storage instruments','Read and write are separate measured rates on the same zero-based scale. Cyan is read; magenta is write. The scale adapts to known retained samples, not the disk’s rated maximum. Calibrated strips show the current reading, retained range and mean. Fine stems mark measured samples; dashed guides are complete 5- and 15-sample means. FREQ counts readings in value bands. Hover links a timestamp; click to Hold. Active time is requests in progress, not disk fullness. Mounted filesystem capacity is separate and is not necessarily a one-to-one match with the selected I/O device. Gaps remain unknown after a reset, first sample or device disappearance.') }
                }
                DevicePicker { id:diskPicker;objectName:'diskDevicePicker';model:io.disks;currentIndex:io.diskIndex;onActivated:function(index){io.diskId=io.disks[index].id};Accessible.name:'Disk device';displayText:currentIndex<0 ? 'Disk unavailable':currentText+(io.disk.id ? '':' · unavailable at this moment') }
                RowLayout { Layout.fillWidth:true;spacing:6
                    TransferChannel { id:diskReadChannel;Layout.fillWidth:true;Layout.preferredWidth:1;Layout.preferredHeight:io.compact ? 252:274;title:'01 / READ';traceName:'diskIoHistory';tokens:io.tokens;snapshot:io.snapshot;linkedCursor:io.linkedCursor;values:io.series(io.diskId,'readRate',io.diskDivisor);reading:io.scaled(io.disk.readRate,io.diskDivisor);readout:io.rate(io.disk.readRate);unit:io.rateUnit(io.diskDivisor);ceiling:io.diskCeiling }
                    TransferChannel { id:diskWriteChannel;Layout.fillWidth:true;Layout.preferredWidth:1;Layout.preferredHeight:io.compact ? 252:274;title:'02 / WRITE';traceName:'atlasDiskWriteHistory';tokens:io.tokens;snapshot:io.snapshot;linkedCursor:io.linkedCursor;tint:io.tokens.secondary;values:io.series(io.diskId,'writeRate',io.diskDivisor);reading:io.scaled(io.disk.writeRate,io.diskDivisor);readout:io.rate(io.disk.writeRate);unit:io.rateUnit(io.diskDivisor);ceiling:io.diskCeiling }
                }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'DEVICE ACTIVE / '+io.pct(io.disk.busy);Layout.fillWidth:true;color:io.tokens.muted }
                    Copy { text:'0–100% · NOT CAPACITY';font.pixelSize:8;color:io.tokens.muted }
                }
                SignalTrace { id:diskBusy;objectName:'diskBusyHistory';Layout.fillWidth:true;Layout.preferredHeight:64;values:io.rawSeries(io.diskId,'busy');times:io.snapshot.sampleTimes || [];timeLabels:io.snapshot.sampleLabels || [];tokens:io.tokens;linkedCursor:io.linkedCursor;readingLabel:'Disk active time';unit:'%';ceiling:100;plotStyle:'steps';showAxis:true;showTimeAxis:true;axisWidth:32;profileWidth:0;fillArea:true;cursor:io.snapshot.held || io.snapshot.replaying ? io.snapshot.position:-1
                    MouseArea { id:busyHover;objectName:'diskBusyInspect';anchors.fill:parent;hoverEnabled:true;cursorShape:Qt.PointingHandCursor;onPositionChanged:function(mouse){diskBusy.publishHover(mouse.x)};onExited:diskBusy.releaseHover();onClicked:function(mouse){var i=diskBusy.nearestIndex(mouse.x);if(i>=0)monitor.inspect(i)};ChartTooltip { tokens:io.tokens;visible:busyHover.containsMouse && diskBusy.trackingCursor>=0;text:diskBusy.hoverReading() } }
                }
                Copy { text:'MOUNTED FILESYSTEM / CAPACITY';font.pixelSize:8;color:io.tokens.muted }
                DevicePicker { id:volumePicker;objectName:'volumeDevicePicker';model:io.volumes;currentIndex:io.volumeIndex;onActivated:function(index){io.volumeId=io.volumes[index].id};Accessible.name:'Mounted filesystem';displayText:currentIndex<0 ? 'Filesystem unavailable':currentText+(io.volume.id ? '':' · unavailable at this moment') }
                Copy { text:'FREE '+io.capacity(io.volume.free)+' / '+io.capacity(io.volume.total)+' · '+io.pct(io.volume.freePercent);Layout.fillWidth:true }
                InstrumentRange { objectName:'atlasFilesystemRange';Layout.fillWidth:true;Layout.preferredHeight:12;compact:true;tokens:io.tokens;reading:io.volume.freePercent;statistics:({minimum:null,maximum:null,mean:null});maximum:100;unit:'% FREE' }
                Copy { text:'Device '+(io.volume.device || '—')+' · mount '+(io.volume.mount || '—');font.pixelSize:8;color:io.tokens.muted;Layout.fillWidth:true }
            }
        }
        Face {
            objectName:'networkIoPanel';Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredHeight:netContent.implicitHeight+24;Layout.alignment:Qt.AlignTop
            ColumnLayout {
                id:netContent;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;spacing:8
                RowLayout { Layout.fillWidth:true
                    Copy { text:'05 / NETWORK INSTRUMENTS';color:io.tokens.accent;Layout.fillWidth:true;font.letterSpacing:1 }
                    Help { id:networkHelp;objectName:'atlasNetworkGuide';Accessible.name:'Explain network instruments';onClicked:io.explain('Network instruments','Receive and send are separate measured rates on a shared zero-based scale. Cyan is receive; magenta is send. B/s, KiB/s and MiB/s are bytes per second; the Mb/s link figure is bits per second. Scale is based on retained measurements, not guaranteed link capacity. The strip marks the retained range and mean, with an eased current-reading marker. Complete 5/15-sample means and frequency profiles summarize measured history; they are not forecasts. Link UP means enabled, not verified internet access. Virtual interfaces and loopback can overlap other traffic. Hover compares timestamps; click to Hold. Missing rates are gaps, and a measured zero remains zero.') }
                }
                DevicePicker { id:networkPicker;objectName:'networkDevicePicker';model:io.interfaces;currentIndex:io.netIndex;onActivated:function(index){io.netId=io.interfaces[index].id};Accessible.name:'Network interface';displayText:currentIndex<0 ? 'Interface unavailable':currentText+(io.net.id ? '':' · unavailable at this moment') }
                RowLayout { Layout.fillWidth:true;spacing:6
                    TransferChannel { id:netReceiveChannel;Layout.fillWidth:true;Layout.preferredWidth:1;Layout.preferredHeight:io.compact ? 252:274;title:'01 / RECEIVE';traceName:'networkIoHistory';tokens:io.tokens;snapshot:io.snapshot;linkedCursor:io.linkedCursor;values:io.series(io.netId,'rxRate',io.netDivisor);reading:io.scaled(io.net.rxRate,io.netDivisor);readout:io.rate(io.net.rxRate);unit:io.rateUnit(io.netDivisor);ceiling:io.networkCeiling }
                    TransferChannel { id:netSendChannel;Layout.fillWidth:true;Layout.preferredWidth:1;Layout.preferredHeight:io.compact ? 252:274;title:'02 / SEND';traceName:'atlasNetworkSendHistory';tokens:io.tokens;snapshot:io.snapshot;linkedCursor:io.linkedCursor;tint:io.tokens.secondary;values:io.series(io.netId,'txRate',io.netDivisor);reading:io.scaled(io.net.txRate,io.netDivisor);readout:io.rate(io.net.txRate);unit:io.rateUnit(io.netDivisor);ceiling:io.networkCeiling }
                }
                RowLayout { Layout.fillWidth:true
                    Rectangle { width:5;height:5;color:io.net.isUp===true ? io.tokens.accent:io.tokens.muted }
                    Copy { objectName:'atlasNetworkLinkState';text:io.net.isUp===true ? 'LINK / UP':io.net.isUp===false ? 'LINK / DOWN':'LINK / UNKNOWN';Layout.fillWidth:true }
                    Copy { text:typeof io.net.speed==='number' && io.net.speed>0 ? io.net.speed+' Mb/s':'SPEED N/A';color:io.tokens.muted }
                }
                Copy { text:'RECENT SAMPLES / '+io.rateUnit(io.netDivisor)+' / CLICK TO HOLD';font.pixelSize:8;color:io.tokens.muted;Layout.fillWidth:true }
                SampleLedger { objectName:'atlasNetworkRecent';Layout.fillWidth:true;Layout.preferredHeight:112;trace:netReceiveChannel.trace;secondary:netSendChannel.trace.values;tokens:io.tokens;primaryLabel:'RECEIVE';secondaryLabel:'SEND';fontSize:10;readingDecimals:io.netDivisor===1048576 ? 6:io.netDivisor===1024 ? 3:2 }
                Copy { text:'INTERFACE '+(io.net.label || '—')+' · MTU '+(typeof io.net.mtu==='number' ? io.net.mtu:'—');Layout.fillWidth:true;font.pixelSize:8;color:io.tokens.muted }
                Copy { text:'UP describes the interface, not internet reachability. Link Mb/s is bits/s; transfer scales use bytes/s.';font.pixelSize:9;color:io.tokens.muted;Layout.fillWidth:true }
                Copy { text:io.snapshot.held || io.snapshot.replaying ? 'HISTORICAL SNAPSHOT / IDENTITY-ALIGNED DEVICES':'LIVE / IDENTITY-ALIGNED DEVICES';font.pixelSize:8;color:io.tokens.accent;Layout.fillWidth:true }
            }
        }
    }
}
