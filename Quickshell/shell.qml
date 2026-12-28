// Import Paradise
import Quickshell
import Quickshell.Bluetooth // bluetooth
import Quickshell.Hyprland // hyprland
import Quickshell.Networking // wifi
import Quickshell.Services.Mpris // music
import Quickshell.Services.Pam // auth
import Quickshell.Services.Pipewire // sound
import Quickshell.Services.Polkit // UAC
import Quickshell.Services.SystemTray // tray
import Quickshell.Services.UPower // power
import Quickshell.Wayland // wayland
import Quickshell.Widgets // widgets
import Quickshell.WindowManager
import Quickshell.Io // Input Output
import QtQuick
import QtQuick.Layouts

// Import styles
import "Colors"
import "Settings"
import "Themes"

Scope {
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                property string activeColorTheme: "femme" // change this to whatever theme your heart desires :3

                readonly property var theme: Settings.theme.colors[activeColorTheme]
                
                id: barWindow
                required property var modelData

                screen: modelData
                anchors {
                    left: true
                    top: true
                    right: true
                }
                margins {
                    top: 10
                    left: 10
                    right: 10
                }
                color: "transparent"

                implicitWidth: barRow.implicitWidth
                implicitHeight: barRow.implicitHeight

                property real lastTrackPos: 0
                property bool mediaPopupOpen: false
                property real brightness: 0.5
                property bool osdPopped: false
                property bool bluetoothPopupOpen: false

                readonly property var activePlayer: {
                    const players = Mpris.players.values;
                    for (let i = 0; i < players.length; i++) {
                        if (players[i].playbackState === MprisPlaybackState.Playing) {
                            return players[i];
                        }
                    }
                    return players.length > 0 ? players[0] : null;
                }

                readonly property real trackRatio: (activePlayer && activePlayer.length > 0)
                    ? Math.max(0, Math.min(1, activePlayer.position / activePlayer.length))
                    : 0

                readonly property var sinkNode: Pipewire.defaultAudioSink
                readonly property var sinkAudio: sinkNode?.audio ?? null
                readonly property bool sinkMuted: sinkAudio?.muted ?? false
                readonly property real sinkVolume: sinkAudio?.volume ?? 0

                readonly property var micNode: Pipewire.defaultAudioSource
                readonly property var micAudio: micNode?.audio ?? null
                readonly property bool micMuted: micAudio?.muted ?? false
                readonly property real micVolume: micAudio?.volume ?? 0

                property bool isDrag: true

                property bool mobilePopupOpen: false
                property string mobileStatus: "No modem"
                property bool mobileConnected: false

                readonly property var btAdapter: Bluetooth.defaultAdapter
                
                // System data (placeholders to prank someone if the config doesn't load properly)
                property int cpuUsage: -1
                property int memUsage: -1
                property var lastCpuIdle: 0
                property var lastCpuTotal: 0

                PwObjectTracker {
                    objects: [ barWindow.sinkNode, barWindow.micNode ]
                }

                function setSinkVolume(val: real): void {
                    if (!sinkAudio) return;
                    sinkAudio.volume = Math.max(0, Math.min(1, val));
                }

                function toggleSinkMute(): void {
                    if (!sinkAudio) return;
                    sinkAudio.muted = !sinkAudio.muted;
                }

                function setMicVolume(val: real): void {
                    if (!micAudio) return;
                    micAudio.volume = Math.max(0, Math.min(1, val));
                }

                function toggleMicMute(): void {
                    if (!micAudio) return;
                    micAudio.muted = !micAudio.muted;
                }

                Timer {
                    id: osdTimer
                    interval: 1250
                    repeat: false
                    onTriggered: barWindow.osdPopped = false
                }

                function triggerOsd(): void {
                    barWindow.osdPopped = true;
                    osdTimer.restart();
                }

                Process {
                    id: readBrightnessProc
                    command: [ "brightnessctl", "-m" ]
                    running: true

                    stdout: SplitParser {
                        onRead: (line) => {
                            const parts = line.trim().split(",");
                            const draggingBright = (typeof brightDrag !== "undefined") && brightDrag.pressed;
                            if (parts.length >= 4 && !draggingBright) {
                                const pct = Number(parts[3].replace("%", ""));
                                if (!Number.isNaN(pct)) {
                                    const clamped = Math.max(0, Math.min(1, pct / 100));
                                    if (Math.abs(clamped - barWindow.brightness) > 0.005) {
                                        barWindow.brightness = clamped;
                                        barWindow.triggerOsd();
                                    }
                                }
                            }
                        }
                    }
                }

                Process {
                    id: writeBrightnessProc
                    onExited: () => barWindow.refreshBrightness()
                }

                Process {
                    id: cpuProc
                    command: ["sh", "-c", "head -1 /proc/stat"]
                    stdout: SplitParser {
                        onRead: data => {
                            if (!data) return
                            var p = data.trim().split(/\s+/)
                            var idle = parseInt(p[4]) + parseInt(p[5])
                            var total = p.slice(1, 8).reduce((a, b) => a + parseInt(b), 0)
                            if (lastCpuTotal > 0) {
                                cpuUsage = Math.round(100 * (1 - (idle - lastCpuIdle) / (total - lastCpuTotal)))
                            }
                            lastCpuTotal = total
                            lastCpuIdle = idle
                        }
                    }
                    Component.onCompleted: running = true
                }
                    
                Process {
                    id: memProc
                    command: ["sh", "-c", "free | grep Mem"]
                    stdout: SplitParser {
                        onRead: data => {
                            if (!data) return
                            var parts = data.trim().split(/\s+/)
                            var total = parseInt(parts[1]) || 1
                            var used = parseInt(parts[2]) || 0
                            memUsage = Math.round(100 * used / total)
                        }
                    }
                    Component.onCompleted: running = true
                } // ported from a earlier config, not MerryDesktop btw

                function refreshBrightness(): void {
                    readBrightnessProc.running = false;
                    readBrightnessProc.running = true;
                }

                function setBrightnessRatio(ratio: real): void {
                    const clamped = Math.max(0, Math.min(1, ratio));
                    const pct = Math.round(clamped * 100);
                    barWindow.brightness = clamped;
                    barWindow.triggerOsd();
                    writeBrightnessProc.running = false;
                    writeBrightnessProc.command = [ "brightnessctl", "set", pct + "%" ];
                    writeBrightnessProc.running = true;
                }

                Connections {
                    target: barWindow.sinkAudio
                    function onVolumeChanged() { barWindow.triggerOsd(); }
                    function onMutedChanged() { barWindow.triggerOsd(); }
                }

                Connections {
                    target: barWindow.micAudio
                    function onVolumeChanged() { barWindow.triggerOsd(); }
                    function onMutedChanged() { barWindow.triggerOsd(); }
                }

                property bool wifiPopupOpen: false
                
                readonly property var wifiDevice: {
                    const devs = Networking.devices?.values ?? [];
                    for (let i = 0; i < devs.length; i++) {
                        if (devs[i] && devs[i].scannerEnabled !== undefined) {
                            return devs[i];
                        }
                    }
                    return null;
                }
                
                readonly property string otherNetStatus: {
                    const devs = Networking.devices?.values ?? [];
                    for (let i = 0; i < devs.length; i++) {
                        const d = devs[i];
                        if (d && d !== wifiDevice && d.connected) {
                            return d.name || "Wired / Network connected";
                        }
                    }
                    return "No other active link";
                }
                
                Timer {
                    interval: 2000
                    running: true
                    repeat: true
                    onTriggered: {
                        cpuProc.running = true
                        memProc.running = true
                    }
                }

                property bool isEdgeHovered: false
                property bool isPillHovered: false
                property bool isDragging: false

                RowLayout {
                    id: barRow
                    spacing: 8

                    Rectangle {
                        id: workspacesPill
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: row.implicitWidth + 16
                        implicitHeight: row.implicitHeight + 12

                        RowLayout {
                            id: row
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: 10

                                Rectangle {
                                    id: wsItem
                                    readonly property int wsId: index + 1
                                    readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId)
                                    readonly property bool isActive: Hyprland.focusedWorkspace?.id === wsId

                                    color: isActive ? barWindow.theme.mainAccent : (ws ? barWindow.theme.brightAccent : "transparent")
                                    radius: Settings.layout.radius
                                    implicitWidth: Math.max(22, wsLabel.implicitWidth + 10)
                                    implicitHeight: Math.max(22, wsLabel.implicitHeight + 6)

                                    Text {
                                        id: wsLabel
                                        anchors.centerIn: parent
                                        text: wsItem.wsId
                                        color: wsItem.isActive
                                            ? barWindow.theme.brightAccent
                                            : (wsItem.ws ? barWindow.theme.mainAccent : barWindow.theme.dullAccent)
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                            italic: Settings.theme.text.isItalic
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsItem.wsId + " })")
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: timePill
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: clockBox.implicitWidth + 16
                        implicitHeight: clockBox.implicitHeight + 12

                        Process {
                            id: dateProc
                            command: ["date"]
                            running: true

                            stdout: StdioCollector {
                                onStreamFinished: taskbarClock.text = this.text.trim()
                            }
                        }

                        Timer {
                            interval: 1000
                            running: true
                            repeat: true
                            onTriggered: dateProc.running = true
                        }

                        Rectangle {
                            id: clockBox
                            anchors.centerIn: parent
                            color: barWindow.theme.brightAccent
                            radius: Settings.layout.radius
                            implicitWidth: taskbarClock.implicitWidth + 14
                            implicitHeight: taskbarClock.implicitHeight + 8

                            Text {
                                id: taskbarClock
                                anchors.centerIn: parent
                                color: barWindow.theme.mainAccent
                                font {
                                    family: Settings.theme.text.font
                                    pixelSize: Settings.theme.font.size
                                    bold: Settings.theme.text.isBold
                                    italic: Settings.theme.text.isItalic
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: connectionsPill
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: connectBox.implicitWidth + 16
                        implicitHeight: connectBox.implicitHeight + 12

                        Row {
                            id: connectBox
                            anchors.centerIn: parent
                            spacing: 5

                            Rectangle {
                                id: bluetoothBoxTaskbar
                                color: (barWindow.btAdapter?.enabled ?? false) ? barWindow.theme.mainAccent : barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: bluetoothTaskbar.implicitWidth + 14
                                implicitHeight: bluetoothTaskbar.implicitHeight + 8

                                Text {
                                    id: bluetoothTaskbar
                                    anchors.centerIn: parent
                                    color: (barWindow.btAdapter?.enabled ?? false) ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                    text: ""
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        barWindow.wifiPopupOpen = false;
                                        barWindow.bluetoothPopupOpen = !barWindow.bluetoothPopupOpen;
                                    }
                                }
                            }

                            Rectangle {
                                id: wifiBoxTaskbar
                                color: Networking.wifiEnabled
                                    ? barWindow.theme.mainAccent
                                    : barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: wifiTaskbar.implicitWidth + 14
                                implicitHeight: wifiTaskbar.implicitHeight + 8

                                Text {
                                    id: wifiTaskbar
                                    anchors.centerIn: parent
                                    color: Networking.wifiEnabled
                                        ? barWindow.theme.brightAccent
                                        : barWindow.theme.mainAccent
                                    text: Networking.wifiEnabled ? "󰤨" : "󰤭"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        barWindow.bluetoothPopupOpen = false;
                                        barWindow.wifiPopupOpen = !barWindow.wifiPopupOpen;
                                    }
                                }
                            }

                            Rectangle {
                                id: mobileBoxTaskbar
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: mobileTaskbar.implicitWidth + 14
                                implicitHeight: mobileTaskbar.implicitHeight + 8

                                Text {
                                    id: mobileTaskbar
                                    anchors.centerIn: parent
                                    color: barWindow.theme.mainAccent
                                    text: ""
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        barWindow.bluetoothPopupOpen = false;
                                        barWindow.wifiPopupOpen = false;
                                        barWindow.mobilePopupOpen = !barWindow.mobilePopupOpen;
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: osdPill
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: osdContainer.implicitWidth + 16
                        implicitHeight: osdContainer.implicitHeight + 12

                        RowLayout {
                            id: osdContainer
                            anchors.centerIn: parent
                            spacing: 6
                        
                            // --- Volume ---
                            RowLayout {
                                id: volumeGroup
                                spacing: 6
                        
                                HoverHandler {
                                    id: volumeGroupHover
                                    onHoveredChanged: {
                                        if (hovered) barWindow.triggerOsd();
                                    }
                                }
                        
                                Rectangle {
                                    id: volumeOsdTaskbar
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    color: barWindow.theme.brightAccent
                                    radius: Settings.layout.radius
                        
                                    Text {
                                        id: volumeOsdButtonTaskbar
                                        anchors.centerIn: parent
                                        font.family: Settings.theme.text.font
                                        font.pixelSize: Settings.theme.font.size
                                        text: barWindow.sinkMuted ? "󰝟" : ""
                                        color: barWindow.sinkMuted ? barWindow.theme.dullAccent : barWindow.theme.mainAccent
                                    }
                        
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            barWindow.toggleSinkMute();
                                            barWindow.triggerOsd();
                                        }
                                    }
                                }
                        
                                Item {
                                    readonly property bool showSlider:
                                        volumeGroupHover.hovered || barWindow.osdPopped || sinkDrag.pressed
                        
                                    visible: showSlider
                                    opacity: showSlider ? 1 : 0
                                    Layout.preferredWidth: showSlider ? 90 : 0
                                    Layout.preferredHeight: 26
                        
                                    Behavior on opacity {
                                        NumberAnimation { duration: 140 }
                                    }
                        
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 8
                                        radius: height / 2
                                        color: barWindow.theme.brightAccent
                        
                                        Rectangle {
                                            anchors {
                                                left: parent.left
                                                top: parent.top
                                                bottom: parent.bottom
                                            }
                                            width: parent.width * (sinkDrag.pressed ? sinkDrag.dragRatio : barWindow.sinkVolume)
                                            radius: parent.radius
                                            color: barWindow.sinkMuted ? barWindow.theme.dullAccent : barWindow.theme.mainAccent
                                        }
                        
                                        MouseArea {
                                            id: sinkDrag
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            property real dragRatio: barWindow.sinkVolume
                        
                                            function updateFromX(xPos: real): void {
                                                const ratio = Math.max(0, Math.min(1, xPos / width));
                                                dragRatio = ratio;
                                                barWindow.setSinkVolume(ratio);
                                            }
                        
                                            onEntered: barWindow.triggerOsd()
                                            onPressed: (mouse) => {
                                                barWindow.isDragging = true;
                                                updateFromX(mouse.x);
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (pressed) updateFromX(mouse.x);
                                            }
                                            onReleased: () => barWindow.isDragging = false
                                            onCanceled: () => barWindow.isDragging = false
                                        }
                                    }
                                }
                            }
                        
                            // --- Mic ---
                            RowLayout {
                                id: micGroup
                                spacing: 6
                        
                                HoverHandler {
                                    id: micGroupHover
                                    onHoveredChanged: {
                                        if (hovered) barWindow.triggerOsd();
                                    }
                                }
                        
                                Rectangle {
                                    id: micOsdTaskbar
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    color: barWindow.theme.brightAccent
                                    radius: Settings.layout.radius
                        
                                    Text {
                                        anchors.centerIn: parent
                                        font.family: Settings.theme.text.font
                                        font.pixelSize: Settings.theme.font.size
                                        text: barWindow.micMuted ? "" : ""
                                        color: barWindow.micMuted ? barWindow.theme.dullAccent : barWindow.theme.mainAccent
                                    }
                        
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            barWindow.toggleMicMute();
                                            barWindow.triggerOsd();
                                        }
                                    }
                                }
                        
                                Item {
                                    readonly property bool showSlider:
                                        micGroupHover.hovered || barWindow.osdPopped || micDrag.pressed
                        
                                    visible: showSlider
                                    opacity: showSlider ? 1 : 0
                                    Layout.preferredWidth: showSlider ? 90 : 0
                                    Layout.preferredHeight: 26
                        
                                    Behavior on opacity {
                                        NumberAnimation { duration: 140 }
                                    }
                        
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 8
                                        radius: height / 2
                                        color: barWindow.theme.brightAccent
                        
                                        Rectangle {
                                            anchors {
                                                left: parent.left
                                                top: parent.top
                                                bottom: parent.bottom
                                            }
                                            width: parent.width * (micDrag.pressed ? micDrag.dragRatio : barWindow.micVolume)
                                            radius: parent.radius
                                            color: barWindow.micMuted ? barWindow.theme.dullAccent : barWindow.theme.mainAccent
                                        }
                        
                                        MouseArea {
                                            id: micDrag
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            property real dragRatio: barWindow.micVolume
                        
                                            function updateFromX(xPos: real): void {
                                                const ratio = Math.max(0, Math.min(1, xPos / width));
                                                dragRatio = ratio;
                                                barWindow.setMicVolume(ratio);
                                            }
                        
                                            onEntered: barWindow.triggerOsd()
                                            onPressed: (mouse) => {
                                                barWindow.isDragging = true;
                                                updateFromX(mouse.x);
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (pressed) updateFromX(mouse.x);
                                            }
                                            onReleased: () => barWindow.isDragging = false
                                            onCanceled: () => barWindow.isDragging = false
                                        }
                                    }
                                }
                            }
                        
                            // --- Brightness ---
                            RowLayout {
                                id: brightGroup
                                spacing: 6
                        
                                HoverHandler {
                                    id: brightGroupHover
                                    onHoveredChanged: {
                                        if (hovered) barWindow.triggerOsd();
                                    }
                                }
                        
                                Rectangle {
                                    id: brightnessOsdTaskbar
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    color: barWindow.theme.brightAccent
                                    radius: Settings.layout.radius
                        
                                    Text {
                                        anchors.centerIn: parent
                                        font.family: Settings.theme.text.font
                                        font.pixelSize: Settings.theme.font.size
                                        text: "󰃠"
                                        color: barWindow.theme.mainAccent
                                    }
                        
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: barWindow.triggerOsd()
                                    }
                                }
                        
                                Item {
                                    readonly property bool showSlider:
                                        brightGroupHover.hovered || barWindow.osdPopped || brightDrag.pressed
                        
                                    visible: showSlider
                                    opacity: showSlider ? 1 : 0
                                    Layout.preferredWidth: showSlider ? 90 : 0
                                    Layout.preferredHeight: 26
                        
                                    Behavior on opacity {
                                        NumberAnimation { duration: 140 }
                                    }
                        
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        height: 8
                                        radius: height / 2
                                        color: barWindow.theme.brightAccent
                        
                                        Rectangle {
                                            anchors {
                                                left: parent.left
                                                top: parent.top
                                                bottom: parent.bottom
                                            }
                                            width: parent.width * (brightDrag.pressed ? brightDrag.dragRatio : barWindow.brightness)
                                            radius: parent.radius
                                            color: barWindow.theme.mainAccent
                                        }
                        
                                        MouseArea {
                                            id: brightDrag
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            property real dragRatio: barWindow.brightness
                        
                                            function updateFromX(xPos: real): void {
                                                const ratio = Math.max(0, Math.min(1, xPos / width));
                                                dragRatio = ratio;
                                                barWindow.setBrightnessRatio(ratio);
                                            }
                        
                                            onEntered: barWindow.triggerOsd()
                                            onPressed: (mouse) => {
                                                barWindow.isDragging = true;
                                                updateFromX(mouse.x);
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (pressed) updateFromX(mouse.x);
                                            }
                                            onReleased: () => barWindow.isDragging = false
                                            onCanceled: () => barWindow.isDragging = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: musicOsdContainer.implicitWidth + 16
                        implicitHeight: musicOsdContainer.implicitHeight + 12
                        RowLayout {
                            id: musicOsdContainer
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: musicOsdTaskbarIcon.implicitWidth + 14
                                implicitHeight: musicOsdTaskbarIcon.implicitHeight + 8
                                Text {
                                    id: musicOsdTaskbarIcon
            						anchors.centerIn: parent				
                                    font.family: Settings.theme.text.font
                                    font.pixelSize: Settings.theme.font.size
            						text: ""
            						color: barWindow.theme.mainAccent
            					}
            					MouseArea {
            						anchors.fill: parent
            						cursorShape: Qt.PointingHandCursor
            						onClicked: {
            							dockRoot.mediaPopupOpen = !dockRoot.mediaPopupOpen;
            							dockRoot.triggerOsd();
            						}
            					}
                            }
                            Rectangle {
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: musicOsdArtistTaskbar.implicitWidth + 14
                                implicitHeight: musicOsdArtistTaskbar.implicitHeight + 8
                                Text {
                                    id: musicOsdArtistTaskbar
                                    anchors.centerIn: parent				
                                    font.family: Settings.theme.text.font
                                    font.pixelSize: Settings.theme.font.size
                              		color: barWindow.theme.mainAccent
                                    text: barWindow.activePlayer?.trackArtist || "Unknown Artist"
                                    font.italic: Settings.theme.text.isItalic
                                    font.bold: Settings.theme.text.isBold
                                }
                            }
                            Rectangle {
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: musicOsdTrackTaskbar.implicitWidth + 14
                                implicitHeight: musicOsdTrackTaskbar.implicitHeight + 8
                                Text {
                                    id: musicOsdTrackTaskbar
                                    anchors.centerIn: parent				
                                    font.family: Settings.theme.text.font
                                    font.pixelSize: Settings.theme.font.size
                              		color: barWindow.theme.mainAccent
                                    text: barWindow.activePlayer?.trackTitle || "Nothing playing"
                                    font.italic: Settings.theme.text.isItalic
                                    font.bold: Settings.theme.text.isBold
                                }
                            }
                        }
                    }
                    Rectangle {
                        id: resourcePill
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: resourceContainerTaskbar.implicitWidth + 16
                        implicitHeight: resourceContainerTaskbar.implicitHeight + 12
                    
                        RowLayout {
                            id: resourceContainerTaskbar
                            anchors.centerIn: parent
                            spacing: 6
                    
                            Rectangle {
                                id: cpuContainerTaskbar
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: cpuLabel.implicitWidth + 14
                                implicitHeight: cpuLabel.implicitHeight + 8
                    
                                Text {
                                    id: cpuLabel
                                    anchors.centerIn: parent
                                    color: barWindow.theme.mainAccent
                                    font {
                                        family: Settings.theme.text.font
                                        pixelSize: Settings.theme.font.size
                                        bold: Settings.theme.text.isBold
                                        italic: Settings.theme.text.isItalic
                                    }
                                    text: ` CPU: ${cpuUsage}%` //" CPU: "
                                }
                            }
                            Rectangle {
                                id: memContainerTaskbar
                                color: barWindow.theme.brightAccent
                                radius: Settings.layout.radius
                                implicitWidth: memLabel.implicitWidth + 14
                                implicitHeight: memLabel.implicitHeight + 8
                    
                                Text {
                                    id: memLabel
                                    anchors.centerIn: parent
                                    color: barWindow.theme.mainAccent
                                    font {
                                        family: Settings.theme.text.font
                                        pixelSize: Settings.theme.font.size
                                        bold: Settings.theme.text.isBold
                                        italic: Settings.theme.text.isItalic
                                    }
                                    text: ` RAM: ${memUsage}%`
                                }
                            }
                        }
                    }
                }
                PopupWindow {
                    id: bluetoothOsdPopup
                    visible: barWindow.bluetoothPopupOpen
                    color: "transparent"
                
                    implicitWidth: bluetoothPopupCard.implicitWidth
                    implicitHeight: bluetoothPopupCard.implicitHeight + 12
                
                    anchor {
                        item: bluetoothBoxTaskbar
                        edges: Edges.Bottom | Edges.Left
                        gravity: Edges.Bottom | Edges.Right
                        adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX
                        margins.top: 10
                        margins.left: -8
                    }
                
                    onVisibleChanged: {
                        if (visible) {
                            anchor.updateAnchor();
                        }
                    }
                
                    Rectangle {
                        id: bluetoothPopupCard
                        y: 10
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: Math.max(220, btLayout.implicitWidth + 24)
                        implicitHeight: btLayout.implicitHeight + 24
                
                        ColumnLayout {
                            id: btLayout
                            x: 12
                            y: 12
                            spacing: 8
                            RowLayout {
                                // anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6

                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: barWindow.theme.brightAccent
                                    implicitWidth: btTitle.implicitWidth + 14
                                    implicitHeight: btTitle.implicitHeight + 8
                
                                    Text {
                                        id: btTitle
                                        anchors.centerIn: parent
                                        color: barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: "Bluetooth"
                                    }
                                }
                                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: (barWindow.btAdapter?.enabled ?? false)
                                        ? barWindow.theme.mainAccent
                                        : barWindow.theme.brightAccent
                                    implicitWidth: powerText.implicitWidth + 14
                                    implicitHeight: powerText.implicitHeight + 8

                                    Text {
                                        id: powerText
                                        color: (barWindow.btAdapter?.enabled ?? false) ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        anchors.centerIn: parent
                                        text: (barWindow.btAdapter?.enabled ?? false) ? "On" : "Off"
                                    }
                                    
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: barWindow.btAdapter !== null
                                        onClicked: barWindow.btAdapter.enabled = !barWindow.btAdapter.enabled
                                    }
                                }
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: (barWindow.btAdapter?.discovering ?? false) ? barWindow.theme.mainAccent : barWindow.theme.brightAccent
                                    implicitWidth: scanText.implicitWidth + 14
                                    implicitHeight: scanText.implicitHeight + 8
                
                                    Text {
                                        id: scanText
                                        anchors.centerIn: parent
                                        color: (barWindow.btAdapter?.discovering ?? false) ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: (barWindow.btAdapter?.discovering ?? false) ? "Stop" : "Scan"
                                    }
                
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: barWindow.btAdapter !== null
                                        onClicked: barWindow.btAdapter.discovering = !barWindow.btAdapter.discovering
                                    }
                                }
                            }
                
                            ColumnLayout {
                                spacing: 4
                
                                Repeater {
                                    model: barWindow.btAdapter?.devices ?? null
                
                                    delegate: Rectangle {
                                        required property var modelData
                                        radius: Settings.layout.radius
                                        color: modelData.connected ? barWindow.theme.mainAccent : barWindow.theme.brightAccent
                                        Layout.fillWidth: true
                                        implicitWidth: Math.max(196, devRow.implicitWidth + 16)
                                        implicitHeight: devRow.implicitHeight + 8
                
                                        RowLayout {
                                            id: devRow
                                            anchors.centerIn: parent
                                            spacing: 8
                
                                            Text {
                                                color: modelData.connected ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                                font {
                                                    family: Settings.theme.text.font
                                                    pixelSize: Settings.theme.font.size
                                                }
                                                text: modelData.name || modelData.deviceName || modelData.address
                                            }
                
                                            Text {
                                                color: modelData.connected ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                                font {
                                                    family: Settings.theme.text.font
                                                    pixelSize: Settings.theme.font.size
                                                    bold: Settings.theme.text.isBold
                                                }
                                                text: modelData.connected ? "~ Disconnect" : "~ Connect"
                                            }
                                        }
                
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.connected) {
                                                    modelData.disconnect();
                                                } else {
                                                    modelData.connect();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                // Inside barWindow (alongside bluetoothOsdPopup):
                PopupWindow {
                    id: wifiOsdPopup
                    visible: barWindow.wifiPopupOpen
                    color: "transparent"
                
                    implicitWidth: wifiPopupCard.implicitWidth
                    implicitHeight: wifiPopupCard.implicitHeight + 12
                
                    anchor {
                        item: wifiBoxTaskbar
                        edges: Edges.Bottom | Edges.Left
                        gravity: Edges.Bottom | Edges.Right
                        adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX
                        margins.top: 12
                    }
                
                    onVisibleChanged: {
                        if (visible) {
                            anchor.updateAnchor();
                        }
                    }
                
                    Rectangle {
                        id: wifiPopupCard
                        y: 12
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: Math.max(240, wifiLayout.implicitWidth + 24)
                        implicitHeight: wifiLayout.implicitHeight + 24
                
                        ColumnLayout {
                            id: wifiLayout
                            x: 12
                            y: 12
                            spacing: 8
                
                            RowLayout {
                                spacing: 6
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: barWindow.theme.brightAccent
                                    implicitWidth: wifiTitle.implicitWidth + 14
                                    implicitHeight: wifiTitle.implicitHeight + 8
                
                                    Text {
                                        id: wifiTitle
                                        anchors.centerIn: parent
                                        color: barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: "Wi-Fi"
                                    }
                                }
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: Networking.wifiEnabled
                                        ? barWindow.theme.mainAccent
                                        : barWindow.theme.brightAccent
                                    implicitWidth: wifiPowerText.implicitWidth + 14
                                    implicitHeight: wifiPowerText.implicitHeight + 8
                
                                    Text {
                                        id: wifiPowerText
                                        anchors.centerIn: parent
                                        color: Networking.wifiEnabled
                                            ? barWindow.theme.brightAccent
                                            : barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: Networking.wifiEnabled ? "On" : "Off"
                                    }
                
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                                    }
                                }
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: (barWindow.wifiDevice?.scannerEnabled ?? false) ? barWindow.theme.mainAccent : barWindow.theme.brightAccent
                                    implicitWidth: wifiScanText.implicitWidth + 14
                                    implicitHeight: wifiScanText.implicitHeight + 8
                
                                    Text {
                                        id: wifiScanText
                                        anchors.centerIn: parent
                                        color: (barWindow.wifiDevice?.scannerEnabled ?? false) ? barWindow.theme.brightAccent : barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: (barWindow.wifiDevice?.scannerEnabled ?? false) ? "Scanning" : "Scan"
                                    }
                
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: barWindow.wifiDevice !== null
                                        onClicked: barWindow.wifiDevice.scannerEnabled = !barWindow.wifiDevice.scannerEnabled
                                    }
                                }
                            }
                
                            Rectangle {
                                radius: Settings.layout.radius
                                color: barWindow.theme.brightAccent
                                Layout.fillWidth: true
                                implicitHeight: otherNetLabel.implicitHeight + 8
                
                                Text {
                                    id: otherNetLabel
                                    anchors.centerIn: parent
                                    color: barWindow.theme.mainAccent
                                    font {
                                        family: Settings.theme.text.font
                                        pixelSize: Settings.theme.font.size
                                    }
                                    text: barWindow.otherNetStatus
                                }
                            }
                
                            ColumnLayout {
                                spacing: 4
                
                                Repeater {
                                    model: barWindow.wifiDevice?.networks ?? null
                
                                    delegate: Rectangle {
                                        required property var modelData
                                        radius: Settings.layout.radius
                                        color: barWindow.theme.brightAccent
                                        Layout.fillWidth: true
                                        implicitWidth: Math.max(216, netRow.implicitWidth + 16)
                                        implicitHeight: netRow.implicitHeight + 8
                
                                        RowLayout {
                                            id: netRow
                                            anchors.centerIn: parent
                                            spacing: 8
                
                                            Text {
                                                color: barWindow.theme.mainAccent
                                                font {
                                                    family: Settings.theme.text.font
                                                    pixelSize: Settings.theme.font.size
                                                }
                                                text: modelData.name || "Hidden network"
                                            }
                
                                            Text {
                                                color: barWindow.theme.mainAccent
                                                font {
                                                    family: Settings.theme.text.font
                                                    pixelSize: Settings.theme.font.size
                                                    bold: Settings.theme.text.isBold
                                                }
                                                text: modelData.connected ? "Disconnect" : "Connect"
                                            }
                                        }
                
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.connected) {
                                                    modelData.disconnect();
                                                } else {
                                                    modelData.connect();
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                // Inside barWindow (alongside bluetoothOsdPopup and wifiOsdPopup):
                PopupWindow {
                    id: mobileOsdPopup
                    visible: barWindow.mobilePopupOpen
                    color: "transparent"
                
                    implicitWidth: mobilePopupCard.implicitWidth
                    implicitHeight: mobilePopupCard.implicitHeight + 12
                
                    anchor {
                        item: mobileBoxTaskbar
                        edges: Edges.Bottom | Edges.Left
                        gravity: Edges.Bottom | Edges.Right
                        adjustment: PopupAdjustment.FlipY | PopupAdjustment.SlideX
                        margins.top: 12
                    }
                
                    onVisibleChanged: {
                        if (visible) {
                            anchor.updateAnchor();
                        }
                    }
                
                    Rectangle {
                        id: mobilePopupCard
                        y: 12
                        color: barWindow.theme.lightAccent
                        radius: Settings.layout.radius
                        implicitWidth: Math.max(200, mobileLayout.implicitWidth + 24)
                        implicitHeight: mobileLayout.implicitHeight + 24
                
                        ColumnLayout {
                            id: mobileLayout
                            x: 12
                            y: 12
                            spacing: 8
                
                            RowLayout {
                                spacing: 6
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: barWindow.theme.brightAccent
                                    implicitWidth: mobileTitle.implicitWidth + 14
                                    implicitHeight: mobileTitle.implicitHeight + 8
                
                                    Text {
                                        id: mobileTitle
                                        anchors.centerIn: parent
                                        color: barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: "Mobile"
                                    }
                                }
                
                                Rectangle {
                                    radius: Settings.layout.radius
                                    color: barWindow.mobileConnected
                                        ? barWindow.theme.mainAccent
                                        : barWindow.theme.brightAccent
                                    implicitWidth: mobileToggleLabel.implicitWidth + 14
                                    implicitHeight: mobileToggleLabel.implicitHeight + 8
                
                                    Text {
                                        id: mobileToggleLabel
                                        anchors.centerIn: parent
                                        color: barWindow.mobileConnected
                                            ? barWindow.theme.brightAccent
                                            : barWindow.theme.mainAccent
                                        font {
                                            family: Settings.theme.text.font
                                            pixelSize: Settings.theme.font.size
                                            bold: Settings.theme.text.isBold
                                        }
                                        text: barWindow.mobileConnected ? "Connected" : "Disconnected"
                                    }
                                }
                            }
                
                            Rectangle {
                                radius: Settings.layout.radius
                                color: barWindow.theme.brightAccent
                                Layout.fillWidth: true
                                implicitHeight: mobileStatusText.implicitHeight + 8
                
                                Text {
                                    id: mobileStatusText
                                    anchors.centerIn: parent
                                    color: barWindow.theme.mainAccent
                                    font {
                                        family: Settings.theme.text.font
                                        pixelSize: Settings.theme.font.size
                                    }
                                    text: barWindow.mobileStatus
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}