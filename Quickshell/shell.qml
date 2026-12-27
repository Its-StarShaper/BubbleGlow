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

Scope {
    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: bar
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
            
                RowLayout {
                    id: barRow
                    spacing: 8
            
                    Rectangle {
                        id: pill
                        color: Settings.theme.colors.primary.lightAccent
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
            
                                    color: isActive ? Settings.theme.colors.primary.brightAccent : (ws ? Settings.theme.colors.primary.mainAccent : "transparent")
                                    radius: Settings.layout.radius
                                    implicitWidth: Math.max(22, wsLabel.implicitWidth + 10)
                                    implicitHeight: Math.max(22, wsLabel.implicitHeight + 6)
            
                                    Text {
                                        id: wsLabel
                                        anchors.centerIn: parent
                                        text: wsItem.wsId
                                        color: wsItem.isActive
                                            ? Settings.theme.colors.primary.mainAccent
                                            : (wsItem.ws ? Settings.theme.colors.primary.brightAccent : Settings.theme.colors.primary.dullAccent)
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
                                        onClicked: Hyprland.dispatch("workspace " + wsItem.wsId)
                                    }
                                }
                            }
                        }
                    }
            
                    Rectangle {
                        id: centerPill
                        color: Colors.lightAccent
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
                            color: Settings.theme.colors.primary.brightAccent
                            radius: Settings.layout.radius
                            implicitWidth: taskbarClock.implicitWidth + 14
                            implicitHeight: taskbarClock.implicitHeight + 8
            
                            Text {
                                id: taskbarClock
                                anchors.centerIn: parent
                                color: Settings.theme.colors.primary.mainAccent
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
                        
                    }
                }
            }
        }
    }
}