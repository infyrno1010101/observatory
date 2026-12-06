import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: shell
    width:1440;height:1040;minimumWidth:760;minimumHeight:600
    visible:!monitor.startHiddenRequested;title:'Observatory'
    font.family:'Inter'
    color:monitor.activeTheme.colors.background
    property bool startHidden:false
    property bool closeToTray:false
    onCloseToTrayChanged:monitor.updateBackgroundPolicy()
    onClosing:function(event){
        if(closeToTray && monitor.hideToTray())event.accepted=false
    }
    function openAlerts(){alertCenter.open()}
    function openProcessDetails(){processInspector.open()}
    property QtObject chartCursor:QtObject {
        property real time:-1
        property var owner:null
        function update(value,source){owner=source;time=value}
        function clear(source){if(owner===source){owner=null;time=-1}}
        function reset(){owner=null;time=-1}
    }
    property var ioSelection:({diskId:'',netId:'',volumeId:'',sourceKey:''})
    property bool compact:false
    property bool motionEnabled:true
    property int atlasQuality:1
    property int layoutPreset:0
    function applyLayoutPreset(index){
        if(index<0 || index>2)return
        layoutPreset=index
        viewMode=index===1 ? 2:1
        sortMode=index===1 ? 2:0
    }
    property int viewMode:0
    property int sortMode:0
    property string filterText:''
    property var selected:monitor.desktopStatus.selection || null
    property url layoutUrl:monitor.activeTheme.layoutUrl
    readonly property bool settingsOpen:settings.visible || alertCenter.visible || processInspector.visible || diagnostics.visible
    property bool ready:false
    readonly property bool cinematic: (activeLayout === 'attractor' || activeLayout === 'event-horizon')
    readonly property bool futureOnGpu: (activeLayout === 'isobar' || activeLayout === 'meridian' || (activeLayout === 'attractor' || activeLayout === 'event-horizon')) && desktop.item.gpuField
    readonly property bool orbitOnGpu: activeLayout === 'process-orbit' && desktop.item.gpuField
    property string activeLayout:desktop.item ? desktop.item.layoutIdentity : ''
    function loadLayout(){
        var component=Qt.createComponent(layoutUrl,Component.PreferSynchronous)
        if(component.status!==Component.Ready){desktop.status=Loader.Error;console.warn(component.errorString());return}
        var next=component.createObject(desktop,{host:shell,visible:false,width:Qt.binding(function(){return desktop.width}),height:Qt.binding(function(){return desktop.height})})
        if(!next){desktop.status=Loader.Error;console.warn(component.errorString());return}
        var previous=desktop.item
        desktop.item=next;desktop.status=Loader.Ready
        if(previous)previous.destroy()
        next.visible=true
    }
    onLayoutUrlChanged:if(ready)Qt.callLater(shell.loadLayout)
    Component.onCompleted:{ready=true;loadLayout()}
    function scrollToWorkloads(){if(desktop.item)desktop.item.scrollToWorkloads()}
    function scrollToInspector(){if(desktop.item)desktop.item.scrollToInspector()}
    function scrollToChart(){if(desktop.item)desktop.item.scrollToChart()}
    function scrollToOverview(){if(desktop.item && typeof desktop.item.scrollToOverview==='function')desktop.item.scrollToOverview();else scrollToChart()}
    function scrollToTop(){if(desktop.item)desktop.item.scrollToTop()}

    property var uiColors:monitor.activeTheme.colors
    component SettingLabel:Label { color:shell.uiColors.text }
    component SettingButton:Button {
        id:b
        padding:10
        contentItem:Text { text:b.text;color:shell.uiColors.text;font.pixelSize:12;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter }
        background:Rectangle { radius:shell.cinematic ? 16:6;color:b.down ? shell.uiColors.raised:b.hovered ? shell.uiColors.raised:shell.uiColors.background;border.width:shell.cinematic && !b.activeFocus ? 0:1;border.color:b.activeFocus ? shell.uiColors.accent:shell.uiColors.line }
    }
    component SettingPicker:ComboBox {
        id:p
        padding:10;rightPadding:30
        contentItem:Text { text:p.displayText;color:shell.uiColors.text;font.pixelSize:12;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter }
        indicator:Text { x:p.width-22;anchors.verticalCenter:parent.verticalCenter;text:'⌄';color:shell.uiColors.text }
        background:Rectangle { radius:6;color:shell.uiColors.background;border.color:p.activeFocus ? shell.uiColors.accent:shell.uiColors.line }
        delegate:ItemDelegate {
            id:option
            required property int index
            required property var modelData
            width:p.width
            contentItem:Text { text:p.textRole ? option.modelData[p.textRole]:option.modelData;color:shell.uiColors.text;font.pixelSize:12;elide:Text.ElideRight }
            background:Rectangle { color:option.highlighted || option.hovered ? shell.uiColors.raised:shell.uiColors.background }
            highlighted:p.highlightedIndex===index
        }
        popup:Popup {
            objectName:'settingsPopup'
            y:p.height+4;width:p.width;padding:4
            implicitHeight:Math.min(contentItem.implicitHeight+8,240)
            contentItem:ListView { clip:true;implicitHeight:contentHeight;model:p.popup.visible ? p.delegateModel:null;currentIndex:p.highlightedIndex;ScrollIndicator.vertical:ScrollIndicator {} }
            background:Rectangle { radius:6;color:shell.uiColors.background;border.color:shell.uiColors.line }
        }
    }
    component SettingField:TextField {
        color:shell.uiColors.text;placeholderTextColor:shell.uiColors.muted;padding:10
        background:Rectangle { color:shell.uiColors.background;radius:5;border.color:parent.activeFocus ? shell.uiColors.accent:shell.uiColors.line }
    }
    component SettingSwitch:Switch {
        id:t
        spacing:12;padding:4
        indicator:Rectangle {
            x:t.leftPadding;anchors.verticalCenter:parent.verticalCenter;width:36;height:20;radius:10
            color:t.checked ? shell.uiColors.accent:shell.uiColors.raised
            border.color:t.activeFocus ? shell.uiColors.text:shell.uiColors.line
            Rectangle { x:t.checked ? 19:3;y:3;width:14;height:14;radius:7;color:t.checked ? shell.uiColors.background:shell.uiColors.text }
        }
        contentItem:Text { text:t.text;color:shell.uiColors.text;font.pixelSize:12;leftPadding:48;verticalAlignment:Text.AlignVCenter }
    }
    header: Rectangle {
        height: 48
        color: shell.uiColors.background
        border.width: shell.cinematic ? 0:1
        border.color: shell.uiColors.line
        RowLayout {
            anchors.fill: parent; anchors.margins: 5; spacing: 6
            Label {
                objectName: 'freshnessLabel'
                Layout.fillWidth: true; elide: Text.ElideRight
                text: monitor.freshness.label
                color: monitor.freshness.stale ? '#f4b654' : shell.uiColors.text
                font.pixelSize: 13
                Accessible.name: text
                ToolTip.visible: freshHover.hovered
                ToolTip.text: monitor.freshness.error || 'Age of latest successful live scan. Hold and Replay show selected snapshots.'
                HoverHandler { id: freshHover }
            }
            SettingButton { objectName: 'globalHold'; text: monitor.desktopStatus.replaying ? 'Play / Pause' : monitor.desktopStatus.held ? 'Resume' : 'Hold'; onClicked: monitor.toggleHold(); Accessible.name: text }
            SettingButton { objectName: 'globalDiagnostics'; text: 'Diagnostics'; onClicked: diagnostics.open(); Accessible.name: 'Open diagnostics and workloads' }
            SettingButton { text: 'Workloads'; onClicked: shell.scrollToWorkloads() }
            SettingButton { text: 'Inspect'; enabled: !!shell.selected; onClicked: shell.openProcessDetails() }
        }
    }
    Diagnostics { id: diagnostics; objectName: 'diagnosticsPanel'; host: shell }
    Shortcut { sequence:'Ctrl+,';onActivated:settings.open() }
    Rectangle {
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;height:52;color:shell.uiColors.background;border.width:shell.cinematic ? 0:1;border.color:shell.uiColors.line
        Text { objectName:'appVersionLabel';anchors.left:parent.left;anchors.leftMargin:24;anchors.verticalCenter:parent.verticalCenter;width:parent.width-320;elide:Text.ElideRight;color:shell.uiColors.muted;font.pixelSize:shell.cinematic ? 11:10;font.letterSpacing:.7;text:'OBSERVATORY v'+monitor.appVersion+'  /  '+monitor.activeTheme.name.toUpperCase()+'  /  '+(monitor.desktopStatus.replaying ? 'RECORDED SESSION':monitor.desktopStatus.held ? 'TIMELINE HELD':'LIVE TELEMETRY') }
        Text { anchors.right:parent.right;anchors.rightMargin:360;anchors.verticalCenter:parent.verticalCenter;visible:shell.width>1300 && !monitor.deliveryState.error;color:shell.uiColors.muted;font.pixelSize:shell.cinematic ? 11:10;text:'SPACE  Hold / Resume    CTRL+F  Find' }
    }
    SettingButton {
        objectName:'alertsButton';anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.rightMargin:105;anchors.bottomMargin:12
        text:monitor.deliveryState.error ? 'Alerts · delivery issue':'Alerts / '+monitor.alertState.active+' active'+(monitor.alertState.unread ? ' · '+monitor.alertState.unread+' new':'')
        onClicked:alertCenter.open()
    }
    ProcessInspector { id:processInspector;objectName:'processInspector' }
    AlertCenter { id:alertCenter;objectName:'alertCenter';host:shell }
    FolderDialog { id:starterFolder;title:'Choose a parent folder for your theme';onAccepted:monitor.createTheme(selectedFolder,themeId.text,themeName.text) }
    FolderDialog { id:packFolder;title:'Choose an edited theme folder';onAccepted:packFile.open() }
    FileDialog { id:packFile;title:'Package theme for sharing';fileMode:FileDialog.SaveFile;nameFilters:['Observatory themes (*.obs-theme)'];defaultSuffix:'obs-theme';onAccepted:monitor.packTheme(packFolder.selectedFolder,selectedFile) }
    FileDialog { id:themeImport;title:'Install an Observatory theme';nameFilters:['Observatory themes (*.obs-theme *.zip)'];onAccepted:monitor.installTheme(selectedFile,trustTheme.checked) }
    FileDialog { id:themeExport;title:'Export the current theme';fileMode:FileDialog.SaveFile;nameFilters:['Observatory themes (*.obs-theme)'];defaultSuffix:'obs-theme';onAccepted:monitor.exportTheme(selectedFile) }
    SettingButton {
        objectName:'settingsButton'
        anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:12
        text:'Settings';onClicked:settings.open()
        Accessible.name:'Open settings'
        ToolTip.visible:hovered;ToolTip.text:'Settings · Ctrl+,'
        palette.button:monitor.activeTheme.colors.surface
        palette.buttonText:monitor.activeTheme.colors.text
    }
    Drawer {
        id:settings;objectName:'settingsPanel'
        edge:Qt.RightEdge;width:Math.min(380,shell.width);height:shell.height
        palette.window:monitor.activeTheme.colors.surface
        palette.windowText:monitor.activeTheme.colors.text
        palette.text:monitor.activeTheme.colors.text
        palette.buttonText:monitor.activeTheme.colors.text
        palette.button:monitor.activeTheme.colors.background
        palette.base:monitor.activeTheme.colors.background
        palette.highlight:monitor.activeTheme.colors.accent
        background:Rectangle { color:monitor.activeTheme.colors.surface;border.color:monitor.activeTheme.colors.line }
        ScrollView {
            id:settingsScroll;objectName:'settingsScroll';anchors.fill:parent;anchors.margins:24;clip:true
            contentWidth:availableWidth
            ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
        ColumnLayout {
            width:settingsScroll.availableWidth
            height:Math.max(implicitHeight,settingsScroll.availableHeight)
            spacing:16
            RowLayout {
                Layout.fillWidth:true
                SettingLabel { text:'Settings';font.pixelSize:24;Layout.fillWidth:true }
                SettingButton { text:'Close';onClicked:settings.close() }
            }
            SettingLabel { text:'Temperature units';font.bold:true }
            SettingPicker { objectName:'temperatureUnitPicker';Layout.fillWidth:true;model:['Celsius (°C)','Fahrenheit (°F)'];currentIndex:monitor.temperatureUnit==='F' ? 1:0;onActivated:monitor.setTemperatureUnit(currentIndex===1 ? 'F':'C');Accessible.name:'Temperature unit preference' }
            SettingLabel { text:'Appearance';font.bold:true }
            SettingLabel { text:'Theme' }
            SettingPicker {
                objectName:'settingsTheme';Layout.fillWidth:true
                model:monitor.themeChoices;textRole:'name';valueRole:'id'
                currentIndex:monitor.themeIndex
                onActivated:monitor.setTheme(currentValue)
                Accessible.name:'Theme'
            }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;text:'Themes can replace layouts, instruments, materials and motion. Downloaded packages contain executable QML: install only from authors you trust.' }
            SettingSwitch { id:trustTheme;text:'I trust the theme author';checked:false }
            RowLayout {
                Layout.fillWidth:true
                SettingButton { text:'Install package';enabled:trustTheme.checked;onClicked:themeImport.open() }
                SettingButton { text:'Export theme';onClicked:themeExport.open() }
            }
            SettingLabel { text:'Create & share';font.bold:true }
            SettingField { id:themeId;Layout.fillWidth:true;text:'my-observatory';placeholderText:'Theme identifier';Accessible.name:'New theme identifier' }
            SettingField { id:themeName;Layout.fillWidth:true;text:'My Observatory';placeholderText:'Theme name';Accessible.name:'New theme name' }
            RowLayout {
                SettingButton { text:'Create starter';onClicked:starterFolder.open() }
                SettingButton { text:'Package folder';onClicked:packFolder.open() }
            }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;text:'Create a starter folder, edit its QML and assets, then package it to share. Install a downloaded or received .obs-theme file with Install package.' }
            SettingLabel { text:monitor.themeMessage;visible:text!=='';Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11 }
            SettingButton { text:'Configure alerts & events';Layout.fillWidth:true;onClicked:{settings.close();alertCenter.open()} }
            SettingSwitch { objectName:'settingsCompact' ;text:'Compact layout';checked:shell.compact;onClicked:shell.compact=checked }
            SettingLabel { text:'Field animation quality' }
            SettingPicker { objectName:'atlasQualitySetting';Layout.fillWidth:true;model: ['Off',
                        (shell.orbitOnGpu || shell.futureOnGpu) ? 'Efficient · 20 fps' : shell.cinematic ? 'Efficient · static software' : shell.activeLayout === 'process-orbit' ? 'Efficient · 12 fps' : 'Efficient · 10 fps',
                        (shell.orbitOnGpu || shell.futureOnGpu) ? 'Smooth · 60 fps' : shell.cinematic ? 'Smooth · static software' : shell.activeLayout === 'process-orbit' ? 'Smooth · 24 fps' : 'Smooth · 30 fps'];currentIndex:shell.atlasQuality;onActivated:function(index){shell.atlasQuality=index};Accessible.name:'Field animation quality' }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;text:'Off keeps readings live without field motion. Efficient uses less CPU; Smooth uses more CPU for smoother motion.' }
            SettingSwitch { objectName:'settingsMotion';text:'Animate controls and needles';checked:shell.motionEnabled;onClicked:shell.motionEnabled=checked }
            SettingLabel { text:'Layout preset';font.bold:true }
            SettingPicker {
                Layout.fillWidth:true;model:['Overview','GPU Workstation','Investigation']
                currentIndex:shell.layoutPreset;onActivated:shell.applyLayoutPreset(currentIndex)
                Accessible.name:'Layout preset'
            }
            SettingLabel { text:'Presets arrange the modern dashboard. The receiver keeps its stereo layout.';Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11 }
            SettingLabel { text:'Displayed GPU';font.bold:true;visible:(monitor.gpuChoices.length>1 || monitor.gpuIndex<0) }
            SettingPicker {
                Layout.fillWidth:true;visible:(monitor.gpuChoices.length>1 || monitor.gpuIndex<0);model:monitor.gpuChoices;textRole:'name';valueRole:'id'
                currentIndex:monitor.gpuIndex;onActivated:monitor.selectGPU(currentValue);Accessible.name:'Displayed GPU device'
            }
            SettingLabel { text:'Startup';font.bold:true }
            SettingSwitch { objectName:'loginStartupToggle';text:'Start Observatory at login';enabled:monitor.startupState.available;checked:monitor.startupState.enabled;onClicked:monitor.setStartAtLogin(checked) }
            SettingSwitch { objectName:'loginHiddenToggle';text:'Start hidden in the tray at login';checked:shell.startHidden;onClicked:shell.startHidden=checked }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;text:monitor.startupState.available ? 'Login startup uses your installed launcher. If no tray is available, the window stays visible.':'Install the desktop launcher to enable start at login.' }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;visible:monitor.startupState.error!=='';text:monitor.startupState.error }
            SettingLabel { text:'Background monitoring';font.bold:true }
            SettingSwitch { text:'Keep running in tray when window closes';enabled:monitor.trayAvailable;checked:shell.closeToTray;onClicked:shell.closeToTray=checked }
            SettingLabel { Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;text:monitor.trayAvailable ? 'The tray icon reopens Observatory and shows alert status. Use Quit Observatory to stop monitoring.':'No supported system tray is available. Closing the window exits normally; minimizing keeps monitoring active.' }
            SettingButton { text:'Quit Observatory';Layout.fillWidth:true;onClicked:monitor.quitApplication() }
            SettingLabel { text:'Workloads';font.bold:true }
            SettingButton { text:'Process investigation / pins';Layout.fillWidth:true;onClicked:{settings.close();processInspector.open()} }
            SettingPicker {
                Layout.fillWidth:true;model:['Processes','Families','GPU processes']
                currentIndex:shell.viewMode===3 ? 1:shell.viewMode
                onActivated:shell.viewMode=currentIndex
                Accessible.name:'Workload view'
            }
            SettingPicker {
                Layout.fillWidth:true;model:['Sort by CPU','Sort by memory','Sort by GPU memory']
                currentIndex:shell.sortMode;onActivated:shell.sortMode=currentIndex
                Accessible.name:'Workload sort order'
            }
            SettingLabel {
                Layout.fillWidth:true;wrapMode:Text.WordWrap
                text:'Your appearance, workload view, and window size are saved when you close the app. Search, selections, and recordings are kept separate.'
                opacity:.75
            }
            Item { Layout.fillHeight:true }
            SettingButton {
                text:'Restore defaults';Layout.fillWidth:true
                onClicked:{monitor.setTemperatureUnit('C');shell.startHidden=false;shell.closeToTray=false;shell.compact=false;shell.motionEnabled=true;shell.atlasQuality=1;shell.layoutPreset=0;shell.viewMode=1;shell.sortMode=0;shell.width=1440;shell.height=1040;monitor.setTheme('modern')}
            }
        }
        }
    }
    Item { id:desktop;z:-1;objectName:'themeLayoutLoader';anchors.fill:parent;anchors.bottomMargin:52;property var item:null;property int status:Loader.Null }
    Column {
        anchors.centerIn:parent;spacing:20;visible:desktop.status===Loader.Error
        Label { text:'The theme layout could not load.';color:monitor.activeTheme.colors.text }
        Button { text:'Open default theme';onClicked:monitor.setTheme('modern') }
    }
}
