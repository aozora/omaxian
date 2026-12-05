// Panel.qml — omaxian.dock
// This is a stripped down port of https://github.com/rosakodu/omarchy-dock
// -------------------------------------------------------------------------------

import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Services
import qs.Ui
import "Model.js" as Model

// Persistent bottom dock. One PanelWindow per screen.
// Appearance: theme `dock.toml` ← user `~/.config/omarchy/dock.toml`
// (legacy `dock-settings.json` still overlays if no user toml yet).
Item {
  id: root

  property string omarchyPath: ""
  property var shell: null
  property var manifest: null

  readonly property var appLibrary: root.shell ? root.shell.appLibrary : null
  readonly property string home: Quickshell.env("HOME")
  readonly property string themeDockPath: home + "/.local/state/omarchy/current/theme/dock.toml"
  readonly property string userDockPath: home + "/.config/omarchy/dock.toml"
  readonly property string legacyJsonPath: home + "/.config/omarchy/dock-settings.json"

  property var themeSparse: ({})
  property var userSparse: ({})
  property var legacySparse: ({})

  readonly property var settings: Model.mergeSettings(
    root.themeSparse,
    Object.keys(root.userSparse).length ? root.userSparse : root.legacySparse
  )

  property var pinned: []
  property bool editMode: false
  // Same inactive-output filter as plugins/bar/Bar.qml — Qt keeps a screen for
  // a lid-closed / CRTC-off panel, and a dock there is useless / off-screen.
  property var activeOutputNames: []

  // Resolved appearance (from merged settings).
  readonly property bool fullWidth: settings.fullWidth
  readonly property bool hoverAnimation: settings.hoverAnimation
  readonly property string background: settings.background
  readonly property real backgroundOpacity: settings.opacity
  readonly property int iconSize: settings.iconSize
  readonly property real hoverScale: settings.hoverScale
  readonly property int cornerRadius: settings.cornerRadius
  readonly property int islandGap: settings.islandGap
  readonly property string runningIndicator: settings.runningIndicator
  readonly property string visibility: settings.visibility
  // Whether the dock can leave the screen at all.
  readonly property bool autoHide: visibility !== "always"
  // Thickness around icons; scales with configured icon size.
  readonly property int dockSize: iconSize + Style.space(20)
  readonly property int reservedHeight: dockSize + islandGap * 2

  readonly property color pillFill: root.background !== ""
    ? Style.colorFromHex(root.background, Commons.Color.bar.background)
    : Commons.Color.bar.background

  property int dockHoverCount: 0
  readonly property bool dockHovered: dockHoverCount > 0
  property bool hideHold: false

  // Hover, the hide delay or edit mode keep a hiding dock out.
  readonly property bool heldOut: editMode || dockHovered || hideHold
  // The dock sits at the bottom, and moves to the top while the bar is there.
  readonly property bool atTop: !!(root.shell && root.shell.bar && root.shell.bar.position === "bottom")

  // Whether the workspace showing on this screen has a window on it.
  function screenOccupied(screenName) {
    var workspaces = I3.workspaces.values
    for (var i = 0; i < workspaces.length; i++) {
      var workspace = workspaces[i]
      if (!workspace.active || !workspace.monitor || workspace.monitor.name !== screenName) continue
      return I3Windows.windows.some(function(win) { return win.workspace === workspace.name })
    }
    return false
  }

  function setDockHovered(on) {
    if (on) {
      dockHoverCount++
      hideHold = false
      hideTimer.stop()
    } else {
      dockHoverCount = Math.max(0, dockHoverCount - 1)
      if (autoHide && !editMode && dockHoverCount === 0) {
        hideHold = true
        hideTimer.restart()
      }
    }
  }

  Timer {
    id: hideTimer
    interval: 500
    onTriggered: root.hideHold = false
  }

  onEditModeChanged: {
    if (editMode) {
      hideHold = false
      hideTimer.stop()
    } else if (autoHide && !dockHovered) {
      hideHold = true
      hideTimer.restart()
    }
  }

  onAutoHideChanged: {
    if (!autoHide) {
      hideHold = false
      hideTimer.stop()
    }
  }

  readonly property var dockItems: Model.buildDockItems(
    root.pinned,
    I3Windows.windows,
    root.appLibrary ? root.appLibrary.sortedEntries("") : []
  )

  readonly property string pinnedPath: root.home + "/.config/omarchy/dock-pinned.json"
  property string pinnedReadBuf: ""
  property string themeDockReadBuf: ""
  property string userDockReadBuf: ""
  property string legacyJsonReadBuf: ""

  function persistPinned() {
    // Write hardening is separate — keep FileView.setText for saves.
    pinnedFile.setText(Model.serializePinned(root.pinned))
  }

  function togglePinned(appId) {
    root.pinned = Model.togglePinned(root.pinned, appId)
    root.persistPinned()
  }

  function launchOrFocus(item) {
    if (item.running && item.windows.length > 0) {
      var target = item.windows[0]
      for (var i = 0; i < item.windows.length; i++) {
        if (item.windows[i].focused) {
          target = item.windows[i]
          break
        }
      }
      I3Windows.focusWindow(target.conId)
      return
    }
    if (root.appLibrary && item.entry)
      root.appLibrary.launch(item.entry)
  }

  function reloadPinnedFile() {
    if (pinnedReadProc.running) {
      pinnedReadProc.signal(15)
      pinnedReadKill.start()
    }
    root.pinnedReadBuf = ""
    pinnedReadProc.command = [
      "/usr/bin/python3", "-I", "-S",
      Quickshell.shellDir + "/scripts/safe-read.py",
      "65536", root.pinnedPath
    ]
    pinnedReadProc.running = true
  }

  function reloadThemeDockFile() {
    if (themeDockReadProc.running) {
      themeDockReadProc.signal(15)
      themeDockReadKill.start()
    }
    root.themeDockReadBuf = ""
    themeDockReadProc.command = [
      "/usr/bin/python3", "-I", "-S",
      Quickshell.shellDir + "/scripts/safe-read.py",
      "65536", root.themeDockPath
    ]
    themeDockReadProc.running = true
  }

  function reloadUserDockFile() {
    if (userDockReadProc.running) {
      userDockReadProc.signal(15)
      userDockReadKill.start()
    }
    root.userDockReadBuf = ""
    userDockReadProc.command = [
      "/usr/bin/python3", "-I", "-S",
      Quickshell.shellDir + "/scripts/safe-read.py",
      "65536", root.userDockPath
    ]
    userDockReadProc.running = true
  }

  function reloadLegacyJsonFile() {
    if (legacyJsonReadProc.running) {
      legacyJsonReadProc.signal(15)
      legacyJsonReadKill.start()
    }
    root.legacyJsonReadBuf = ""
    legacyJsonReadProc.command = [
      "/usr/bin/python3", "-I", "-S",
      Quickshell.shellDir + "/scripts/safe-read.py",
      "65536", root.legacyJsonPath
    ]
    legacyJsonReadProc.running = true
  }

  // Watcher + write only — bytes come from safe-read.py.
  FileView {
    id: pinnedFile
    path: root.pinnedPath
    preload: false
    blockAllReads: true
    watchChanges: false
    atomicWrites: true
    printErrors: false
  }

  FileView {
    id: themeDockFile
    path: root.themeDockPath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: root.reloadThemeDockFile()
  }

  FileView {
    id: userDockFile
    path: root.userDockPath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: root.reloadUserDockFile()
  }

  FileView {
    id: legacyJsonFile
    path: root.legacyJsonPath
    preload: false
    blockAllReads: true
    watchChanges: true
    printErrors: false
    onFileChanged: root.reloadLegacyJsonFile()
  }

  Process {
    id: pinnedReadProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.pinnedReadBuf += String(chunk || "")
        if (root.pinnedReadBuf.length > 65536) {
          pinnedReadProc.signal(15)
          pinnedReadKill.start()
          root.pinnedReadBuf = ""
        }
      }
    }
    onExited: function(exitCode) {
      var raw = root.pinnedReadBuf
      root.pinnedReadBuf = ""
      if (exitCode === 0)
        root.pinned = Model.parsePinned(raw)
    }
  }

  Timer {
    id: pinnedReadKill
    interval: 2000
    repeat: false
    onTriggered: pinnedReadProc.signal(9)
  }

  Process {
    id: themeDockReadProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.themeDockReadBuf += String(chunk || "")
        if (root.themeDockReadBuf.length > 65536) {
          themeDockReadProc.signal(15)
          themeDockReadKill.start()
          root.themeDockReadBuf = ""
        }
      }
    }
    onExited: function(exitCode) {
      var raw = root.themeDockReadBuf
      root.themeDockReadBuf = ""
      if (exitCode === 0)
        root.themeSparse = Model.parseSettingsSparse(raw)
    }
  }

  Timer {
    id: themeDockReadKill
    interval: 2000
    repeat: false
    onTriggered: themeDockReadProc.signal(9)
  }

  Process {
    id: userDockReadProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.userDockReadBuf += String(chunk || "")
        if (root.userDockReadBuf.length > 65536) {
          userDockReadProc.signal(15)
          userDockReadKill.start()
          root.userDockReadBuf = ""
        }
      }
    }
    onExited: function(exitCode) {
      var raw = root.userDockReadBuf
      root.userDockReadBuf = ""
      if (exitCode === 0)
        root.userSparse = Model.parseSettingsSparse(raw)
    }
  }

  Timer {
    id: userDockReadKill
    interval: 2000
    repeat: false
    onTriggered: userDockReadProc.signal(9)
  }

  Process {
    id: legacyJsonReadProc
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        root.legacyJsonReadBuf += String(chunk || "")
        if (root.legacyJsonReadBuf.length > 65536) {
          legacyJsonReadProc.signal(15)
          legacyJsonReadKill.start()
          root.legacyJsonReadBuf = ""
        }
      }
    }
    onExited: function(exitCode) {
      var raw = root.legacyJsonReadBuf
      root.legacyJsonReadBuf = ""
      if (exitCode === 0)
        root.legacySparse = Model.parseSettingsSparse(raw)
    }
  }

  Timer {
    id: legacyJsonReadKill
    interval: 2000
    repeat: false
    onTriggered: legacyJsonReadProc.signal(9)
  }

  Component.onCompleted: {
    root.reloadPinnedFile()
    root.reloadThemeDockFile()
    root.reloadUserDockFile()
    root.reloadLegacyJsonFile()
  }

  Variants {
    model: root.dockScreens
    delegate: Component {
      DockPanel {
        required property var modelData
        screen: modelData
      }
    }
  }

  readonly property var dockScreens: {
    var all = Quickshell.screens
    var _n = all ? all.length : 0
    var names = root.activeOutputNames
    if (!names || names.length === 0) return all
    var out = []
    for (var i = 0; i < _n; i++) {
      var s = all[i]
      if (s && s.name && names.indexOf(String(s.name)) !== -1) out.push(s)
    }
    return out.length > 0 ? out : all
  }

  Process {
    id: activeOutputsProc
    command: ["bash", "-c", "unset I3SOCK; exec i3-msg -t get_outputs"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var outs = JSON.parse(String(text || ""))
          if (!Array.isArray(outs)) return
          var names = []
          for (var i = 0; i < outs.length; i++) {
            var o = outs[i]
            if (!o || o.active !== true) continue
            var name = String(o.name || "")
            if (!name || name === "xroot-0") continue
            names.push(name)
          }
          var prev = root.activeOutputNames
          if (prev && prev.length === names.length) {
            var same = true
            for (var j = 0; j < names.length; j++) {
              if (prev[j] !== names[j]) { same = false; break }
            }
            if (same) return
          }
          root.activeOutputNames = names
        } catch (e) {}
      }
    }
  }

  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: { if (!activeOutputsProc.running) activeOutputsProc.running = true }
  }

  Connections {
    target: Quickshell
    function onScreensChanged() { if (!activeOutputsProc.running) activeOutputsProc.running = true }
  }

  component DockPanel: PanelWindow {
    id: dockWindow

    // Remap when the screen moves *or* changes size so X11 ShapeInput cannot
    // stick at a previous mode width (same failure mode as the top bar).
    visible: !remapGuard.remapping

    ScreenMoveRemap {
      id: remapGuard
      window: dockWindow
    }

    readonly property bool dockShown: root.visibility === "always" || root.heldOut
      || (root.visibility === "first-app" && !root.screenOccupied(screen ? screen.name : ""))

    anchors {
      top: root.atTop
      bottom: !root.atTop
      left: true
      right: true
    }

    implicitHeight: root.reservedHeight
    // Autohide parks almost off-screen (2px peek for hover-reveal) and drops
    // the strut so tiled windows use the full height.
    exclusionMode: dockWindow.dockShown ? ExclusionMode.Auto : ExclusionMode.Ignore
    margins.top: root.atTop && !dockWindow.dockShown ? -(root.reservedHeight - 2) : 0
    margins.bottom: !root.atTop && !dockWindow.dockShown ? -(root.reservedHeight - 2) : 0
    color: "transparent"
    surfaceFormat.opaque: false
    mask: (!root.fullWidth || root.islandGap > 0) ? pillMask : null

    Behavior on margins.top {
      NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on margins.bottom {
      NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    Region {
      id: pillMask
      item: pillBackground
    }

    Timer {
      id: maskRefreshTimer
      interval: 50
      onTriggered: {
        if (root.fullWidth && root.islandGap <= 0) return
        dockWindow.mask = null
        dockWindow.mask = pillMask
      }
    }

    onWidthChanged: if (!root.fullWidth || root.islandGap > 0) maskRefreshTimer.restart()
    onHeightChanged: if (!root.fullWidth || root.islandGap > 0) maskRefreshTimer.restart()

    HoverHandler {
      onHoveredChanged: root.setDockHovered(hovered)
      Component.onDestruction: if (hovered) root.setDockHovered(false)
    }

    Item {
      id: dockContent
      anchors.fill: parent
      anchors.margins: root.islandGap
      clip: root.islandGap > 0

      Rectangle {
        id: pillBackground
        color: root.pillFill
        opacity: root.backgroundOpacity
        radius: root.fullWidth ? 0 : root.cornerRadius
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        width: root.fullWidth
          ? parent.width
          : Math.max(root.dockSize, iconRow.width + Style.space(24))

        Behavior on width {
          enabled: !root.fullWidth
          NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
          NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
        Behavior on color {
          ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
      }

      MouseArea {
        anchors.fill: parent
        enabled: root.editMode
        onClicked: root.editMode = false
      }

      Item {
        id: iconRow
        readonly property int cellStep: root.iconSize + Style.space(10)
        anchors.centerIn: parent
        width: root.dockItems.length > 0 ? root.dockItems.length * cellStep - Style.space(10) : 0
        height: root.iconSize

        Repeater {
          model: root.dockItems

          delegate: Item {
            id: cell
            required property var modelData
            required property int index

            width: root.iconSize
            height: root.iconSize
            z: dragArea.dragging ? 10 : (dragArea.containsMouse ? 5 : 0)

            transformOrigin: root.atTop ? Item.Top : Item.Bottom
            scale: (root.hoverAnimation && dragArea.containsMouse && !dragArea.dragging && !root.editMode)
              ? root.hoverScale : 1.0
            Behavior on scale {
              NumberAnimation { duration: 120; easing.type: Easing.OutBack }
            }

            Binding {
              target: cell
              property: "x"
              value: cell.index * iconRow.cellStep
              when: !dragArea.dragging
            }
            Behavior on x {
              enabled: !dragArea.dragging
              NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Rectangle {
              anchors.fill: parent
              anchors.margins: -Style.space(4)
              radius: Style.cornerRadius
              color: "transparent"
              visible: root.editMode && cell.modelData.pinned
              border.width: Math.max(1, Style.space(2))
              border.color: Commons.Color.accent
            }

            Image {
              anchors.fill: parent
              source: root.appLibrary
                ? root.appLibrary.iconSource(
                    cell.modelData.entry
                      ? cell.modelData.entry.icon
                      : String(cell.modelData.id || "")
                  )
                : ""
              fillMode: Image.PreserveAspectFit
              smooth: true
              mipmap: true
              asynchronous: true
              sourceSize.width: Math.ceil(
                root.iconSize * (root.hoverAnimation ? root.hoverScale : 1.0) * Screen.devicePixelRatio
              )
              sourceSize.height: Math.ceil(
                root.iconSize * (root.hoverAnimation ? root.hoverScale : 1.0) * Screen.devicePixelRatio
              )
              opacity: root.editMode && !cell.modelData.pinned ? 0.5 : 1
            }

            // Running indicator
            Rectangle {
              visible: cell.modelData.running && root.runningIndicator === "dot"
              width: Style.space(6)
              height: Style.space(6)
              radius: width / 2
              color: cell.modelData.urgent ? Commons.Color.urgent : Commons.Color.accent
              anchors.horizontalCenter: parent.horizontalCenter
              y: root.atTop ? -Style.space(6) : parent.height + Style.space(6) - height
            }

            Rectangle {
              visible: cell.modelData.running && root.runningIndicator === "bar"
              width: Math.max(Style.space(10), Math.round(parent.width * 0.55))
              height: Style.space(2)
              radius: height / 2
              color: cell.modelData.urgent ? Commons.Color.urgent : Commons.Color.accent
              anchors.horizontalCenter: parent.horizontalCenter
              y: root.atTop ? -Style.space(4) : parent.height + Style.space(4) - height
            }

            MouseArea {
              id: dragArea
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              hoverEnabled: true

              property bool longPressFired: false
              property bool dragging: false
              property real grabOffsetX: 0

              onPressed: function (mouse) {
                longPressFired = false
                dragging = false
                if (mouse.button === Qt.LeftButton) {
                  if (!root.editMode)
                    longPressTimer.restart()
                  if (cell.modelData.pinned)
                    grabOffsetX = mapToItem(iconRow, mouse.x, mouse.y).x - cell.x
                }
              }

              onPositionChanged: function (mouse) {
                if (!root.editMode || !cell.modelData.pinned)
                  return
                if (!(mouse.buttons & Qt.LeftButton))
                  return
                dragging = true
                var posInRow = mapToItem(iconRow, mouse.x, mouse.y).x
                cell.x = Math.max(0, Math.min(iconRow.width - cell.width, posInRow - grabOffsetX))
              }

              onReleased: function (mouse) {
                var app = root
                longPressTimer.stop()

                if (dragging) {
                  var targetIndex = Math.max(
                    0,
                    Math.min(app.pinned.length - 1, Math.round(cell.x / iconRow.cellStep))
                  )
                  dragging = false
                  var curIndex = app.pinned.indexOf(cell.modelData.id)
                  var draggedId = cell.modelData.id
                  if (curIndex !== -1 && targetIndex !== curIndex) {
                    Qt.callLater(function () {
                      var arr = app.pinned.slice()
                      var i = arr.indexOf(draggedId)
                      if (i === -1) return
                      arr.splice(i, 1)
                      arr.splice(Math.min(targetIndex, arr.length), 0, draggedId)
                      app.pinned = arr
                      app.persistPinned()
                    })
                  }
                  return
                }

                if (longPressFired || app.editMode)
                  return
                if (mouse.button === Qt.RightButton)
                  app.togglePinned(cell.modelData.id)
                else
                  app.launchOrFocus(cell.modelData)
              }

              onCanceled: function () {
                longPressTimer.stop()
                dragging = false
              }

              Timer {
                id: longPressTimer
                interval: 450
                onTriggered: {
                  dragArea.longPressFired = true
                  root.editMode = true
                }
              }
            }
          }
        }
      }
    }
  }
}
