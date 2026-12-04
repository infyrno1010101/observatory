import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import '../modern' as Modern

Item {
    id:deck
    required property var host
    readonly property string layoutIdentity:'receiver-console'
    property var s:monitor.uiState
    property var colors:s.theme.colors
    property var glassTokens:({line:'#35452f',muted:'#9ead85',accent:'#d2df9f',secondary:'#e2ad77'})
    property bool compact:host.compact
    property bool narrow:width<1180
    property int viewMode:host.viewMode
    property int sortMode:host.sortMode
    property var selected:s.selection || null
    property var selectedNow:s.selectedRecord || null
    property int gap:compact ? 12:18
    onViewModeChanged:monitor.setView(viewMode)
    onSortModeChanged:monitor.setSort(sortMode)
    function networkRate(value){if(typeof value!=='number')return '—';if(value<1/1024)return (value*1048576).toFixed(0)+' B/s';if(value<1)return (value*1024).toFixed(1)+' KiB/s';return value.toFixed(2)+' MiB/s'}
    function value(v,unit){return typeof v==='number' ? v+unit:'—'}
    function ceiling(values){var m=1;for(var i=0;i<values.length;i++)if(typeof values[i]==='number')m=Math.max(m,values[i]);return m*1.15}
    function choose(row){monitor.select(row.pid,row.started,viewMode===1 ? 'family':'process')}
    function reveal(panel){var y=panel.mapToItem(content,0,0).y;page.contentItem.contentY=Math.max(0,Math.min(y,page.contentItem.contentHeight-page.contentItem.height))}
    function scrollToWorkloads(){reveal(workloadPanel)}
    function scrollToInspector(){reveal(inspectorPanel)}
    function scrollToChart(){reveal(timelinePanel)}
    function scrollToTop(){page.contentItem.contentY=0}
    Shortcut { sequence:'Space';enabled:!host.settingsOpen && !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy && !(host.activeFocusItem && host.activeFocusItem.receiverButton===true);onActivated:monitor.toggleHold() }
    Shortcut { sequence:'Left';enabled:!host.settingsOpen && !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy && !tuningDial.activeFocus;onActivated:monitor.step(-1) }
    Shortcut { sequence:'Right';enabled:!host.settingsOpen && !filter.activeFocus && !themePicker.activeFocus && !viewPicker.activeFocus && !sortPicker.activeFocus && !ioPanels.keyboardBusy && !tuningDial.activeFocus;onActivated:monitor.step(1) }
    Shortcut { enabled:!host.settingsOpen; sequence:'Ctrl+F';onActivated:{host.viewMode=0;filter.forceActiveFocus()} }
    Shortcut { enabled:!host.settingsOpen; sequence:'Ctrl+S';onActivated:monitor.saveWindow() }
    Shortcut { enabled:!host.settingsOpen; sequence:'Ctrl+D';onActivated:host.compact=!host.compact }
    component Small:Text { textFormat:Text.PlainText;color:deck.colors.muted;font.family:'sans-serif';font.pixelSize:11;font.letterSpacing:.5 }
    component Readout:Text { textFormat:Text.PlainText;color:deck.colors.text;font.family:'monospace';font.pixelSize:14 }
    component Switch:VintageButton {
        motionEnabled:(host.motionEnabled && !monitor.freshness.stale)
        leftPadding:checkable ? 18:12;rightPadding:12
        topPadding:deck.compact ? 8:10;bottomPadding:deck.compact ? 10:12
    }
    component Selector:ComboBox {
        id:control;font.family:'monospace';font.pixelSize:12;padding:9;rightPadding:25
        contentItem:Text { text:control.displayText;color:'#d9dfb3';font:control.font;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter }
        indicator:Text { x:control.width-18;anchors.verticalCenter:parent.verticalCenter;text:'⌄';color:deck.colors.accent }
        background:Rectangle { color:'#172219';radius:3;border.width:2;border.color:control.activeFocus ? '#a97438':'#6d7b66';Rectangle { x:2;y:2;width:parent.width-4;height:2;color:'#0b140c' } }
        palette.button:deck.colors.surface;palette.buttonText:deck.colors.text;palette.text:deck.colors.text;palette.base:deck.colors.surface;palette.highlight:deck.colors.raised;palette.highlightedText:deck.colors.accent
    }
    component Plate:Item {
        Rectangle { anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;height:1;color:'#96a08f';opacity:.65 }
        Rectangle { anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.bottomMargin:-1;height:1;color:'#eef0e5';opacity:.6 }
    }
    component Meter:Instrument {
        Layout.fillWidth:true;Layout.preferredHeight:deck.compact ? 140:166
        tokens:deck.colors;dense:deck.compact;motionEnabled:(host.motionEnabled && !monitor.freshness.stale);tint:deck.colors.accent
    }
    Rectangle { anchors.fill:parent;color:'#282e25' }
    MetalSurface { anchors.fill:parent;anchors.leftMargin:24;anchors.rightMargin:24 }
    WoodSide { anchors.left:parent.left;width:24;height:parent.height }
    WoodSide { anchors.right:parent.right;width:24;height:parent.height }
    ScrollView {
        id:page;anchors.fill:parent;anchors.leftMargin:24;anchors.rightMargin:24;contentWidth:availableWidth;clip:true;ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
        ColumnLayout {
            id:content;width:page.availableWidth;spacing:deck.gap
            Item { Layout.preferredHeight:4 }
            Plate {
                Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;Layout.preferredHeight:deck.narrow ? 120:86
                GridLayout { anchors.fill:parent;anchors.margins:16;columns:deck.narrow ? 1:2;rowSpacing:10
                    ColumnLayout { Layout.fillWidth:true;spacing:3
                        Readout { text:'Observatory';font.family:'serif';font.italic:true;font.weight:Font.DemiBold;font.pixelSize:32;font.letterSpacing:.5 }
                        Small { text:'R–26  /  OBSERVATORY v'+monitor.appVersion+'  /  '+(s.replaying ? 'RECORDED SIGNAL':s.held ? 'MEMORY HOLD':'LIVE MONITOR')+' / '+(s.host || '') }
                    }
                    RowLayout { Layout.fillWidth:true;spacing:8
                        Item { Layout.fillWidth:true }
                        Switch { text:'COMPACT';checkable:true;checked:host.compact;onClicked:host.compact=!host.compact;Accessible.name:'Toggle display density' }
                        Selector { id:themePicker;objectName:'themePicker';model:monitor.themeChoices;textRole:'name';valueRole:'id';currentIndex:monitor.themeIndex;onActivated:monitor.setTheme(currentValue);Accessible.name:'Instrument theme' }
                        Switch { objectName:'receiverHoldSwitch';text:s.replaying ? 'PAUSE':'HOLD';checkable:true;checked:s.held;onClicked:monitor.toggleHold() }
                    }
                }
            }
            Plate {
                id:timelinePanel
                Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;Layout.preferredHeight:250
                ColumnLayout { anchors.fill:parent;anchors.margins:16;spacing:8
                    RowLayout { Layout.fillWidth:true
                        Small { text:'SIGNAL MEMORY  /  TIME TUNING';font.letterSpacing:2 }
                        Item { Layout.fillWidth:true }
                        Switch { text:'SAVE';onClicked:monitor.saveWindow();enabled:(s.samples || 0)>0 }
                        Switch { text:'REPLAY';onClicked:monitor.replayLatest() }
                        Switch { text:'LIVE';visible:s.replaying && s.liveAvailable;onClicked:monitor.goLive() }
                    }
                    RowLayout { Layout.fillWidth:true;Layout.fillHeight:true;spacing:18
                        ColumnLayout { Layout.fillWidth:true;Layout.fillHeight:true;spacing:6
                            Item { Layout.fillWidth:true;Layout.fillHeight:true
                                Rectangle { anchors.fill:parent;color:'#101b16';radius:3;border.width:3;border.color:'#61715c' }
                                TunerScale { x:0;y:3;width:parent.width;height:39;times:s.sampleTimes || [];samplePosition:s.position || 0 }
                                Modern.SignalTrace { id:overviewTrace;objectName:'overviewTrace';anchors.fill:parent;anchors.margins:4;anchors.topMargin:43;values:s.cpuHistory || [];times:s.sampleTimes || [];tokens:deck.glassTokens;axisWidth:40;showAxis:true;unit:'%';cursor:s.held || s.replaying ? s.position:-1 }
                                Modern.SignalTrace { anchors.fill:parent;anchors.margins:4;anchors.topMargin:43;values:s.gpuHistory || [];times:s.sampleTimes || [];tokens:deck.glassTokens;axisWidth:40;drawGrid:false;tint:deck.glassTokens.secondary }
                                MouseArea { anchors.fill:overviewTrace;onClicked:function(mouse){var index=overviewTrace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)}
                                    onPositionChanged:function(mouse){if(pressed){var index=overviewTrace.nearestIndex(mouse.x);if(index>=0)monitor.inspect(index)}} }
                                Rectangle { anchors.fill:parent;anchors.margins:3;color:'transparent';border.width:5;border.color:'#50070e09';radius:2 }
                                Rectangle { x:4;y:4;width:parent.width-8;height:1;color:'#a4b29a';opacity:.35 }
                                Rectangle { x:parent.width*.72;y:4;width:parent.width*.08;height:parent.height-8;rotation:16;color:'#c5d5c0';opacity:.025 }
                                Rectangle { x:3;y:3;width:parent.width-6;height:parent.height*.25;gradient:Gradient { GradientStop { position:0;color:'#0cffffff' } GradientStop { position:1;color:'#00ffffff' } } }
                            }
                            RowLayout { Layout.fillWidth:true;Small { text:s.historyStart || '' } Item { Layout.fillWidth:true } Small { text:(s.replaying ? 'RECORDED':s.held ? 'PINNED':(monitor.freshness.stale ? 'STALE':'LIVE'))+' / '+(s.time || 'waiting') } Item { Layout.fillWidth:true } Small { text:s.historyEnd || '' } }
                            Slider { id:tuner;Layout.fillWidth:true;from:0;to:Math.max(1,(s.samples || 1)-1);value:s.position || 0;stepSize:1;enabled:(s.samples || 0)>1;onMoved:monitor.inspect(Math.round(value));Accessible.name:'Tune historical sample'
                                background:Rectangle { x:tuner.leftPadding;y:tuner.topPadding+tuner.availableHeight/2-2;width:tuner.availableWidth;height:4;color:'#61705b';Rectangle { width:tuner.visualPosition*parent.width;height:4;color:'#aa7240' } }
                                handle:Rectangle { x:tuner.leftPadding+tuner.visualPosition*(tuner.availableWidth-width);y:tuner.topPadding+tuner.availableHeight/2-height/2;width:10;height:18;radius:2;color:'#d6dfcc';border.color:'#7c8b72';Rectangle { anchors.centerIn:parent;width:2;height:12;color:'#9c4c2d' } }
                            }
                        }
                        ColumnLayout { Layout.preferredWidth:144;spacing:1
                            TuningDial { id:tuningDial;objectName:'tuningDial';Layout.alignment:Qt.AlignHCenter;Layout.preferredWidth:128;Layout.preferredHeight:128;from:0;to:Math.max(1,(s.samples || 1)-1);value:s.position || 0;motionEnabled:(host.motionEnabled && !monitor.freshness.stale);enabled:(s.samples || 0)>1;onEngaged:monitor.inspect(Math.round(value));onMoved:function(targetValue){monitor.inspect(Math.round(targetValue))} }
                            Small { Layout.alignment:Qt.AlignHCenter;text:'TIME TUNING';font.letterSpacing:1.5 }
                            Small { Layout.alignment:Qt.AlignHCenter;text:((s.position || 0)+1)+' / '+(s.samples || 0) }
                        }
                    }
                }
            }
            GridLayout {
                Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;columns:deck.narrow ? 1:2;columnSpacing:deck.gap;rowSpacing:deck.gap
                Plate {
                    Layout.row:0;Layout.column:deck.narrow ? 0:1;Layout.fillWidth:true;Layout.preferredWidth:480;Layout.maximumWidth:deck.narrow ? Infinity:520;Layout.preferredHeight:deck.compact ? 364:418
                    ColumnLayout { anchors.fill:parent;anchors.margins:14;spacing:8
                        RowLayout { Layout.fillWidth:true
                            Small { text:'LEVEL METERS';font.letterSpacing:2 }
                            Item { Layout.fillWidth:true }
                            VintageToggle { objectName:'needleMotionSwitch';motionEnabled:(host.motionEnabled && !monitor.freshness.stale);text:'DAMPING';checkable:true;checked:host.motionEnabled;onClicked:host.motionEnabled=!host.motionEnabled;Accessible.name:'Toggle needle motion' }
                            Rectangle { width:9;height:9;radius:4.5;color:s.held ? '#b87b24':'#88a762';border.width:2;border.color:'#56634c';Rectangle { x:2;y:1;width:3;height:2;radius:1;color:'#e6efcb';opacity:.7 } }
                            Small { text:s.replaying ? 'TAPE':s.held ? 'HOLD':'ON AIR' }
                        }
                        GridLayout { Layout.fillWidth:true;columns:2;columnSpacing:10;rowSpacing:10
                            Meter { Layout.preferredHeight:deck.compact ? 160:188;heading:'CPU / CAPACITY';value:deck.value(s.cpu,'%');detail:(s.cores || []).length+' logical processors';amount:s.cpu || 0 }
                            Meter { Layout.preferredHeight:deck.compact ? 160:188;heading:'GPU / COMPUTE';value:deck.value(s.gpu ? s.gpu.util:null,'%');detail:s.gpu ? (s.gpu.available ? s.gpu.name:s.gpu.reason):'Waiting for GPU';amount:s.gpu && s.gpu.util || 0 }
                            MemoryDisplay { Layout.fillWidth:true;Layout.preferredHeight:76;label:'SYSTEM MEMORY';reading:deck.value(s.memoryUsed,' GiB');detail:'of '+(s.memoryTotal || '—');amount:s.memory || 0 }
                            MemoryDisplay { Layout.fillWidth:true;Layout.preferredHeight:76;label:'VIDEO MEMORY';reading:deck.value(s.gpu ? s.gpu.used:null,' GiB');detail:s.gpu && s.gpu.total ? 'of '+s.gpu.total:'Unavailable';amount:s.gpu && s.gpu.total ? s.gpu.used/s.gpu.total*100:0 }
                        }
                        Item { Layout.fillHeight:true }
                        Small { text:'GPU TEMP '+monitor.formatTemperature(s.gpu ? s.gpu.temperature:null,s.temperatureUnit)+'  GPU POWER '+deck.value(s.gpu ? s.gpu.power:null,' W')+'  GPU FAN '+deck.value(s.gpu ? s.gpu.fan:null,'%');Layout.fillWidth:true;wrapMode:Text.Wrap }
                    }
                }
                Plate {
                    id:workloadPanel;objectName:'workloadPanel';Layout.row:deck.narrow ? 1:0;Layout.column:0;Layout.fillWidth:true;Layout.preferredHeight:deck.compact ? 364:418
                    ColumnLayout { anchors.fill:parent;anchors.margins:14;spacing:12
                        Small { text:'WORKLOAD MIXER';font.letterSpacing:2 }
                        GridLayout { Layout.fillWidth:true;columns:2;columnSpacing:8;rowSpacing:8
                            VintageSelector { id:viewPicker;objectName:'viewPicker';motionEnabled:(host.motionEnabled && !monitor.freshness.stale);label:'FUNCTION';model:['Processes','Families','GPU processes','Family members'];currentIndex:deck.viewMode;onActivated:function(index){host.viewMode=index;monitor.clearSelection();filter.text=''}
                                Accessible.name:'Workload view'
                            }
                            VintageSelector { id:sortPicker;objectName:'sortPicker';motionEnabled:(host.motionEnabled && !monitor.freshness.stale);label:'PRIORITY';Layout.fillWidth:true;model:['CPU ↓','Memory ↓','GPU memory ↓'];currentIndex:deck.sortMode;onActivated:function(index){host.sortMode=index}
                                Accessible.name:'Process sort' }
                            TextField { id:filter;objectName:'processFilter';Layout.columnSpan:2;Layout.fillWidth:true;text:host.filterText;onTextChanged:{host.filterText=text;monitor.setFilter(text)}
                                placeholderText:'Name or PID / Ctrl+F';placeholderTextColor:'#839775';color:'#d4dfb7';font.family:'monospace';font.pixelSize:12;background:Rectangle { color:'#172219';radius:3;border.width:2;border.color:filter.activeFocus ? '#a97438':'#6d7b66' } }
                        }
                        RowLayout { Layout.fillWidth:true
                            Small { text:deck.viewMode===1 ? 'FAMILY / ROOT':'PROCESS / PID';Layout.fillWidth:true }
                            Small { text:'CPU %';Layout.preferredWidth:56 }
                            Small { text:'RSS MiB';Layout.preferredWidth:68 }
                            Small { text:'GPU MiB';Layout.preferredWidth:68 }
                        }
                        ListView { id:processList;objectName:'processList';Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:3;model:monitor.rowsModel;ScrollBar.vertical:ScrollBar {}
                            Rectangle { z:-1;anchors.fill:parent;color:'#17231a';radius:3;border.width:2;border.color:'#6a7863';Rectangle { x:2;y:2;width:parent.width-4;height:2;color:'#08130a' } }
                            delegate:ItemDelegate { id:row;required property var record;required property int index;objectName:'processRow'+index;width:ListView.view.width;height:deck.compact ? 32:40
                                onClicked:deck.choose(record)
                                Accessible.name:record.name+', CPU '+(typeof record.cpu==='number' ? record.cpu+' percent of machine capacity':'unavailable until a counter baseline exists')
                                background:Rectangle { radius:2;color:deck.selected && deck.selected.pid===row.record.pid && deck.selected.started===row.record.started ? '#34472d':row.hovered ? '#293c26':'transparent';border.width:row.activeFocus ? 1:0;border.color:deck.colors.accent }
                                contentItem:RowLayout { spacing:6
                                    Readout { color:'#d0ddb3';text:row.record.name+(deck.viewMode===1 ? ' · '+row.record.count:'');Layout.fillWidth:true;elide:Text.ElideRight;font.pixelSize:12 }
                                    Small { color:'#99ad82';text:row.record.pid;Layout.preferredWidth:48 }
                                    Readout { text:(typeof row.record.cpu==='number' ? row.record.cpu.toFixed(1)+'%':'—');color:'#ded496';Layout.preferredWidth:56;font.pixelSize:12 }
                                    Small { color:'#b9cc9c';text:row.record.memory.toFixed(1);Layout.preferredWidth:68 }
                                    Small { color:'#d9b17d';text:deck.value(row.record.gpuMemory,'');Layout.preferredWidth:68 }
                                }
                            }
                            Small { anchors.centerIn:parent;visible:processList.count===0;color:'#b5c597';text:'No retained rows for this view' }
                        }
                        Small { text:deck.viewMode===0 && host.filterText.length>0 && !s.held && !s.replaying ? 'ALL '+(s.processCount || 0)+' ACCESSIBLE LIVE PROCESSES / UP TO 500 MATCHES':deck.viewMode===1 ? 'ANCESTRY HEURISTIC / TOP 100 CPU FAMILIES':'RETAINED ROWS / MISSING VALUES STAY UNKNOWN';font.pixelSize:10 }
                    }
                }
            }
            Plate {
                id:inspectorPanel;objectName:'inspectorPanel';Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;Layout.preferredHeight:deck.narrow ? 390:deck.compact ? 220:230
                GridLayout { anchors.fill:parent;anchors.margins:16;columns:deck.narrow ? 1:2;columnSpacing:24;rowSpacing:16
                    ColumnLayout { Layout.fillWidth:true;Layout.preferredWidth:460;spacing:10
                        Small { text:'SELECTED CHANNEL';font.letterSpacing:2 }
                        Readout { text:deck.selected ? deck.selected.name:'Select a workload';font.pixelSize:20;Layout.fillWidth:true;elide:Text.ElideRight }
                        Small { Layout.fillWidth:true;wrapMode:Text.Wrap;text:deck.selectedNow ? 'PID '+deck.selectedNow.pid+' / '+deck.selectedNow.user+'\nCPU '+deck.selectedNow.cpu+'% / RSS '+deck.selectedNow.memory+' MiB / GPU '+deck.value(deck.selectedNow.gpuMemory,' MiB')+(deck.selected && deck.selected.kind==='family' ? '\n'+deck.selectedNow.count+' processes / ancestry heuristic\nRSS includes shared pages / '+deck.selectedNow.gpuKnown+' GPU-reported members':'\n'+(s.gpu ? s.gpu.processSource:'GPU data unavailable')):deck.selected ? 'Not retained at this moment.':'Selection and replay remain shared across themes.' }
                        RowLayout { Switch { text:'DETAILS';visible:deck.selected && deck.selected.kind==='process';onClicked:host.openProcessDetails() } Switch { text:monitor.investigationState.pinned ? 'UNPIN':'PIN';visible:deck.selected && deck.selected.kind==='process';onClicked:monitor.toggleProcessPin() } Switch { text:'CLEAR';visible:!!deck.selected;onClicked:monitor.clearSelection() } Switch { objectName:'inspectMembers';text:'INSPECT MEMBERS →';visible:deck.selected && deck.selected.kind==='family' && !!deck.selectedNow;onClicked:{var selectedRow=deck.selectedNow;if(!selectedRow)return;monitor.focusFamily(selectedRow.pid,selectedRow.started);host.viewMode=3;monitor.clearSelection();filter.text=''} } }
                        Item { Layout.fillHeight:true }
                    }
                    ColumnLayout { Layout.fillWidth:true;Layout.fillHeight:true;spacing:6
                        Small { text:'CPU / %     '+(s.selectedHistory ? s.selectedHistory.retained:0)+'/'+(s.samples || 0)+' samples' }
                        Modern.SignalTrace { Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:45;values:s.selectedHistory ? s.selectedHistory.cpu:[];times:s.sampleTimes || [];tokens:deck.glassTokens;axisWidth:40;showAxis:true;unit:'%';cursor:s.held || s.replaying ? s.position:-1;Rectangle { z:-1;anchors.fill:parent;color:'#142018';radius:3;border.color:'#6c7a64' } }
                        Small { text:'RSS / MiB / 0–'+Math.round(deck.ceiling(s.selectedHistory ? s.selectedHistory.memory:[]))+' / gaps = not retained' }
                        Modern.SignalTrace { Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:45;values:s.selectedHistory ? s.selectedHistory.memory:[];times:s.sampleTimes || [];tokens:deck.glassTokens;axisWidth:40;showAxis:true;ceiling:deck.ceiling(values);tint:deck.glassTokens.secondary;cursor:s.held || s.replaying ? s.position:-1;Rectangle { z:-1;anchors.fill:parent;color:'#142018';radius:3;border.color:'#6c7a64' } }
                    }
                }
            }
            Modern.IOPanels { id:ioPanels;objectName:'ioPanels';Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;snapshot:deck.s;tokens:deck.colors;receiver:true;motionEnabled:deck.host.motionEnabled;compact:deck.compact;selectionState:deck.host.ioSelection }
            Small { Layout.fillWidth:true;Layout.leftMargin:deck.gap;Layout.rightMargin:deck.gap;color:deck.colors.muted;wrapMode:Text.Wrap;text:s.collectionError ? 'COLLECTION ERROR / '+s.collectionError:(s.notice ? s.notice+' / ':'')+'ANALOG RECEIVER / ALL ACTIVE ADAPTERS ↓ '+deck.networkRate(s.rx)+' ↑ '+deck.networkRate(s.tx)+' / CPU normalized to machine capacity' }
            Item { Layout.preferredHeight:deck.gap }
        }
    }
}
