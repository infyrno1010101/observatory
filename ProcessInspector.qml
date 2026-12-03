import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import 'themes/modern' as Charts

Drawer {
    id:panel
    property var colors:monitor.activeTheme.colors
    property var data:visible ? monitor.investigationState : ({pins:[], pinCount:0, details:{}, children:[], row:{}, parent:{}, process:false, pinned:false, live:false})
    property var snapshot:visible ? monitor.uiState : ({})
    property var displayRow:data.process ? (data.live ? data.row : snapshot.selectedRecord || {}) : ({})
    property var history:data.process && snapshot.selectedHistory ? snapshot.selectedHistory : ({cpu:[],memory:[],retained:0,total:0})
    function reading(value,suffix){return typeof value==='number' ? value.toFixed(1)+suffix:'—'}
    function memoryCeiling(){var peak=1;for(var i=0;i<history.memory.length;i++)if(typeof history.memory[i]==='number')peak=Math.max(peak,history.memory[i]);return peak*1.15}
    edge:Qt.RightEdge;width:Math.min(740,parent.width);height:parent.height
    background:Rectangle { color:panel.colors.surface;border.color:panel.colors.line }
    component Copy:Label { textFormat:Text.PlainText;color:panel.colors.text;wrapMode:Text.WordWrap }
    component Key:Button {
        id:b;padding:10
        contentItem:Text { textFormat:Text.PlainText;text:b.text;color:panel.colors.text;font.pixelSize:12;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter }
        background:Rectangle { color:b.hovered ? panel.colors.raised:panel.colors.background;border.color:b.activeFocus ? panel.colors.accent:panel.colors.line;radius:5 }
    }
    component Metric:Rectangle {
        id:metric
        property string heading:''
        property string value:''
        property string detail:''
        Layout.fillWidth:true;implicitHeight:94;color:panel.colors.background;radius:6;border.color:panel.colors.line
        Column { x:12;y:12;width:parent.width-24;spacing:7
            Copy { width:parent.width;text:metric.heading;font.pixelSize:10;color:panel.colors.muted }
            Copy { width:parent.width;text:metric.value;font.pixelSize:23;font.family:'monospace' }
            Copy { width:parent.width;text:metric.detail;font.pixelSize:9;color:panel.colors.muted }
        }
    }
    ColumnLayout { anchors.fill:parent;anchors.margins:24;spacing:16
        RowLayout { Layout.fillWidth:true
            Copy { text:'Process investigation';font.pixelSize:24;Layout.fillWidth:true }
            Key { text:'Close';onClicked:panel.close() }
        }
        ScrollView { id:scroll;Layout.fillWidth:true;Layout.fillHeight:true;contentWidth:availableWidth;clip:true
            ColumnLayout { width:scroll.availableWidth;spacing:14
                Copy { text:panel.displayRow.name || (panel.data.process && panel.snapshot.selection ? panel.snapshot.selection.name:'Select an individual process');font.pixelSize:22;Layout.fillWidth:true }
                Copy { Layout.fillWidth:true;text:!panel.data.live ? 'Live process details are paused while viewing Hold or a recording. The charts and readouts below show the selected historical snapshot; executable details remain live-only.':!panel.data.row.pid ? 'This process is not present in the latest accessible scan. It may have exited or become inaccessible.':'PID '+panel.data.row.pid+' · '+panel.data.row.user+' · uptime '+Math.floor(panel.data.uptime/3600)+'h '+Math.floor(panel.data.uptime%3600/60)+'m '+panel.data.uptime%60+'s' }
                Copy { Layout.fillWidth:true;visible:panel.data.collectionError!=='';text:'Live scan error: '+panel.data.collectionError+' · last successful scan retained.' }
                RowLayout {
                    Key { objectName:'detailsPin';text:panel.data.pinned ? 'Unpin history':'Pin history';enabled:panel.data.process && (panel.data.pinned || !!panel.data.row.pid);onClicked:monitor.toggleProcessPin() }
                    Copy { text:panel.data.pinCount+' / 8 pins';font.pixelSize:11 }
                }
                Copy { Layout.fillWidth:true;font.pixelSize:12;text:'Pinning retains this process in future snapshots even outside the busiest list. Pins are session-only; gaps before pinning or after a process disappears remain unknown.' }
                RowLayout { Layout.fillWidth:true;spacing:8
                    Metric { objectName:'processCpuMetric';heading:'CPU / MACHINE CAPACITY';value:panel.reading(panel.displayRow.cpu,'%');detail:panel.data.live ? panel.reading(panel.data.cpuOneCore,'%')+' · one logical CPU scale':'Historical snapshot' }
                    Metric { objectName:'processRamMetric';heading:'RESIDENT MEMORY';value:panel.reading(panel.displayRow.memory,' MiB');detail:'RSS · includes shared pages' }
                    Metric { objectName:'processGpuMetric';heading:'GPU PROCESS MEMORY';value:panel.reading(panel.displayRow.gpuMemory,' MiB');detail:'Across reported GPUs · unknown stays —' }
                }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'Process history';font.bold:true;Layout.fillWidth:true }
                    Copy { text:panel.history.retained+' / '+panel.history.total+' retained samples';font.pixelSize:11 }
                }
                Copy { text:'CPU · % of machine capacity';font.pixelSize:11 }
                Charts.SignalTrace {
                    id:cpuTrace;objectName:'processCpuHistory';Layout.fillWidth:true;Layout.preferredHeight:110
                    values:panel.history.cpu;times:panel.snapshot.sampleTimes || [];tokens:panel.colors;showAxis:true;axisWidth:48;unit:'%';fillArea:true
                    cursor:panel.snapshot.held || panel.snapshot.replaying ? panel.snapshot.position:-1
                    MouseArea { anchors.fill:parent;onClicked:function(mouse){var index=cpuTrace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)} }
                }
                Copy { text:'RSS · MiB · scale 0–'+Math.round(panel.memoryCeiling());font.pixelSize:11 }
                Charts.SignalTrace {
                    id:ramTrace;objectName:'processRamHistory';Layout.fillWidth:true;Layout.preferredHeight:110
                    values:panel.history.memory;times:panel.snapshot.sampleTimes || [];tokens:panel.colors;showAxis:true;axisWidth:48;tint:panel.colors.secondary;ceiling:panel.memoryCeiling()
                    cursor:panel.snapshot.held || panel.snapshot.replaying ? panel.snapshot.position:-1
                    MouseArea { anchors.fill:parent;onClicked:function(mouse){var index=ramTrace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)} }
                }
                RowLayout { Layout.fillWidth:true
                    Key { text:'← Previous';enabled:panel.history.total>0 && panel.snapshot.position>0;onClicked:monitor.step(-1) }
                    Key { text:'Next →';enabled:panel.history.total>0 && panel.snapshot.position<panel.history.total-1;onClicked:monitor.step(1) }
                    Item { Layout.fillWidth:true }
                    Key { objectName:'processHistoryMode';text:panel.snapshot.replaying ? 'Return live':panel.snapshot.held ? 'Resume live':'Hold';visible:!panel.snapshot.replaying || panel.snapshot.liveAvailable;enabled:panel.history.total>0;onClicked:{if(panel.snapshot.replaying)monitor.goLive();else monitor.toggleHold()} }
                }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Click a chart to inspect that moment. Gaps mean the process was not retained, not zero activity. Pin it to retain future samples outside the busiest list.' }
                Copy { text:'Status & threads';font.bold:true }
                Copy { Layout.fillWidth:true;text:(panel.data.details.status || 'Waiting / unavailable')+' · threads '+(panel.data.details.threads===undefined ? '—':panel.data.details.threads)+' · details sampled '+(panel.data.details.collected || '—') }
                Copy { text:'Executable';font.bold:true }
                TextArea { Layout.fillWidth:true;textFormat:TextEdit.PlainText;readOnly:true;selectByMouse:true;selectionColor:panel.colors.accent;selectedTextColor:panel.colors.background;wrapMode:TextEdit.WrapAnywhere;text:panel.data.details.exe || 'Unavailable';color:panel.colors.text;background:Rectangle { color:panel.colors.background;radius:5 } Accessible.name:'Executable path' }
                Copy { text:'Command line';font.bold:true }
                TextArea { Layout.fillWidth:true;textFormat:TextEdit.PlainText;readOnly:true;selectByMouse:true;selectionColor:panel.colors.accent;selectedTextColor:panel.colors.background;wrapMode:TextEdit.WrapAnywhere;text:panel.data.details.cmdline || 'Unavailable';color:panel.colors.text;background:Rectangle { color:panel.colors.background;radius:5 } Accessible.name:'Process command line' }
                Copy { visible:!!panel.data.details.cmdlineTruncated;text:'Command line truncated at 32 KiB.';Layout.fillWidth:true;font.pixelSize:11 }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Details are read on demand, refreshed about every five seconds, and are not included in recordings. Paths and command lines may be unavailable due to permissions.' }
                Copy { Layout.fillWidth:true;visible:!!panel.data.details.error;text:panel.data.details.error || '' }
                Copy { Layout.fillWidth:true;visible:!!panel.data.details.errors && panel.data.details.errors.length>0;text:panel.data.details.errors ? panel.data.details.errors.join(' · '):'' }
                Copy { text:'Parent process';font.bold:true }
                Key { text:panel.data.parent.name ? panel.data.parent.name+' · PID '+panel.data.parent.pid:'Not in accessible scan';enabled:!!panel.data.parent.pid;onClicked:monitor.select(panel.data.parent.pid,panel.data.parent.started,'process') }
                Copy { text:'Direct children · '+panel.data.children.length+' shown (up to 200)';font.bold:true }
                Repeater { model:panel.data.children
                    Key { required property var modelData;Layout.fillWidth:true;text:modelData.name+' · PID '+modelData.pid;onClicked:monitor.select(modelData.pid,modelData.started,'process') }
                }
                Copy { text:'Live-session pins';font.bold:true }
                Repeater { model:panel.data.pins
                    RowLayout {
                        required property var modelData;Layout.fillWidth:true
                        Key { Layout.fillWidth:true;text:modelData.name+' · PID '+modelData.pid+(modelData.alive ? '':' · missing');onClicked:monitor.selectLiveProcess(modelData.pid,modelData.started) }
                        Key { text:'Unpin';onClicked:monitor.unpinProcess(modelData.pid,modelData.started) }
                    }
                }
                Copy { text:'Reading CPU and memory';font.bold:true }
                Copy { Layout.fillWidth:true;font.pixelSize:12;text:'Dashboard CPU is a share of the whole machine: one busy logical CPU on a 20-thread machine is about 5%. Process-specific CPU alerts use 100% per logical CPU. RSS is resident physical memory in MiB; shared pages may appear in more than one process. GPU process memory totals reported allocations across GPUs; it is not per-process GPU utilization.' }
            }
        }
    }
}
