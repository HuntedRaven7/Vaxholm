import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
  PanelWindow {
    anchors {
      top: true
      left: true
      right: true
    }
    implicitHeight: 32
    color: "#11111b"

    Process {
      id: clock
      command: ["date", "+%a %d %b %H:%M"]
      running: true
      stdout: StdioCollector {
        onStreamFinished: clockText.text = text.trim()
      }
    }

    Timer {
      interval: 60000
      running: true
      repeat: true
      onTriggered: {
        clock.running = false
        clock.running = true
      }
    }

    Process {
      id: launcher
      command: ["rofi", "-show", "drun"]
    }

    Row {
      anchors.fill: parent
      anchors.margins: 6
      spacing: 16

      Text {
        text: "Launcher"
        color: "#cdd6f4"
        anchors.verticalCenter: parent.verticalCenter
        MouseArea {
          anchors.fill: parent
          onClicked: launcher.running = true
        }
      }

      Text {
        id: clockText
        text: "--:--"
        color: "#cdd6f4"
        anchors.verticalCenter: parent.verticalCenter
      }
    }
  }
}
