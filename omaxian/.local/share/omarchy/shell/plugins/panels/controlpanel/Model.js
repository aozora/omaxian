.pragma library

// Control Panel — pure-JS helpers per tab. Fresh implementations, not
// imports from the original widgets (plugins/panels/audio/, .../bluetooth/,
// .../monitor/) — see Panel.qml's header comment for why.

// ---------------------------------------------------------------- Audio tab

function friendlyDeviceLabel(text) {
  var label = String(text || "").trim()
  label = label.replace(/^sof-soundwire\s+/i, "")
  label = label.replace(/^built-?in audio\s+/i, "")
  label = label.replace(/\s+Output$/i, "")
  label = label.replace(/\s+Input$/i, "")
  label = label.replace(/\bMicrophones\b/g, "Microphone")
  return label
}

function nodeProps(node) {
  return node && node.ready && node.properties ? node.properties : {}
}

// tr is an optional translate(key, english) from the QML side (I18n.t);
// without it the English text stands.
function nodeLabel(node, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  if (!node) return t("audio.unknownDevice", "Unknown")
  var p = nodeProps(node)
  var nickname = friendlyDeviceLabel(node.nickname || node.nick || p["node.nick"] || p["device.profile.description"] || "")
  if (nickname) return nickname
  return friendlyDeviceLabel(node.description || p["node.description"] || node.name || t("audio.unknownDevice", "Unknown"))
}

function sinkLabel(node, port, tr) {
  var label = nodeLabel(node, tr)
  if (port && port.label && label.toLowerCase().indexOf(port.label.toLowerCase()) === -1) return label + " · " + port.label
  return label
}

function isHeadphones(node, port) {
  if (port && port.headphones !== undefined) return port.headphones
  if (!node) return false
  var p = nodeProps(node)
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || "",
    p["device.product.name"] || "",
    p["node.description"] || "",
    p["node.nick"] || ""
  ].join(" ")).toLowerCase()
  return blob.indexOf("headphone") !== -1
    || blob.indexOf("headset") !== -1
    || blob.indexOf("earbud") !== -1
    || blob.indexOf("earphone") !== -1
    || blob.indexOf("airpod") !== -1
}

function sinkGlyph(node, port) {
  if (!node) return "󰓃"
  if (isHeadphones(node, port)) return "󰋋"
  var p = nodeProps(node)
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || "",
    p["device.product.name"] || ""
  ].join(" ")).toLowerCase()
  if (blob.indexOf("bluetooth") !== -1) return "󰂯"
  if (blob.indexOf("hdmi") !== -1 || blob.indexOf("display") !== -1) return "󰍹"
  return "󰓃"
}

function sourceGlyph(node) {
  if (!node) return "󰍬"
  var p = nodeProps(node)
  var blob = String([
    node.name, node.description, node.nickname,
    p["device.icon-name"] || ""
  ].join(" ")).toLowerCase()
  if (blob.indexOf("headset") !== -1) return "󰋋"
  if (blob.indexOf("bluetooth") !== -1) return "󰂯"
  if (blob.indexOf("webcam") !== -1 || blob.indexOf("camera") !== -1) return "󰄀"
  return "󰍬"
}

function outputVolumeName(volume, muted, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  if (muted) return t("audio.level.muted", "Muted")
  var p = Math.round(volume * 100)
  if (p === 0) return t("audio.level.silenced", "Silenced")
  if (p >= 100) return t("audio.level.concertHall", "Concert hall")
  if (p >= 85) return t("audio.level.partyMode", "Party mode")
  if (p >= 70) return t("audio.level.crankedUp", "Cranked up")
  if (p >= 50) return t("audio.level.steadyGroove", "Steady groove")
  if (p >= 30) return t("audio.level.easyListening", "Easy listening")
  if (p >= 15) return t("audio.level.murmur", "Murmur")
  return t("audio.level.whisper", "Whisper")
}

// Tab-separated name\t0|1 lines from omarchy-audio-sink-availability.
function parseSinkAvailability(raw) {
  var next = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim()
    if (!line) continue
    var parts = line.split("\t")
    if (parts.length >= 2) next[parts[0]] = parts[1] !== "0"
  }
  return next
}

// A device whose ports are all unplugged, like a headset microphone with nothing
// in the jack, stays out of the list. The current device always stays, first.
function availableDevices(candidates, availability, current) {
  var list = []
  for (var i = 0; i < candidates.length; i++) {
    var name = candidates[i] && candidates[i].name
    if (!name || availability[String(name)] !== false) list.push(candidates[i])
  }
  if (current && list.indexOf(current) < 0) list.unshift(current)
  return list
}

// Audio/Source/Virtual (EasyEffects mic, platform monitors) listed by pactl
// availability but without a PwNode.audio handle.
function isUntypedSource(node, sourceAvailability) {
  if (!node || node.audio || node.isStream || node.isSink) return false
  var name = String(node.name || "")
  return name !== "" && !!sourceAvailability && Object.prototype.hasOwnProperty.call(sourceAvailability, name)
}

