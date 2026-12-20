import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "AppSearch.js" as AppSearch

// Shared desktop-application library: the sorted entry list with hidden-entry
// filtering + an icon fallback index. Instance, exposed as shell.appLibrary
// (see shell.qml); consumed by the `omarchy.menu` palette (apps provider)
// and still owned by the shell host.
//
// X11 delta: upstream `services/AppLibrary.qml` also drives a Wayland
// launch-feedback OSD via `Quickshell.Wayland` / `ToplevelManager`
// (spinner while the launched window appears). None of that maps to X11 —
// dropped, along with `remove()` (no hide-from-launcher UI in this profile).
// `launch()` is setsid + Exec argv (gtk-launch fallback); libstdbuf scrubbed.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")

  property var configuredHiddenEntryIds: ({})
  property var desktopHiddenEntryIds: ({})

  // icon name -> file on disk, for icons Qt's themed lookup misses (installed
  // after this process started). Refreshed when the app list changes.
  property var iconIndex: ({})

  // Loose AppImages (no .desktop) found under the usual drop dirs, as
  // {name, path}. Flatpak + AppImageLauncher-integrated AppImages already
  // come through DesktopEntries (their .desktop lives in an
  // $XDG_DATA_DIRS/applications dir), so those are NOT rescanned here.
  property var appImages: []
  property var pendingAppImages: []

  signal appsChanged()

  function entryName(entry) {
    return AppSearch.entryName(entry)
  }

  function entryDisplayName(entry) {
    return AppSearch.entryDisplayName(entry)
  }

  function entrySubtext(entry) {
    return AppSearch.entrySubtext(entry)
  }

  function isHiddenEntry(entry) {
    var id = String((entry && entry.id) || "")
    return root.configuredHiddenEntryIds[id] === true || root.desktopHiddenEntryIds[id] === true
  }

  // "Backgammon-1.2.x86_64.AppImage" -> "Backgammon"
  function appImageDisplayName(path) {
    var base = String(path).split("/").pop()
    base = base.replace(/\.(AppImage|appimage)$/, "")
    base = base.replace(/[._-]?(x86_64|amd64|aarch64|arm64|linux)$/i, "")
    base = base.replace(/[ ._-]?v?\d[\d.]*$/, "")
    base = base.replace(/[._-]+/g, " ").trim()
    if (!base) return String(path).split("/").pop()
    return base.replace(/\b([a-z])/g, function(_, c) { return c.toUpperCase() })
  }

  function appImageEntries() {
    var list = root.appImages || []
    if (list.length === 0) return []
    // Drop any AppImage whose name already exists as a real desktop entry
    // (AppImageLauncher / appimaged integration).
    // Also drop one that an entry runs: Gear Lever adds the version to the
    // name, so names alone would list the app twice.
    var taken = {}
    var commands = []
    var vals = DesktopEntries.applications.values || []
    for (var i = 0; i < vals.length; i++) {
      taken[String((vals[i] && vals[i].name) || "").toLowerCase()] = true
      commands.push(String((vals[i] && vals[i].execString) || ""))
    }
    var out = []
    for (var j = 0; j < list.length; j++) {
      var name = list[j].name
      if (taken[String(name).toLowerCase()]) continue
      var path = String(list[j].path)
      if (commands.some(function (c) { return c.indexOf(path) !== -1 })) continue
      out.push({
        id: "appimage://" + list[j].path,
        name: name,
        genericName: "AppImage",
        comment: list[j].path,
        icon: "application-x-executable",
        _appimagePath: list[j].path
      })
    }
    return out
  }

  function sortedEntries(query) {
    var values = (DesktopEntries.applications.values || []).concat(root.appImageEntries())
    // AppSearch returns scored wrappers `{ entry, score, key, name }`. Unwrap
    // to bare DesktopEntry / AppImage objects so dock matching can read
    // `.id` / `.startupClass` / `.command` directly. `omarchy.menu` accepts
    // either shape in mergeAppRows.
    return AppSearch.sortedEntries(values, query, function(entry) { return root.isHiddenEntry(entry) })
      .map(function(row) { return (row && row.entry) ? row.entry : row })
  }

  function refreshAppImages() {
    if (!appImageScan.running) appImageScan.running = true
  }

  function appImageScanCommand() {
    // Deliberately omit Downloads/Desktop: a dropped malicious AppImage there
    // would otherwise appear one launcher click from exec after chmod +x.
    return [
      'for d in "$HOME/Applications" "$HOME/AppImages" "$HOME/.local/bin"',
      '        "$HOME/bin" /opt; do',
      '  [ -d "$d" ] && find "$d" -maxdepth 2 -type f \\( -iname "*.AppImage" \\) 2>/dev/null;',
      'done'
    ].join(' ')
  }

  // Icons the current icon set draws: name -> true for each hicolor link that
  // points at one. omarchy-theme-set-icons redraws them in place and then
  // writes icons.revision, which goes on their URLs so images reload.
  readonly property string drawnIconsPath: Quickshell.env("HOME") + "/.local/state/omarchy/current/icons"
  readonly property string iconLinksPath: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/icons/hicolor/scalable/apps"
  property var drawnIcons: ({})
  property string iconRevision: ""
  // Applied after the rescan, so a removed icon is never asked for again.
  property string pendingIconRevision: ""
  property bool drawnIconRescanQueued: false

  function refreshDrawnIcons() {
    if (drawnIconScan.running) root.drawnIconRescanQueued = true
    else drawnIconScan.running = true
  }

  function loadDrawnIcons(raw) {
    var drawn = {}
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].slice(-4) === ".svg") drawn[lines[i].slice(0, -4)] = true
    }
    root.drawnIcons = drawn
    root.iconRevision = root.pendingIconRevision
  }

  function iconSource(icon) {
    var value = String(icon || "")
    if (value.length === 0) return Quickshell.iconPath("application-x-executable", true)
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    // An icon the set draws wins over the icon theme and the app's own.
    if (root.drawnIcons[value] === true)
      return Util.fileUrl(root.drawnIconsPath + "/" + value + ".svg") + "?revision=" + root.iconRevision
    // Prefer Qt's theme lookup (size-aware) over the filesystem index — the
    // index is first-wins and often latches onto a 16×16 PNG before a larger
    // one, which the dock then upscales into blur.
    var themed = Quickshell.iconPath(value, true)
    if (themed.length > 0) return themed
    var found = root.iconIndex[value]
    if (found) return Util.fileUrl(found)
    return Quickshell.iconPath("application-x-executable", true)
  }

  // A request during a running scan is queued: that scan may already have read
  // past what changed.
  property bool iconRescanQueued: false
  property bool hiddenEntryRescanQueued: false

  function refreshHiddenEntries() {
    if (hiddenEntryScan.running) root.hiddenEntryRescanQueued = true
    else hiddenEntryScan.running = true
  }

  function refreshIcons() {
    if (iconIndexScan.running) root.iconRescanQueued = true
    else iconIndexScan.running = true
  }

  // Launch via `setsid -f` + Exec argv (or gtk-launch fallback).
  //  - `gtk-launch` (not `entry.execute()`): QS 0.3.0's Debian build compiles
  //    in the systemd launch path, and Devuan has no `systemd --user`, so
  //    `execute()` no-ops. `gtk-launch` parses Exec=/field-codes/Terminal=
  //    from the .desktop and resolves the id against the session
  //    XDG_DATA_DIRS (i3_bar force-adds the flatpak export dirs). Matches
  //    upstream omarchy minus its `uwsm-app` scope wrapper.
  //  - `setsid -f`: QS 0.3.0's `execDetached` does NOT fully detach on this
  //    build — when the direct child (`gtk-launch`) exits, the grandchild GUI
  //    app is signalled and dies. A new session via `setsid -f` keeps it
  //    alive (same reason the AppImage branch already uses it).
  //  - Scrub libstdbuf from LD_PRELOAD before exec: a parent `stdbuf` (or any
  //    leftover) must not reach Electron/AppImage children — that preload has
  //    crashed Cursor's renderer (code 11) when started from Menu/Dock.
  function scrubStdbufAndExec(argv) {
    if (!argv || argv.length === 0) return
    Quickshell.execDetached([
      "setsid", "-f", "bash", "-c",
      'IFS=:; cleaned=""; for p in ${LD_PRELOAD-}; do ' +
        '[ -n "$p" ] || continue; case "$p" in *libstdbuf*) continue ;; esac; ' +
        'cleaned="${cleaned}${cleaned:+:}$p"; done; unset IFS; ' +
        'if [ -n "$cleaned" ]; then export LD_PRELOAD="$cleaned"; else unset LD_PRELOAD; fi; ' +
        'exec "$@"',
      "omarchy-app-launch"
    ].concat(argv))
  }

  // The command a terminal entry runs, without desktop field codes; empty when
  // the entry is not Terminal=true. Upstream launches these via omarchy-launch-tui
  // so the window class is org.omarchy.<cmd> for dock/title rules.
  function terminalCommand(entry) {
    if (!entry || !entry.runInTerminal) return []
    return (entry.command || []).filter(function(word) { return !/^%[a-zA-Z]$/.test(String(word)) })
  }

  function launch(entryOrId, name) {
    // Defensive: unwrap a scored row `{ entry, score, key, name }` if one slips through.
    if (entryOrId && typeof entryOrId === "object" && entryOrId.entry && !entryOrId.id)
      entryOrId = entryOrId.entry

    // Loose AppImage pseudo-entry: chmod +x (some downloads aren't) then exec.
    if (entryOrId && entryOrId._appimagePath) {
      root.scrubStdbufAndExec([
        "bash", "-c",
        'chmod +x -- "$1" 2>/dev/null; exec "$1"', "bash",
        String(entryOrId._appimagePath)
      ])
      return
    }

    var entry = (entryOrId && typeof entryOrId === "object")
      ? entryOrId
      : DesktopEntries.byId(String(entryOrId || ""))

    // Terminal apps: name the window after the command (omarchy-launch-tui).
    var termCmd = root.terminalCommand(entry)
    if (termCmd.length > 0) {
      Util.execDetached("omarchy-launch-tui " + termCmd.map(function(word) { return Util.shellQuote(word) }).join(" "))
      return
    }

    // Prefer the .desktop Exec argv when we already have it — avoids
    // gtk-launch id/extension footguns (vidbee.desktop vs
    // org.telegram.desktop.desktop) and keeps AppImage/Electron launches
    // on the same setsid path that works for loose AppImages.
    if (entry && entry.command && entry.command.length > 0) {
      var argv = []
      for (var i = 0; i < entry.command.length; i++) {
        var part = String(entry.command[i] || "")
        // Drop unexpanded desktop field codes (%U %f …) — gtk-launch would
        // strip them; passing the literal "%U" makes some Electron apps exit.
        if (part.length > 0 && part.charAt(0) === "%" && part.length <= 2)
          continue
        argv.push(part)
      }
      if (argv.length > 0) {
        root.scrubStdbufAndExec(argv)
        return
      }
    }

    var id = String((entry && entry.id) || entryOrId || "")
    var desktopFile = root.gtkLaunchDesktopFile(id)
    if (desktopFile)
      root.scrubStdbufAndExec(["gtk-launch", desktopFile])
  }

  // Map a DesktopEntry.id to the filename gtk-launch expects.
  // QS ids are usually the desktop basename without one ".desktop"
  // (vidbee → vidbee.desktop). Some ids already end in ".desktop" as part
  // of the app id (org.telegram.desktop → org.telegram.desktop.desktop).
  // Gio-style ids are the full filename (vidbee.desktop) — doubling those
  // makes gtk-launch print "no such application" and the menu looks dead.
  function gtkLaunchDesktopFile(id) {
    var value = String(id || "").trim()
    if (!value) return ""
    var lower = value.toLowerCase()
    if (lower.slice(-16) === ".desktop.desktop") return value
    if (lower.slice(-8) === ".desktop") {
      // Only append another ".desktop" when that longer id resolves
      // (Telegram-style). Otherwise the id already is the filename.
      if (DesktopEntries.byId(value + ".desktop")) return value + ".desktop"
      return value
    }
    return value + ".desktop"
  }

  function normalizeDesktopId(id) {
    var value = String(id || "").trim()
    var lower = value.toLowerCase()
    if (lower.slice(-16) === ".desktop.desktop") return value.slice(0, -8)
    if (lower.slice(-8) === ".desktop") {
      if (DesktopEntries.byId(value)) return value
      return value.slice(0, -8)
    }
    return value
  }

  function loadConfiguredHides(rawText) {
    var next = ({})
    var lines = String(rawText || "").split(/\n/)
    for (var i = 0; i < lines.length; i++) {
      var id = root.normalizeDesktopId(lines[i])
      if (id.length > 0) next[id] = true
    }
    root.configuredHiddenEntryIds = next
    root.appsChanged()
  }

  function loadDesktopHiddenEntries(rawText) {
    var next = ({})
    var lines = String(rawText || "").split(/\n/)
    for (var i = 0; i < lines.length; i++) {
      var id = root.normalizeDesktopId(lines[i])
      if (id.length > 0) next[id] = true
    }
    root.desktopHiddenEntryIds = next
    root.appsChanged()
  }

  // Higher is better: SVG / scalable beat sized PNGs; among PNGs prefer the
  // largest theme size directory (256x256 > 48x48 > 16x16). Kept for
  // services/icon-index.py score parity / any caller that still scores paths.
  function iconPathScore(path) {
    var p = String(path || "")
    var lower = p.toLowerCase()
    if (lower.slice(-4) === ".svg") return 10000
    if (p.indexOf("/scalable/") !== -1) return 9999
    var m = p.match(/\/(\d+)x\d+\//)
    if (m) return Number(m[1])
    return 1
  }

  function hiddenEntryScanCommand() {
    var desktop = [Quickshell.env("XDG_CURRENT_DESKTOP"), Quickshell.env("XDG_SESSION_DESKTOP"), Quickshell.env("DESKTOP_SESSION")].filter(function(v) { return String(v || "").length > 0 }).join(":")
    var script = root.omarchyPath + "/shell/services/hidden-entries.sh"
    return Util.shellQuote(script) + " " + Util.shellQuote(desktop)
  }

  function applyIconIndexJson(rawText) {
    var parsed = null
    try {
      parsed = JSON.parse(String(rawText || "").trim() || "{}")
    } catch (e) {
      return
    }
    if (!parsed || typeof parsed !== "object") return
    root.iconIndex = parsed
  }

  QtObject {
    id: hiddenEntryOutput
    property string text: ""
  }

  Process {
    id: hiddenEntryScan
    command: ["bash", "-c", root.hiddenEntryScanCommand()]
    stdout: SplitParser { onRead: function(line) { hiddenEntryOutput.text += line + "\n" } }
    onStarted: hiddenEntryOutput.text = ""
    onExited: {
      root.loadDesktopHiddenEntries(hiddenEntryOutput.text)
      if (!root.hiddenEntryRescanQueued) return
      root.hiddenEntryRescanQueued = false
      Qt.callLater(root.refreshHiddenEntries)
    }
  }

  // Merge happens in services/icon-index.py — one JSON blob — so the UI
  // thread never walks ~10^5 find paths line-by-line (that was pegging the
  // main thread and delaying bar clicks like workspace switches for seconds).
  Process {
    id: iconIndexScan
    command: ["python3", root.omarchyPath + "/shell/services/icon-index.py"]
    stdout: StdioCollector {
      onStreamFinished: root.applyIconIndexJson(text)
    }
    onExited: {
      if (!root.iconRescanQueued) return
      root.iconRescanQueued = false
      Qt.callLater(root.refreshIcons)
    }
  }

  Process {
    id: appImageScan
    command: ["bash", "-c", root.appImageScanCommand()]
    stdout: SplitParser {
      onRead: function(line) {
        var p = String(line || "").trim()
        if (p.length > 0) root.pendingAppImages.push({ name: root.appImageDisplayName(p), path: p })
      }
    }
    onStarted: root.pendingAppImages = []
    onExited: root.appImages = root.pendingAppImages
  }

  Timer {
    id: iconIndexDebounce
    interval: 750
    onTriggered: root.refreshIcons()
  }

  Timer {
    id: hiddenEntryDebounce
    interval: 750
    onTriggered: root.refreshHiddenEntries()
  }

  FileView {
    path: root.omarchyPath + "/default/omarchy/launcher.hides"
    watchChanges: true
    printErrors: false
    onLoaded: root.loadConfiguredHides(text())
    onFileChanged: root.loadConfiguredHides(text())
    onLoadFailed: root.loadConfiguredHides("")
  }

  Connections {
    target: DesktopEntries.applications
    function onValuesChanged() {
      // Debounce: DesktopEntries can emit bursts; restarting scans on every
      // tick left hidden-entries.sh / icon-index overlapping and starved the
      // UI thread.
      hiddenEntryDebounce.restart()
      iconIndexDebounce.restart()
      root.appsChanged()
    }
  }

  Process {
    id: drawnIconScan
    command: ["find", root.iconLinksPath, "-maxdepth", "1", "-lname", root.drawnIconsPath + "/*", "-printf", "%f\\n"]
    stdout: StdioCollector {
      onStreamFinished: root.loadDrawnIcons(text)
    }
    onExited: {
      if (!root.drawnIconRescanQueued) return
      root.drawnIconRescanQueued = false
      Qt.callLater(root.refreshDrawnIcons)
    }
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/current/icons.revision"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.pendingIconRevision = String(text() || "").trim().split("\t")[0]
      root.refreshDrawnIcons()
    }
  }

  Component.onCompleted: {
    hiddenEntryScan.running = true
    iconIndexScan.running = true
    appImageScan.running = true
  }
}
