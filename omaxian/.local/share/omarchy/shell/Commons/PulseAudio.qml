pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "AudioNodesModel.js" as Model

// Active sink ports via pactl, not Quickshell.Services.Pipewire. This port
// already drives audio from pactl because that module is a type-only stub.
// UntypedInput.qml keeps its own pactl subscribe; this singleton only tracks
// which port each sink is on so labels and headphone glyphs can follow a
// jack change.
Singleton {
  id: root

  property string defaultSinkName: ""
  readonly property var defaultPort: defaultSinkName ? ports[defaultSinkName] : undefined
  property var ports: ({})
  property real subscribedAt: 0
  property int quickExits: 0

  signal sourceChanged
  signal connected

  function portFor(node) {
    return node && node.name ? ports[node.name] : undefined
  }

  Process {
    id: events
    command: ["setpriv", "--pdeathsig", "TERM", "pactl", "subscribe"]
    environment: ({ LC_ALL: "C" })
    onStarted: {
      root.subscribedAt = Date.now()
      refresh.restart()
      root.connected()
    }
    onExited: {
      refresh.stop()
      snapshot.running = false
      defaultSink.running = false
      root.ports = {}
      root.defaultSinkName = ""
      root.quickExits = Date.now() - root.subscribedAt < 1000 ? root.quickExits + 1 : 0
      reconnect.interval = Math.min(60000, 2000 * Math.pow(2, Math.max(0, root.quickExits - 4)))
      reconnect.start()
    }
    stdout: SplitParser {
      onRead: function(line) {
        if (line.indexOf(" on source #") !== -1) root.sourceChanged()
        if (line.indexOf(" on sink #") !== -1 || line.indexOf(" on card #") !== -1 || line.indexOf(" on server") !== -1) refresh.restart()
      }
    }
  }

  Timer {
    id: reconnect
    onTriggered: events.running = true
  }

  // A route change and a volume adjustment can both emit a sink event.
  // Fold a burst of events into one read, including an event during a read.
  Timer {
    id: refresh
    interval: 150
    onTriggered: {
      if (snapshot.running || defaultSink.running) restart()
      else {
        snapshot.running = true
        defaultSink.running = true
      }
    }
  }

  Process {
    id: snapshot
    command: ["pactl", "-f", "json", "list", "sinks"]
    environment: ({ LC_ALL: "C" })
    stdout: StdioCollector {
      id: snapshotOutput
      waitForEnd: true
    }
    onExited: function(exitCode) {
      root.ports = exitCode === 0 && events.running ? Model.parseSinkPorts(snapshotOutput.text) : {}
    }
  }

  Process {
    id: defaultSink
    command: ["pactl", "get-default-sink"]
    environment: ({ LC_ALL: "C" })
    stdout: StdioCollector {
      id: defaultSinkOutput
      waitForEnd: true
    }
    onExited: function(exitCode) {
      root.defaultSinkName = exitCode === 0 ? String(defaultSinkOutput.text || "").trim() : ""
    }
  }

  Component.onCompleted: events.running = true
}