function isPlaybackStream(node) {
  if (!node || !node.isStream) return false
  if (node.isSink === true) return true
  var mediaClass = String(node.type || "")
  return mediaClass.indexOf("Stream/Output/Audio") !== -1
    || mediaClass.indexOf("AudioOutStream") !== -1
    || mediaClass.indexOf("Output") !== -1
}

function isAudioSource(node) {
  if (!node) return false
  if (node.audio) return true
  var mediaClass = String(node.type || "")
  return mediaClass.indexOf("Audio/Source") !== -1
    || mediaClass.indexOf("AudioSource") !== -1
    || mediaClass.indexOf("Source") !== -1
}

function rawStreamLabel(node, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  if (!node) return t("audio.stream", "Stream")
  var p = nodeProps(node)
  return p["application.name"] || node.description || p["media.name"] || p["node.name"] || node.name || t("audio.stream", "Stream")
}

// ------------------------------------------------------------ Bluetooth tab

function deviceLabel(device) {
  if (!device) return ""
  return String(device.deviceName || device.name || "").trim()
}

function toArray(values) {
  if (!values) return []
  if (Array.isArray(values)) return values.slice()
  var length = Number(values.length || 0)
  if (!isFinite(length) || length <= 0) return []
  var list = []
  for (var i = 0; i < length; i++) list.push(values[i])
  return list
}

function isUuidLike(value) {
  var text = String(value || "").trim()
  if (text === "") return false
  return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(text)
    || /^[0-9a-f]{32}$/i.test(text)
    || /^0x[0-9a-f]{4,32}$/i.test(text)
    || /^0000[0-9a-f]{4}-0000-1000-8000-00805f9b34fb$/i.test(text)
}

function isAddressLike(value) {
  var text = String(value || "").trim()
  return /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(text)
}

function hasHumanName(device) {
  var label = deviceLabel(device)
  return label !== "" && !isUuidLike(label) && !isAddressLike(label)
}

function sortedByLabel(devices) {
  var list = toArray(devices)
  list.sort(function(a, b) { return deviceLabel(a).localeCompare(deviceLabel(b)) })
  return list
}

// Primitives-only projection of a BlueZ device for discovery rows (upstream
// 4.6.1): holding the Device QObject in model data lets BlueZ churn destroy it
// under an incubating delegate. Actions resolve the live device by address.
function deviceRow(d) {
  if (!d) return null
  return {
    address: d.address || "",
    name: d.name || "",
    deviceName: d.deviceName || "",
    connected: !!d.connected,
    state: d.state !== undefined ? d.state : -1,
    batteryAvailable: !!d.batteryAvailable,
    battery: d.battery !== undefined ? d.battery : 0,
    pairing: !!d.pairing
  }
}

function rowKey(row) {
  return row ? (row.groupKey || String(row.address || "").toLowerCase()) : ""
}

// One row per address: a device BlueZ reports twice lands in its most
// connected section only.
function deviceLists(devices) {
  var values = toArray(devices)
  var connected = []
  var known = []
  var discovered = []
  var unique = new Map()
  for (var i = 0; i < values.length; i++) {
    var d = values[i]
    if (!d || !hasHumanName(d)) continue
    var key = rowKey(d) || d
    var priority = d.connected ? 2 : d.paired || d.bonded || d.trusted ? 1 : 0
    var previous = unique.get(key)
    if (!previous || priority > previous.priority) unique.set(key, { device: d, priority: priority })
  }
  unique.forEach(function (entry) {
    if (entry.priority === 2) connected.push(entry.device)
    else if (entry.priority === 1) known.push(entry.device)
    else discovered.push(entry.device)
  })
  return {
    connected: sortedByLabel(connected),
    known: sortedByLabel(known),
    discovered: sortedByLabel(discovered)
  }
}

// Discovered devices sharing a name collapse into one expandable group row;
// expanded, each member shows its address. A name is a display group, not a
// device identity.
function discoveryRows(devices, expanded) {
  var list = toArray(devices)
  var groups = new Map()
  for (var i = 0; i < list.length; i++) {
    var row = deviceRow(list[i])
    var label = deviceLabel(row)
    if (!groups.has(label)) groups.set(label, [])
    groups.get(label).push(row)
  }

  var rows = []
  groups.forEach(function (members, label) {
    var key = "group:" + label
    if (members.length === 1 && !(expanded && expanded[key])) {
      rows.push(members[0])
      return
    }
    var open = !!(expanded && expanded[key])
    rows.push({ name: label, groupKey: key, groupCount: members.length, expanded: open })
    if (open) {
      members.sort(function (a, b) { return a.address.localeCompare(b.address) })
      members.forEach(function (member) {
        member.showAddress = true
        rows.push(member)
      })
    }
  })
  return rows
}

function cloneMap(map) {
  var next = ({})
  for (var key in map || {}) next[key] = map[key]
  return next
}

function pendingAction(actions, address) {
  return address && actions && actions[address] ? actions[address] : ""
}

