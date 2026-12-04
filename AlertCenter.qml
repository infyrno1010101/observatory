import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Drawer {
    id:center
    property var host:null
    property var colors:monitor.activeTheme.colors
    property var state:monitor.alertState
    property string temperatureUnit:monitor.temperatureUnit
    property real draftTemperatureC:85
    property var delivery:monitor.deliveryState
    property string builderTargetId:'cpu:all'
    property string builderMetricId:'cpu'
    readonly property var availableTargets: visible ? monitor.alertTargets : []
    readonly property var builderTarget:center.availableTargets.find(function(t){return t.id===center.builderTargetId}) || null
    readonly property var builderMetric:builderTarget ? builderTarget.metrics.find(function(m){return m.id===center.builderMetricId}) || null : null
    edge:Qt.RightEdge;width:Math.min(650,parent.width);height:parent.height
    onOpened:monitor.markAlertsRead()
    background:Rectangle { color:center.colors.surface;border.color:center.colors.line }
    component Copy:Label { textFormat:Text.PlainText;color:center.colors.text;wrapMode:Text.WordWrap }
    component Key:Button {
        id:b;padding:10
        contentItem:Text { text:b.text;color:center.colors.text;font.pixelSize:12;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter }
        background:Rectangle { radius:5;color:b.hovered ? center.colors.raised:center.colors.background;border.color:b.activeFocus ? center.colors.accent:center.colors.line }
    }
    component DeliveryToggle:CheckBox {
        id:t
        Layout.fillWidth:true;spacing:12;leftPadding:0
        indicator:Rectangle { width:20;height:20;anchors.verticalCenter:parent.verticalCenter;color:t.checked ? center.colors.accent:center.colors.background;border.color:t.activeFocus ? center.colors.text:center.colors.line;radius:3
            Text { anchors.centerIn:parent;text:t.checked ? '✓':'';color:center.colors.background }
        }
        contentItem:Text { text:t.text;color:center.colors.text;font.pixelSize:12;leftPadding:32;verticalAlignment:Text.AlignVCenter }
    }
    component NumberBox:SpinBox {
        id:n;editable:true;property int factor:1;stepSize:factor
        textFromValue:function(v,locale){return Number(v/factor).toLocaleString(locale,'f',factor===10 ? 1:0)}
        valueFromText:function(text,locale){return Math.round(Number.fromLocaleString(locale,text)*factor)}
        validator:DoubleValidator { bottom:n.from/n.factor;top:n.to/n.factor;decimals:n.factor===10 ? 1:0 }
        implicitWidth:110;implicitHeight:36;leftPadding:30;rightPadding:30
        contentItem:TextInput { text:n.textFromValue(n.value,n.locale);color:center.colors.text;selectionColor:center.colors.accent;selectedTextColor:center.colors.background;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;validator:n.validator;inputMethodHints:Qt.ImhDigitsOnly;readOnly:!n.editable }
        background:Rectangle { color:center.colors.background;border.color:n.activeFocus ? center.colors.accent:center.colors.line;radius:5 }
        up.indicator:Text { x:n.width-width;width:28;height:n.height;text:'+';color:center.colors.text;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter }
        down.indicator:Text { width:28;height:n.height;text:'−';color:center.colors.text;verticalAlignment:Text.AlignVCenter;horizontalAlignment:Text.AlignHCenter }
    }
    component Choice:ComboBox {
        id:p
        Layout.fillWidth:true;padding:10;rightPadding:28
        contentItem:Text { text:p.displayText;color:center.colors.text;font.pixelSize:12;elide:Text.ElideRight }
        background:Rectangle { color:center.colors.background;border.color:p.activeFocus ? center.colors.accent:center.colors.line;radius:5 }
        indicator:Text { x:p.width-22;anchors.verticalCenter:parent.verticalCenter;text:'⌄';color:center.colors.text }
        delegate:ItemDelegate {
            id:option;required property int index;required property var modelData;width:p.width
            contentItem:Text { text:p.textRole ? option.modelData[p.textRole]:option.modelData;color:center.colors.text;font.pixelSize:12;elide:Text.ElideRight }
            background:Rectangle { color:option.hovered || option.highlighted ? center.colors.raised:center.colors.background }
            highlighted:p.highlightedIndex===index
        }
        popup:Popup {
            y:p.height+4;width:p.width;padding:4;implicitHeight:Math.min(contentItem.implicitHeight+8,260)
            contentItem:ListView { clip:true;implicitHeight:contentHeight;model:p.popup.visible ? p.delegateModel:null;currentIndex:p.highlightedIndex;ScrollIndicator.vertical:ScrollIndicator {} }
            background:Rectangle { color:center.colors.background;border.color:center.colors.line;radius:5 }
        }
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:22;spacing:14
        RowLayout { Layout.fillWidth:true
            Copy { text:'Alerts & events';font.pixelSize:24;Layout.fillWidth:true }
            Key { text:'Close';onClicked:center.close() }
        }
        Copy { Layout.fillWidth:true;font.pixelSize:12;text:'Rules watch live telemetry, including while the timeline is held or a recording is open. Recordings never generate alerts. Events and rules are saved on this computer.' }
        Copy { Layout.fillWidth:true;color:center.colors.accent;text:center.state.active+' active alerts · '+center.state.events.length+' retained events' }
        ScrollView {
            id:scroll;objectName:'alertScroll';Layout.fillWidth:true;Layout.fillHeight:true;contentWidth:availableWidth;clip:true
            ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
            ColumnLayout {
                width:scroll.availableWidth;spacing:16
                Copy { text:'Background notifications & sound';font.bold:true }
                DeliveryToggle { objectName:'desktopDeliveryToggle';text:'Desktop notifications';checked:center.delivery.desktop;onClicked:monitor.configureDelivery('desktop',checked) }
                DeliveryToggle { objectName:'soundDeliveryToggle';text:'Play an alert sound';checked:center.delivery.sound;onClicked:monitor.configureDelivery('sound',checked) }
                DeliveryToggle { text:'Only when Observatory is in the background';checked:center.delivery.backgroundOnly;onClicked:monitor.configureDelivery('backgroundOnly',checked) }
                DeliveryToggle { objectName:'closeToTrayToggle';text:'Keep monitoring in tray when window closes';enabled:monitor.trayAvailable;checked:center.host ? center.host.closeToTray:false;onClicked:if(center.host)center.host.closeToTray=checked }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:monitor.trayAvailable ? 'Use the tray icon to reopen Observatory or quit monitoring.':'No supported tray is available; minimize the window to keep monitoring.' }
                DeliveryToggle { text:'Also notify when a reading recovers';checked:center.delivery.recoveries;onClicked:monitor.configureDelivery('recoveries',checked) }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'Sound volume';Layout.fillWidth:true;font.pixelSize:12 }
                    NumberBox { objectName:'notificationVolume';from:0;to:100;value:center.delivery.volume;onValueModified:monitor.configureDeliveryLevels(value,center.delivery.cooldown);Accessible.name:'Notification sound volume percent' }
                    Copy { text:'%';Layout.preferredWidth:30 }
                }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'Minimum gap between batches';Layout.fillWidth:true;font.pixelSize:12 }
                    NumberBox { objectName:'notificationCooldown';from:0;to:300;value:center.delivery.cooldown;onValueModified:monitor.configureDeliveryLevels(center.delivery.volume,value);Accessible.name:'Notification cooldown seconds' }
                    Copy { text:'sec';Layout.preferredWidth:30 }
                }
                RowLayout {
                    Key { objectName:'testDesktopDelivery';text:'Test notification';onClicked:monitor.testDesktopAlert() }
                    Key { objectName:'testSoundDelivery';text:'Test sound';onClicked:monitor.testAlertSound() }
                }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'New threshold crossings and unavailable readings notify once; recoveries are optional. Nearby events share one popup and sound. Desktop Do Not Disturb and audio settings still apply. Keep Observatory running, minimized, or in the tray to monitor in the background.' }
                Copy { Layout.fillWidth:true;font.pixelSize:11;visible:center.delivery.pending>0;text:center.delivery.pending+' events waiting for the next notification batch.' }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:center.delivery.status }
                Copy { Layout.fillWidth:true;visible:center.delivery.error!=='';text:center.delivery.error;color:center.colors.text;font.bold:true }
                Copy { Layout.fillWidth:true;visible:center.delivery.desktop && !center.delivery.desktopAvailable;text:'Desktop delivery unavailable: install notify-send (libnotify).';font.pixelSize:11 }
                Copy { Layout.fillWidth:true;visible:center.delivery.sound && !center.delivery.soundAvailable;text:'Sound delivery unavailable: install paplay (PulseAudio/PipeWire compatibility).';font.pixelSize:11 }
                Rectangle { Layout.fillWidth:true;height:1;color:center.colors.line }
                Copy { text:'Threshold rules';font.bold:true }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Temperature recovery margin: '+(center.temperatureUnit==='F' ? '5.4°F':'3°C')+'. Unit changes preserve the same physical thresholds.' }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Each rule can trigger immediately (0 seconds) or after a sustained duration. Quick GPU rules watch device 0; add a targeted rule below for a specific device, CPU package/core, process, temperature sensor, disk, storage volume, or network interface.' }
                Repeater {
                    model:center.state.rules
                    ColumnLayout {
                        id:rule
                        required property var modelData
                        Layout.fillWidth:true;spacing:4
                        RowLayout { Layout.fillWidth:true;spacing:8
                        CheckBox {
                            id:ruleToggle;objectName:'alertToggle_'+rule.modelData.key;checked:rule.modelData.enabled;implicitWidth:28
                            indicator:Rectangle { width:20;height:20;anchors.verticalCenter:parent.verticalCenter;color:ruleToggle.checked ? center.colors.accent:center.colors.background;border.color:ruleToggle.activeFocus ? center.colors.text:center.colors.line;radius:3
                                Text { anchors.centerIn:parent;text:ruleToggle.checked ? '✓':'';color:center.colors.background }
                            }
                            onClicked:monitor.configureAlert(rule.modelData.key,checked,rule.modelData.threshold)
                            Accessible.name:'Enable '+rule.modelData.label+' alert'
                        }
                        Copy { text:rule.modelData.label;Layout.fillWidth:true;font.pixelSize:12 }
                        NumberBox { id:threshold;objectName:'alertThreshold_'+rule.modelData.key;factor:rule.modelData.key==='temperature' ? 10:1;from:Math.round(rule.modelData.minimum*factor);to:Math.round(rule.modelData.maximum*factor);value:Math.round(rule.modelData.displayThreshold*factor);onValueModified:monitor.configureAlert(rule.modelData.key,ruleToggle.checked,rule.modelData.key==='temperature' ? monitor.temperatureCelsius(value/factor,center.temperatureUnit):value);Accessible.name:rule.modelData.label+' threshold' }
                        Copy { text:rule.modelData.unit;Layout.preferredWidth:22 }
                        }
                        RowLayout { Layout.fillWidth:true
                            Copy { text:'For at least';font.pixelSize:11;Layout.fillWidth:true }
                            NumberBox { objectName:'alertDuration_'+rule.modelData.key;from:0;to:86400;value:rule.modelData.duration;onValueModified:monitor.configureAlertDuration(rule.modelData.key,value);Accessible.name:rule.modelData.label+' duration seconds' }
                            Copy { text:'sec';Layout.preferredWidth:22 }
                        }
                    }
                }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'Default duration for quick rules';Layout.fillWidth:true;font.pixelSize:11 }
                    NumberBox { from:0;to:86400;value:center.state.dwell;onValueModified:monitor.setAlertDwell(value);Accessible.name:'Alert dwell seconds' }
                    Copy { text:'sec';Layout.preferredWidth:22 }
                }
                Rectangle { Layout.fillWidth:true;height:1;color:center.colors.line }
                Copy { text:'Add a targeted rule';font.bold:true }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Examples: GPU 1 at 100% for 30 seconds; a CPU package above 95%; a named process using one full logical CPU; an NVMe sensor above '+monitor.formatTemperature(70,center.temperatureUnit)+'. Sensors appear only when exposed by your hardware and driver. Labels come from the driver; unavailable component temperatures are never inferred.' }
                TextField {
                    id:targetSearch;objectName:'alertTargetSearch';Layout.fillWidth:true;placeholderText:'Find a device, process name, PID, sensor, disk, or interface';color:center.colors.text;placeholderTextColor:center.colors.muted;padding:10
                    background:Rectangle { color:center.colors.background;border.color:targetSearch.activeFocus ? center.colors.accent:center.colors.line;radius:5 }
                }
                Choice {
                    id:targetPicker;objectName:'alertTargetPicker';textRole:'label'
                    model:center.availableTargets.filter(function(t){return t.label.toLowerCase().indexOf(targetSearch.text.toLowerCase())>=0})
                    currentIndex:model.findIndex(function(t){return t.id===center.builderTargetId})
                    onActivated:{center.builderTargetId=model[currentIndex].id;center.builderMetricId=model[currentIndex].metrics[0].id}
                    Accessible.name:'Alert target'
                }
                Choice {
                    id:metricPicker;objectName:'alertMetricPicker';textRole:'name';model:center.builderTarget ? center.builderTarget.metrics:[]
                    currentIndex:model.findIndex(function(m){return m.id===center.builderMetricId})
                    onActivated:center.builderMetricId=model[currentIndex].id
                    Accessible.name:'Target metric'
                }
                RowLayout {
                    Layout.fillWidth:true
                    Copy { text:'At or above';Layout.fillWidth:true }
                    NumberBox { id:targetThreshold;objectName:'targetThreshold';factor:['temperature','rxRate','txRate'].indexOf(center.builderMetricId)>=0 ? 10:1;from:Math.round((center.builderMetric ? center.builderMetric.minimum:1)*factor);to:Math.round((center.builderMetric ? center.builderMetric.maximum:100)*factor);value:center.builderMetricId==='temperature' ? Math.round(monitor.displayTemperature(center.draftTemperatureC,center.temperatureUnit)*10):100*factor;onValueModified:if(center.builderMetricId==='temperature')center.draftTemperatureC=monitor.temperatureCelsius(value/factor,center.temperatureUnit);Accessible.name:'Targeted alert threshold' }
                    Copy { text:center.builderMetric ? center.builderMetric.unit:'';Layout.preferredWidth:48 }
                }
                RowLayout {
                    Layout.fillWidth:true
                    Copy { text:'For at least';Layout.fillWidth:true }
                    NumberBox { id:targetDuration;objectName:'targetDuration';from:0;to:86400;value:0;Accessible.name:'Targeted alert duration seconds' }
                    Copy { text:'sec';Layout.preferredWidth:28 }
                }
                Key { objectName:'addTargetAlert';text:'Add rule';enabled:center.builderTarget!==null && center.builderMetric!==null && targetPicker.currentIndex>=0;onClicked:monitor.addTargetAlert(center.builderTargetId,center.builderMetricId,center.builderMetricId==='temperature' ? monitor.temperatureCelsius(targetThreshold.value/targetThreshold.factor,center.temperatureUnit):targetThreshold.value/targetThreshold.factor,targetDuration.value) }
                Copy { text:center.state.message;visible:text!=='';Layout.fillWidth:true;font.pixelSize:12 }
                Repeater {
                    model:center.state.custom
                    Rectangle {
                        id:customRule;required property var modelData
                        Layout.fillWidth:true;implicitHeight:customLayout.implicitHeight+24;color:center.colors.background;radius:5
                        ColumnLayout { id:customLayout;anchors.fill:parent;anchors.margins:12;spacing:8
                            Copy { Layout.fillWidth:true;text:(customRule.modelData.active ? 'ACTIVE · ':customRule.modelData.enabled ? 'ARMED · ':'DISABLED · ')+customRule.modelData.label;font.pixelSize:12 }
                            Copy { Layout.fillWidth:true;font.pixelSize:11;text:'At or above '+Number(customRule.modelData.displayThreshold.toFixed(1))+' '+customRule.modelData.unit+' · for '+customRule.modelData.duration+' seconds' }
                            RowLayout {
                                NumberBox { id:editThreshold;property bool edited:false;factor:['temperature','rxRate','txRate'].indexOf(customRule.modelData.metric)>=0 ? 10:1;from:Math.round(customRule.modelData.minimum*factor);to:Math.round(customRule.modelData.maximum*factor);value:Math.round(customRule.modelData.displayThreshold*factor);onValueModified:edited=true;Accessible.name:'Edit targeted threshold' }
                                Copy { text:customRule.modelData.unit }
                                NumberBox { id:editDuration;from:0;to:86400;value:customRule.modelData.duration;Accessible.name:'Edit targeted duration seconds' }
                                Copy { text:'sec' }
                                Key { text:'Save';onClicked:monitor.updateTargetAlert(customRule.modelData.id,editThreshold.edited ? (customRule.modelData.metric==='temperature' ? monitor.temperatureCelsius(editThreshold.value/editThreshold.factor,center.temperatureUnit):editThreshold.value/editThreshold.factor):customRule.modelData.threshold,editDuration.value) }
                            }
                            RowLayout {
                                Key { text:customRule.modelData.enabled ? 'Disable':'Enable';onClicked:monitor.enableTargetAlert(customRule.modelData.id,!customRule.modelData.enabled) }
                                Key { text:'Remove';onClicked:monitor.removeTargetAlert(customRule.modelData.id) }
                            }
                        }
                    }
                }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Disk activity measures the fraction of elapsed time the device reports busy, not capacity or maximum throughput. For low-space alerts, choose Used space: 90% used means 10% free. Network rates are MiB/s (1 MiB = 1,048,576 bytes); disconnected interfaces and first/reset rate samples remain unknown. Rules follow device identities; renamed interfaces or remounted volumes may need a new rule.' }
                Copy { Layout.fillWidth:true;font.pixelSize:11;text:'Process CPU: 100% means one logical CPU, so multithreaded processes can exceed 100%. Process memory is RSS in MiB; named-process rules combine all exact-name matches, and RSS sums can double-count shared pages. PID rules also bind creation time to avoid PID reuse. Missing targets become unavailable, never zero.' }
                Rectangle { Layout.fillWidth:true;height:1;color:center.colors.line }
                RowLayout { Layout.fillWidth:true
                    Copy { text:'Event history · latest first';font.bold:true;Layout.fillWidth:true }
                    Key { text:'Clear history';enabled:center.state.events.length>0;onClicked:monitor.clearAlertHistory() }
                }
                Copy { visible:center.state.events.length===0;text:'No events yet. Enabled rules record threshold crossings and recoveries here.';Layout.fillWidth:true;font.pixelSize:12 }
                ListView {
                    Layout.fillWidth:true;Layout.preferredHeight:Math.min(360,Math.max(80,count*96));clip:true;spacing:6
                    model:center.state.events
                    ScrollBar.vertical:ScrollBar {}
                    delegate:Rectangle {
                        id:eventRow;required property var modelData
                        width:ListView.view.width;height:eventText.implicitHeight+28;color:center.colors.background;radius:5
                        Column { id:eventText;x:12;y:12;width:parent.width-24;spacing:5
                            Text { textFormat:Text.PlainText;text:eventRow.modelData.kind.toUpperCase()+'  /  '+eventRow.modelData.time;color:eventRow.modelData.kind==='triggered' ? '#edb76d':center.colors.accent;font.pixelSize:10 }
                            Text { width:parent.width;text:eventRow.modelData.message;textFormat:Text.PlainText;color:center.colors.text;wrapMode:Text.WordWrap;font.pixelSize:12 }
                            Key { visible: !!eventRow.modelData.evidence; text: 'Open trigger evidence'; onClicked: {monitor.openAlertEvidence(eventRow.modelData.evidence.id);center.close()} }
                        }
                    }
                }
                Copy { visible:center.state.error!=='';text:center.state.error;Layout.fillWidth:true }
            }
        }
    }
}
