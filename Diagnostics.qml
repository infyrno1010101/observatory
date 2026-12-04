import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Drawer {
    id: drawer
    required property var host
    edge: Qt.RightEdge
    width: Math.min(650, host.width)
    height: host.height
    readonly property var s: visible ? monitor.uiState : ({})
    readonly property var pressure: s.pressure || ({})
    readonly property var colors: monitor.activeTheme.colors
    function value(v, unit) { return typeof v === 'number' && isFinite(v) ? v.toFixed(1) + (unit || '') : '—' }
    background: Rectangle { color: drawer.colors.surface; border.color: drawer.colors.line }
    component Copy: Label { color: drawer.colors.text; font.pixelSize: 13; wrapMode: Text.WordWrap; textFormat: Text.PlainText }
    ScrollView {
        anchors.fill: parent
        anchors.margins: 16
        contentWidth: availableWidth
        ColumnLayout {
            width: parent.width
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                Copy { text: 'Diagnostics'; font.pixelSize: 24; Layout.fillWidth: true }
                Button { text: 'Close'; onClicked: drawer.close() }
            }
            Copy { text: monitor.freshness.label + (monitor.freshness.mode === 'LIVE' ? '' : ' · selected sample ' + (drawer.s.time || '')); Layout.fillWidth: true; Accessible.name: text }
            Copy { text: 'Readings belong to the selected sample. — means unavailable, not zero. Pressure summaries are inferences from Linux PSI.'; Layout.fillWidth: true }
            Copy { text: 'Pressure · 10-second average of time tasks were stalled'; font.bold: true; Layout.fillWidth: true }
            Repeater {
                model: [{key:'cpu',name:'CPU contention'},{key:'memory',name:'Memory stalls'},{key:'io',name:'I/O stalls'}]
                Copy { required property var modelData; Layout.fillWidth: true; text: modelData.name + '   ' + drawer.value(drawer.pressure[modelData.key], '%') }
            }
            Copy { text: drawer.s.pressureSummary || 'Pressure readings unavailable'; Layout.fillWidth: true }
            Copy { text: 'Runnable ' + drawer.value(drawer.pressure.running) + ' · blocked ' + drawer.value(drawer.pressure.blocked) + '\nI/O wait ' + drawer.value(drawer.pressure.iowait, '%') + ' · steal ' + drawer.value(drawer.pressure.steal, '%') + '\nSwap in ' + drawer.value(typeof drawer.pressure.swapIn === 'number' ? drawer.pressure.swapIn / 1048576 : null, ' MiB/s') + ' · out ' + drawer.value(typeof drawer.pressure.swapOut === 'number' ? drawer.pressure.swapOut / 1048576 : null, ' MiB/s'); Layout.fillWidth: true }
            Copy { text: 'GPU source / availability'; font.bold: true }
            Copy { text: drawer.s.gpu ? (drawer.s.gpu.available ? 'NVIDIA NVML · ' + drawer.s.gpu.name : 'Unavailable · ' + drawer.s.gpu.reason) : 'No GPU reading'; Layout.fillWidth: true }
            Copy { text: 'Per-process GPU readings are reported VRAM, not GPU utilization. System RAM differs from process RSS; shared pages can be counted more than once.'; Layout.fillWidth: true }
            Copy { text: 'Storage · device rates / busy time'; font.bold: true }
            Repeater {
                model: drawer.s.disks || []
                Copy { required property var modelData; Layout.fillWidth: true; text: modelData.label + '   read ' + drawer.value(typeof modelData.readRate === 'number' ? modelData.readRate / 1048576 : null, ' MiB/s') + ' · write ' + drawer.value(typeof modelData.writeRate === 'number' ? modelData.writeRate / 1048576 : null, ' MiB/s') + ' · busy ' + drawer.value(modelData.busy, '%') }
            }
            Copy { text: 'Network · per interface (virtual traffic may overlap)'; font.bold: true; Layout.fillWidth: true }
            Repeater {
                model: drawer.s.interfaces || []
                Copy { required property var modelData; Layout.fillWidth: true; text: modelData.label + (modelData.isUp ? '' : ' · disconnected / unknown') + '   ↓ ' + drawer.value(typeof modelData.rxRate === 'number' ? modelData.rxRate / 1048576 : null, ' MiB/s') + '   ↑ ' + drawer.value(typeof modelData.txRate === 'number' ? modelData.txRate / 1048576 : null, ' MiB/s') }
            }
            Copy { visible: !!drawer.s.evidenceScope; text: drawer.s.evidenceScope || ''; Layout.fillWidth: true }
            Copy { text: 'Workload investigation'; font.bold: true }
            ComboBox { Layout.fillWidth: true; model: ['Processes','Families','GPU memory']; currentIndex: Math.min(2,drawer.host.viewMode); onActivated: {drawer.host.viewMode=currentIndex;monitor.setView(currentIndex)} Accessible.name: 'Diagnostic workload view' }
            ComboBox { Layout.fillWidth: true; model: ['CPU','RSS memory','GPU memory']; currentIndex: drawer.host.sortMode; onActivated: {drawer.host.sortMode=currentIndex;monitor.setSort(currentIndex)} Accessible.name: 'Diagnostic workload sort order' }
            TextField { Layout.fillWidth: true; placeholderText: 'Find a name or PID'; text:drawer.host.filterText; onTextChanged: {drawer.host.filterText=text;monitor.setFilter(text)} Accessible.name: 'Diagnostic workload search' }
            Copy { text: 'CPU is % of machine capacity. First process readings need two samples and display —. Retained history: ' + (drawer.s.samples || 0) + '/120 samples · processes/families at most 100; family members at most 32.'; Layout.fillWidth: true }
            ListView {
                Layout.fillWidth: true; Layout.preferredHeight: 220; clip: true
                model: monitor.rowsModel
                delegate: ItemDelegate {
                    required property var record
                    width: ListView.view.width
                    text: record.name + ' / PID ' + record.pid + ' / CPU ' + drawer.value(record.cpu,'%') + ' / RSS ' + drawer.value(record.memory,' MiB')
                    onClicked: { monitor.select(record.pid, record.started, drawer.host.viewMode === 1 ? 'family' : 'process'); drawer.close(); drawer.host.openProcessDetails() }
                    Accessible.name: text
                }
                ScrollBar.vertical: ScrollBar {}
            }
            Copy { text: 'Observer · ' + drawer.value(drawer.s.observer ? drawer.s.observer.cpu : null,'% machine CPU') + ' · ' + drawer.value(drawer.s.observer ? drawer.s.observer.memory : null,' MiB RSS'); Layout.fillWidth: true }
            Copy { text: 'Measured process overhead uses machine CPU scale. Multiply by logical core count (' + (drawer.s.cores ? drawer.s.cores.length : 0) + ') to compare with % of one core.'; Layout.fillWidth: true }
        }
    }
}
