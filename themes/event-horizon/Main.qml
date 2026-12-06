import QtQuick
import QtQuick.Controls
import "../attractor" as Investigation

Investigation.Main {
    id:horizon
    property bool starsMode:true
    property bool atmosphereEnabled:true
    backgroundComponent:Component { LensedAtmosphere { view:horizon;visible:horizon.atmosphereEnabled && !horizon.precisionMode } }
    sceneOptions:Component {
        CheckBox {
            objectName:"horizonAtmosphereToggle"
            text:"Atmospheric background";checked:horizon.atmosphereEnabled
            onToggled:horizon.atmosphereEnabled=checked
            Accessible.name:"Atmospheric background"
        }
    }
    sceneExtraHeight:starsMode ? (small ? 16 : 28) : 0
    workloadState:starsMode ? processStars.state : workloadFlow.state
    onStarsModeChanged:processStars.setActive(starsMode)
    Component.onCompleted:processStars.setActive(starsMode)
    sceneSwitch:Component {
        Button {
            objectName:"starsToggle";text:horizon.starsMode ? "Tracks" : "Stars";implicitWidth:72;implicitHeight:34
            onClicked:horizon.starsMode=!horizon.starsMode
            Keys.onReturnPressed:clicked()
            Accessible.name:horizon.starsMode ? "Switch to workload tracks" : "Switch to process stars"
        }
    }
    Shortcut { sequence:"Alt+S";enabled:!host.settingsOpen && !selectorOpen;onActivated:starsMode=!starsMode }
    themeIdentity:"event-horizon"
    themeTitle:"Event Horizon"
    accent:"#ffd6a0"
    secondary:"#98d9ff"
    warm:"#ffb65e"
    background:"#040609"
    sceneActive:(has(s.cpu) && s.cpu>0) || (s.gpu && has(s.gpu.util) && s.gpu.util>0) || currents.active
    readingCaption:starsMode ? "Stars · color = resource / size = RAM · how to read" : "Workload tracks · how to read"
    mappingTitle:"Reading Event Horizon"
    mappingIntro:starsMode ? "Each star is one real process or family. Color uses the selected resource’s fixed absolute scale. Star core area follows its RSS share among known workloads in the matching retained directory (up to 500 rows), with a readable minimum and maximum size (~4–24 px diameter). Size always means RAM even when color shows CPU or GPU memory. The list shows a bounded population balanced between active and memory-heavy workloads; selected records stay pinned." : "The black hole is a schematic backdrop. System CPU, RAM and GPU readings are shown above it; disk glow follows the maximum known CPU or GPU utilization (missing inputs stay unknown). Numbered outer tracks identify real processes or ancestry families in the matching list. Equal angular slots are layout, not shares of a total. Their color, thickness and light strength use the selected resource's fixed absolute scale."
    mappingDetails:starsMode ? "Stars spiral inward over four minutes and orbit roughly every two minutes. A two-second fade handoff returns the same live identity to the outer rim; it does not mean process death or transfer. Hover or select a star to pin it, read its name and open its PID/start-time history. Hollow glyphs distinguish unavailable color/RSS; measured zero remains blue. ≥ means partial family GPU memory. Family RSS can double-count shared pages. RAM size uses known RSS in the matching directory (up to 500 rows), not only the drawn stars, and caps are marked in tooltips. Hold/replay stop decorative motion; replay placement is deterministic from sample time. Tracks remain available through the toggle." : "Click a numbered track or a name, or focus a name and press Enter, to open that exact kind/PID/start-time identity and measured history. Gray dashed tracks mean unknown; blue means measured zero. ≥ marks incomplete family GPU memory across reported devices. Family Σ RSS can count shared pages more than once. Fixed-speed light is emphasis, not transfer rate. Missing slots mean no retained workload in that position, not zero usage. Hold, replay and stale data freeze motion. The view is bounded to 12 matching directory records, with six per page in compact windows. Names remain outside the disk."
    footerCaption:"Event Horizon · schematic atmosphere / measured workloads"
    workloadComponent:Component { HorizonScene { view:horizon;starsMode:horizon.starsMode } }
}