function withPendingAction(actions, address, action) {
  var next = cloneMap(actions)
  if (!address) return next
  if (action) next[address] = action
  else delete next[address]
  return next
}

// --------------------------------------------------------------- Monitor tab

function monitorToArray(value) {
  if (!value || typeof value.length !== "number") return []
  var out = []
  for (var i = 0; i < value.length; i++) out.push(value[i])
  return out
}

function laptopOutput(outputs) {
  var list = monitorToArray(outputs)
  for (var i = 0; i < list.length; i++) {
    if (list[i] && list[i].isLaptopPanel) return list[i]
  }
  return null
}

function enabledOutputs(outputs) {
  return monitorToArray(outputs).filter(function(o) { return !!(o && o.connected && o.enabled) })
}

function modeDims(mode) {
  var parts = String(mode || "").split("x")
  return { w: parseInt(parts[0], 10) || 0, h: parseInt(parts[1], 10) || 0 }
}

// Largest resolution first — the pill row reads left-to-right as best-to-worst.
function sortModes(modes) {
  var list = monitorToArray(modes)
  list.sort(function(a, b) {
    var da = modeDims(a), db = modeDims(b)
    return (db.w * db.h) - (da.w * da.h)
  })
  return list
}

function monitorIconFor(outputs) {
  var enabled = enabledOutputs(outputs)
  if (enabled.length === 0) return "󰍹"
  if (enabled.length >= 2) return "󰍺"
  var laptop = laptopOutput(outputs)
  if (laptop && laptop.enabled) return "󰌢"
  return "󰍹"
}

function monitorStatusLine(outputs, lidPresent, lidClosed, tr) {
  var t = typeof tr === "function" ? tr : function(key, english) { return english }
  var enabled = enabledOutputs(outputs)
  var laptop = laptopOutput(outputs)
  var laptopOn = !!(laptop && laptop.enabled)
  var externalCount = enabled.length - (laptopOn ? 1 : 0)
  var lidPrefix = (lidPresent && lidClosed) ? t("controlpanel.monitor.lidClosedPrefix", "Lid closed · ") : ""

  if (enabled.length === 0) return lidPrefix + t("controlpanel.monitor.noDisplays", "No displays")
  if (laptopOn && externalCount === 0) return lidPrefix + t("controlpanel.monitor.laptopOnly", "Laptop only")
  if (!laptopOn && externalCount > 0 && laptop) {
    return lidPrefix + (externalCount === 1
      ? t("controlpanel.monitor.external", "External")
      : t("controlpanel.monitor.nDisplays", "%1 displays").replace("%1", String(externalCount)))
  }
  if (laptopOn && externalCount > 0)
    return lidPrefix + t("controlpanel.monitor.nDisplaysDocked", "%1 displays · docked").replace("%1", String(enabled.length))
  return lidPrefix + t("controlpanel.monitor.nDisplays", "%1 displays").replace("%1", String(enabled.length))
}

// -------------------------------------------------------------- Wallpaper tab

// Settings persisted to ~/.config/omarchy/wallpaper-settings.json — one key,
// `localFolder`, the directory the "From local folder" sub-tab scans. Same
// logic as plugins/bar/widgets/WallpaperModel.js; duplicated because the
// standalone Wallpapers widget is a separate plugin with no import path here.

function parseWallpaperSettings(raw) {
  var text = String(raw === undefined || raw === null ? "" : raw).trim()
  var parsed = null
  if (text) {
    try { parsed = JSON.parse(text) } catch (e) { parsed = null }
  }
  var source = (parsed && typeof parsed === "object") ? parsed : {}
  return {
    localFolder: (typeof source.localFolder === "string") ? source.localFolder.trim() : ""
  }
}

function serializeWallpaperSettings(settings) {
  var s = (settings && typeof settings === "object") ? settings : {}
  return JSON.stringify({
    localFolder: (typeof s.localFolder === "string") ? s.localFolder.trim() : ""
  }, null, 2)
}

// Prefer the live theme package / user overlay so edits under
// ~/.local/share/omarchy/themes/<name>/backgrounds show without re-running
// omarchy-theme-set. Fall back to the applied current/theme copy.
function themeBackgroundCandidates(home, omarchyPath, themeName) {
  var h = String(home || "")
  var name = String(themeName || "").trim()
  var omarchy = String(omarchyPath || (h + "/.local/share/omarchy"))
  var applied = h + "/.local/state/omarchy/current/theme/backgrounds"
  if (!name) return [applied]
  return [
    omarchy + "/themes/" + name + "/backgrounds",
    h + "/.config/omarchy/themes/" + name + "/backgrounds",
    applied
  ]
}

// Pull WxH from names like wallpaper-v1-nebula-ridge-2560x1440.png.
function wallpaperSizeLabel(fileName) {
  var name = String(fileName || "")
  var m = name.match(/(\d{3,5})x(\d{3,5})/i)
  if (!m) return ""
  return m[1] + "x" + m[2]
}
