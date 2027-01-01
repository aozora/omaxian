# omaxian vs omarchy-quattro — intentional divergences

The canonical list of every place `omaxian/.local/share/omarchy/shell/` diverges from
`omarchy-quattro/shell/` (the vendored upstream). See
[omarchy-migration.md](omarchy-migration.md) for the migration this feeds.
The tree was named `marcello/` during the 2026-08 port; older phase logs still
use that path.

**Rule:** after any `omarchy-quattro/` bump, re-apply the upstream tree, then
re-apply every row below. A divergence that is *not* listed here is a bug —
either fold it in or delete it.

**Transform ids** (from omarchy-migration.md §2a):
`T1` layer-shell window → X11 dock/overlay · `T2` `HyprlandFocusGrab` → X11
click-outside · `T3` `Quickshell.Hyprland` → `Quickshell.I3` ·
`drop-hyprctl` remove `hyprctl getoption` live-sync · `adapt-poll` IPC push →
timer poll of an X11 script · `pactl` PipeWire → PulseAudio · `local` a
marcello-authored file with no upstream counterpart.

Legend for **Status**: `keep` = permanent X11 divergence · `transient` = exists
only until the named phase, then converges on upstream.

---

## Seeded 2026-08-30 (pre-Phase-1 state)

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `shell.qml` | full plugin host (`ShellRoot` + `PluginRegistry` + `BarWidgetRegistry` + `AppLibrary`, `shell.json` load, IPC summon/hide/toggle, `builtinShellConfig`) | **mirrored verbatim** (Phase 3, 2026-08-31) minus 5 deltas: **S1** `//@ pragma UseQApplication` added (Tray menus); **S2** (Phase 8, 2026-08-31) `import "plugins/bar"` + `defaultBarComponent`/`defaultBarLoader`/`pluginBarLoader` **restored verbatim** (the real bar is `shell.bar`). The `import "Bar" as LocalHost` + invisible `LocalHost.Bar` popup-host `Loader` were **fully removed 2026-08-31** once every local widget became a `plugins/bar/widgets/` plugin (LocalHost round-2); the `Bar/` tree is deleted; **S3** `applyTheme` IPC drops `Style.scheduleRefresh()` (Phase 2 `drop-hyprctl`); **S4** `appLibrary` property + `AppLibrary {}` removed (no consumer — see below); **S5** path comments note i3/no-uwsm. | multiple | **keep** (S1–S5) | The bar-option resolver + panel `Instantiator` + service host + every `IpcHandler` are verbatim. Bar-widget-panel routing (`summonBarWidget`/`panelWidgetIdAt`/`toggleTransparency`/`debugBarGeometry`) is `typeof`-guarded → `"no-bar"`/`"unknown"` until Phase 8. |
| `Commons/Color.qml` | `FileView(colors.toml)` + `FileView(shell.toml)`; 5 foundational roles + `shellValues` surface dict | **byte-identical to upstream** (Phase 2, 2026-08-30) | — | **converged** | Was a hardcoded-Catppuccin local design. Phase 2 chose a verbatim mirror; the flat named-palette tokens + `bar.*`/`popups.*` vocabulary the local Bar widgets used moved to `Services/BarPalette.qml`. No divergence — reset to upstream on any bump. |
| `Commons/Style.qml` | `FileView` theme-file load + `hyprctl getoption` live-sync of `cornerRadius`/`gapsOut` + `fc-match` font resolution; `*Overrides` fed from disk | `hyprctl` + `fc-match` + fontconfig `FileView`/`Timer` machinery removed; `applyShellValues` and the state-color/spacing/font resolvers kept verbatim; `cornerRadius`/`radiusPopup`/`gapsOut` are static `8`/`12`/`8`; `*Overrides` stay `({})` until a shell.toml source exists | `drop-hyprctl` | **keep** | i3 has no `hyprctl`; `resolvedFontFamily` stays `"monospace"`. Structural radii are per-component (8px controls, 12px popup, 4px chips). Reconcile the resolver bodies line-by-line on bump; never re-add the `Process`/fontconfig blocks. |
| `Services/BarPalette.qml` | no upstream file | `local` singleton (`qs.Services`): reads the named `colors.toml` tokens (`red green blue cyan yellow orange magenta brown` + `selection`/`lighter_background`/`dark_foreground`) via its own `FileView`, plus a `bar.*`/`workspace.*`/`popup*` surface vocabulary derived from those + `Color`'s roles. Consumed by ~17 `Bar/widgets/*` + `Bar/WindowsPopup.qml`. | `local` | **transient → Phase 8** | Exists because mirrored `Color.qml` exposes only 5 roles and the local bar keeps per-widget colour coding. Folds away when `plugins/bar` lands with `shell.toml` surface roles. |
| `Ui/CenteredModal.qml` | *(new — no upstream)* | `local` | `T1` | **keep** | 2026-08-31 — the shared "content-sized card centred on screen" primitive that replaces upstream's full-screen `WlrLayershell` overlays (which black out under picom glx). A 1px full-width top `PanelWindow` strip (`host`, sibling) gives a standalone `PopupWindow` (`card`, content-sized, `grabFocus`, `anchor.window: host`) a full-width space to centre against; nothing full-screen is ever mapped. On open it fires `scripts/focus-window.py` (the XSetInputFocus nudge — a Qt::Popup override-redirect window doesn't get X11 keyboard focus on map under i3; same reason `Bar/widgets/MenuButton.qml` calls it), and the card's `implicitHeight` has a 64px floor so that script (which skips windows ≤40px) can find it. Consumed by `wifiqr`, `SpeedTestOverlay` (→ speedtest / disk-speedtest), `plugins/reminders/ReminderFlow`, `plugins/menu`. **2026-10-30:** when `focusTarget` is set, the content `FocusScope` does not keep `focus` (so menu `FilterInput` can type); focus nudge retries at 180ms. Trade-off: no dimming scrim, no click-in-empty-space dismiss (Escape / re-summon / IPC toggle / outside-press-via-grabFocus close it). |
| `Ui/SpeedTestOverlay.qml` | `WlrLayershell` overlay for the speedtest panels | **done 2026-08-31** — root `PanelWindow` → `Item` wrapping a `Ui/CenteredModal`; dropped `import Quickshell.Wayland` + `WlrLayershell.*` + the full-screen scrim `Rectangle` + the cluster-shrink `scale`. **2026-10-30:** took 4.5 I18n (`speedtest.runAgain` / default tooltip), `Style.duration`, `I18n.formatNumber`, RTL `LayoutMirroring` on the card content — still CenteredModal, not layer-shell. Same property/signal API for `{speedtest,disk-speedtest}/Panel.qml`. | `T1` | **keep** | Re-added to `Ui/qmldir`. |
| `Ui/PopupCard.qml` | `PanelWindow` + `HyprlandFocusGrab { onCleared: close() }` | `PopupWindow` + built-in `PopupWindow.grabFocus` (`triggerMode: "click"`) for click-outside dismissal; `triggerMode: "hover"` path for passive overlays; `centerOnBar` when `bar.widgetsOnly` (polybar visible, no widget to anchor to); `centerOnBar` top-position offsets by `bar.visibleBarSize` (the 1px host window can't clear polybar) | `T2` | **keep** | `grabFocus` holds no X pointer grab; click-outside into other clients is `Bar.qml` `clickOutsideProc` → `scripts/click-outside.py` (XI2 raw button events, 2026-10-28; see phase-8.md). Never use a transparent catcher window. `centerOnBar` + `visibleBarSize` become unnecessary once the QS bar is visible (Phase 8) but are harmless. `Bar.qml` exposes `visibleBarSize` (`widgetsOnly ? QS_BAR_STRIP_PX||40 : barSize`). |
| `Ui/KeyboardPanel.qml` | full-screen `WlrLayershell` overlay + `WlrKeyboardFocus.Exclusive`/`.OnDemand` + a full-screen dismiss `MouseArea` + lazy `content`/`loadedContent` Loader | **`PopupWindow`** (same primitive as `Ui/PopupCard`), sized to the card via `implicitWidth/Height`, positioned by an `anchor{}` block ported from the old `cardOrigin` (centre-under-button, or `centerOnBar` = centre-on-bar; `gap` past the strip; screen-clamped). `grabFocus: true` → `Qt::Popup` pointer+keyboard grab, so `focusTarget.forceActiveFocus()` still works on open and a click outside dismisses. Popout cross-fade + `fittedContentWidth/Height` API preserved. **Also carries upstream's lazy `content` / `loadedContent` / `loadedContentHeight` / `ensureContent` Loader** (needed by `plugins/agents` and other 4.5 panels); eager default children still work for older panels. | `T1` | **keep** | 2026-08-31: the T1 pass mapped upstream's full-screen `WlrLayershell` overlay to a full-screen X11 `PanelWindow` — which under picom v12.5 glx blacked the whole screen whenever any app window was mapped (transparent full-screen surface never composited, everything behind it culled). A card-sized `PanelWindow` still spanned full *width* (QS honours implicitHeight, not implicitWidth, on an edge-anchored panel). `PopupWindow` is the fix — a true content-sized floating card. A click into another app window dismisses via `Bar.qml` `clickOutsideProc` (2026-10-28); the black-out was i3 sizing a full-screen dock, not picom (phase-8.md). Never re-add the `Wlr*` attached properties or a full-screen surface. Without the lazy `content` API, remirrored agents fails at load (`Cannot assign to non-existent property "content"`) and never shows a bar icon. |
| `Bar/widgets/Workspaces.qml` | `import Quickshell.Hyprland`; `Hyprland.workspaces.values`, `Hyprland.focusedWorkspace`, `dispatch("workspace N")` | `import Quickshell.I3`; `I3.workspaces.values`, `I3.focusedWorkspace`, `I3.dispatch({ type: "command", ... })` | `T3` | **keep** | `I3Workspace` is a near-1:1 structural match for `HyprlandWorkspace` (`id`/`name`/`number`/`urgent`/`active`/`focused`/`monitor`/`activate()`). |
| `Bar/widgets/KeyboardLayout.qml` | `import Quickshell.Hyprland`; reacts to the `activelayout` raw IPC event; `Hyprland.dispatch("switchxkblayout current next")` on click | Live file is `plugins/bar/widgets/KeyboardLayout.qml`: **`scripts/keyboard.sh watch`** (XkbStateNotify) so Alt+Shift / Shift+Alt updates the label immediately; click → `keyboard.sh next` via `XkbLockGroup` (then xkb-switch / setxkbmap rotate). | `adapt-event` | **keep** | 2026-09-08: replaced 2s poll — group changes from `grp:alt_shift_toggle` did not reliably refresh the bar text. |
| `Bar/` (whole subtree) | `plugins/bar/` (`Bar.qml` engine, `widgets/*` + sibling `*.manifest.json`, `BarModel.js`, driven by `BarWidgetRegistry` + `shell.json` layout) | flat `Bar/Bar.qml` + `Bar/widgets/*` + `Bar/WindowsPopup.qml`, fixed layout, `QS_WIDGETS_ONLY`/`bar.widgetsOnly` branch to run headless under polybar | multiple | **transient → Phases 3/8** | Phase 3 moves widget hosting under the registry; Phase 8 ports the real `plugins/bar/Bar.qml` engine (T1 strut, T3 monitor, drag-ghosts dropped). Local-only widgets below get sibling manifests then. |
| `Services/Audio.qml` | `plugins/panels/audio/` + `bar/widgets/Microphone.qml` on `Quickshell.Services.Pipewire` | `Services/Audio.qml`: **two API surfaces**. (a) minimal — `volume`/`muted` + `setVolume`/`adjust`/`toggleMute` off `scripts/volume.sh` + `volume-listen.sh` (unchanged, for `local.volume`). (b) graph — `nodes.values` / `defaultAudioSink` / `defaultAudioSource` / `preferredDefaultAudioSink`+`Source`, a Pipewire-`nodes`-shaped view from `pactl -f json list` snapshots refreshed off a `pactl subscribe` stream. Node objects reused across refreshes (stable Repeater identity); each has a writable `audio.volume`/`audio.muted` that pushes back via `pactl set-{sink,source,sink-input,source-output}-{volume,mute}`. Four node kinds: `sink` / `source` / `stream` (sink-inputs) / `capture` (source-outputs — feeds the mic-in-use indicator). | `pactl` | **keep** | QS 0.3.0 local build ships the Pipewire QML module as a type-only stub (no libpipewire/daemon); the Mpris module DOES work (statically linked); machine runs PulseAudio proper. `pactl` follows either sound server (PipeWire via `pipewire-pulse`). |
| `Bar/widgets/{Mpd,Timer,Vpn,SysStats,Battery,Network,Bluetooth,Updates,Notifications,MenuButton,HelpButton,WallpaperButton,Separator}.qml`, `Bar/WindowsPopup.qml` | no upstream file (or Wayland/Arch-specific: `Microphone`, `SystemUpdate` is Arch, `Background`, …) | marcello-authored, backed by `scripts/*.sh` / `Services/*` | `local` | **keep** | Register in `BarWidgetRegistry` with sibling manifests at Phase 8. `Notifications` stays a thin `dunstctl` button (decision 4). `SysStats` stays 3 readouts (decision 6); **deprecated 2026-12-10**: off the default `shell.json`, its GPU packages dropped from `setup.sh`, files still deployed for existing layouts. `Timer`/`Vpn`/`Help`/`Mpd` have no upstream analogue at all. |
| `Bar/widgets/Weather.qml` | `plugins/panels/weather/{BarWidget,Panel,Model.js,status.sh}` | marcello-authored interim | `local` | **done 2026-08-31 (Phase 5)** | `plugins/panels/weather/` mirrored **verbatim** (X11-safe: `Panel`+`KeyboardPanel`+`FileView`+`curl`). `shell.json`: `local.weather` → `omarchy.weather`; the `local.weather` files stay as a disabled fallback. |
| `Bar/widgets/PowerButton.qml` | `plugins/panels/power/Panel.qml` (battery panel — **no** upstream session menu; that's `plugins/menu`, not ported) | marcello-authored interim session menu | `local` | **transient → Phase 5** | Decision 2026-08-30: port the upstream **battery** panel (T1) and summon it via `Super+Escape` (§9b); the session menu has no upstream QML analogue. Interim UI-convergence plan: [weather-power-ui-convergence.md](weather-power-ui-convergence.md). See migration §6. |
| `Commons/Util.qml` | `execDetached`/`execArgv` = bare `bash -lc` | **`loginShellCommand` / `omarchyBinDir`** — prepend `export PATH=$OMARCHY_PATH/bin:$PATH` before every login-shell command. Without it, menu JSONC actions that call `omarchy-*` are silent no-ops (login profile rebuilds PATH and drops the bin dir the QS process itself has). | `local` | **keep** | Upstream Arch/uwsm puts helpers on a profile PATH; Devuan login shells do not. Menu guard/provider `Process`es use the same helper. |
| `Commons/`, `Ui/` (everything not rowed above) | upstream | **byte-identical** — mirrored verbatim in Phase 2 (2026-08-30), incl. `Util.qml` (`wheelSteps`/`execArgv` re-added; **PATH wrap is a separate row above**), `BorderGeometry.js`/`BorderOverlay.qml` (ring→winding), and the `Text.PlainText` / `PanelHero.trailingControl` catch-up | — | — | If a diff shows a change here that isn't a new row, it's drift: reset to upstream. `Ui/qmldir` gained `ScreenMoveRemap`/`ToggleSwitch`, lost `SpeedTestOverlay` (rowed above). |
| `Ui/ScreenMoveRemap.qml` | watches `screen` **x/y** only (Hyprland monitor shuffle) | also watches **width/height**; remaps so X11 `ShapeInput` cannot stick at a previous mode width after Control Panel / xrandr resolution changes (right-side bar icons painted but not clickable). Bar + dock rebind island/pill `mask` on window resize as a second belt. | `local` | **keep** | Upstream Hyprland path rarely resizes an already-mapped output in place the way xrandr mode switches do. |

---

## Divergences that will be *added* by the migration (forward-looking)

These do not exist yet; they are the deltas each phase is expected to introduce,
recorded here so the bump-workflow expects them.

| Phase | File(s) | Divergence | Transform |
|---|---|---|---|
| 2 | `Commons/Color.qml` | derived `surface0/1/2` ramp from `selection`/`muted`/`lighter_background` (or `Util`-mix `background`→`foreground`); `mode` (light/dark) flag consumed by `picom`/`polybar` templaters | — |
| 3 | `services/PluginRegistry.qml`, `services/BarWidgetRegistry.qml` | **mirrored verbatim 2026-08-31** — no divergence. `PluginRegistry` scans `$OMARCHY_PATH/shell/plugins` (empty until Phase 4) + optionally `inotifywait`-watches `~/.config/omarchy/plugins` (needs `inotify-tools`; missing → a harmless 1s retry loop, no third-party live reload). | — |
| 3 | `services/AppLibrary.qml` + `AppSearch.js` + `services/hidden-entries.sh` | **done 2026-08-31 (LocalHost round-2).** `AppSearch.js` + `hidden-entries.sh` **verbatim**. `AppLibrary.qml`: dropped `import Quickshell.Wayland` + the whole `ToplevelManager` launch-feedback OSD block (`launch*` props, `beginLaunchFeedback`/`closeLaunchFeedback`/`maybeFinishLaunchFeedback`, the launch `Timer`s + `Connections`) and `remove()` (no hide-from-launcher UI here); `launch(entry)` takes the `DesktopEntry` object and calls **`entry.execute()`** (Quickshell-native — parses `Exec=`/field-codes/`Terminal=true`/DBusActivatable, detaches; no `gtk-launch` / login-shell / `XDG_DATA_DIRS` dependency), falling back to `gio launch <path>` then `gtk-launch <id>.desktop`. Upstream's `uwsm-app -- gtk-launch` is dropped. Kept `sortedEntries`/`entryName`/`entrySubtext`/`iconSource`/`refreshIcons` + the icon-index + hidden-entry scans; added `entryDisplayName` (title-cases all-lowercase `Name=`s, leaves "Firefox"/"GIMP"/"VLC media player" alone). `shell.qml` **S4 reverted** — `property AppLibrary appLibrary: AppLibrary { }` restored. Consumer: `plugins/bar/widgets/MenuButton.qml`. `iconSource` resolves via `Quickshell.iconPath` — `scripts/i3_bar` now `export QT_QPA_PLATFORMTHEME=gtk3` so `QIcon::fromTheme` picks up the session icon theme (Papirus-Dark via xsettingsd). **Flatpak + integrated AppImages** already come through `DesktopEntries` (their `.desktop` lives in an `$XDG_DATA_DIRS/applications` dir — `i3_bar` also force-appends the two flatpak export dirs to `XDG_DATA_DIRS` in case the session didn't). **Loose AppImages** (no `.desktop`): a `Process` scan of `~/Applications ~/AppImages ~/.local/bin ~/bin ~/Downloads ~/Desktop /opt` for `*.AppImage`, merged into `sortedEntries` as pseudo-entries (deduped by name against real desktop entries), `launch()` = `chmod +x` then `setsid -f <path>`. `MenuButton` calls `refreshAppImages()` on open. | `T1` |
| 4 | `plugins/osd/Osd.qml` | **done 2026-08-31.** `WlrLayershell` → X11; later **2026-09-03:** full-screen transparent `PanelWindow` replaced with content-sized `PopupWindow` on a 1px host strip (CenteredModal pattern) — picom glx was blacking tiled windows on volume/brightness keys. `grabFocus: false`. First-party auto-enabled, `keepLoaded`. `i3_volume`/`i3_brightness` → `omarchy-shell osd show` (dunst fallback). | `T1` |
| 4 | `plugins/polkit/PolkitAgent.qml` | **ported 2026-08-31, disabled by default.** `WlrLayershell` + `WlrKeyboardFocus.Exclusive` → `aboveWindows: true` + `focusable: root.dialogVisible` + `scripts/focus-polkit.py` (`XSetInputFocus` nudge). `Quickshell.Services.Polkit` present. `shell.json` `disabledPlugins: ["omarchy.polkit"]` — the session's `i3_polkit` (mate/xfce-polkit) holds the authority; opt-in = drop from `disabledPlugins` + disable `i3_polkit` + verify password input. | `T1` |
| 4 | `plugins/osd/OsdModel.js`, `plugins/polkit/PolkitModel.js` | mirrored **verbatim** (pure JS). | — |
| 4 | `scripts/focus-polkit.py` | `local` — sibling of `focus-window.py`; XSetInputFocus onto the largest *managed* (non-override-redirect) qs window (the polkit modal). Needs `python3-xlib`. | `T1` |
| 5 | `plugins/panels/bluetooth/Panel.qml` | **done 2026-08-31.** T1 via `Ui/KeyboardPanel` (no per-file `WlrLayershell`). Dropped `import Quickshell.Services.Pipewire` + the whole auto-audio-route block (`audioSinks`/`bluetoothAudioSink`/`setDefaultAudioSink`/`scheduleAudioOutputSwitch`/`switchPendingAudioOutput`/`audioSwitchTimer` + 3 props + the `scheduleAudioOutputSwitch(found)` call). `Quickshell.Bluetooth` kept as-is. `bin/omarchy-bluetooth-{device,power}` vendored (power: rfkill-guarded). | `T1`/`pactl` |
| 5 | `plugins/panels/network/Panel.qml` | **done 2026-08-31.** T1 via `KeyboardPanel`. `wl-copy` → `xclip`/`xsel`; `omarchy-launch-floating-terminal-with-presentation` → `i3_term --float -e`. `Quickshell.Networking` kept. `bin/omarchy-network-{status,band,password,qr}` vendored verbatim; `bin/omarchy-dns` vendored + `systemctl`→`sv`/`resolvconf`. | `T1` |
| 5 | `plugins/panels/power/Panel.qml` | **done 2026-08-31.** T1 via `KeyboardPanel`. `Quickshell.Services.UPower` kept. `bin/omarchy-{battery-status,battery-present,battery-low,power-present,system-stats,powerprofiles-list,powerprofiles-set,powerprofiles-init}` vendored verbatim (powerprofiles-* need `powerprofilesctl`). Battery panel, not a session menu. | `T1` |
| 5 | `plugins/panels/weather/` | **done 2026-08-31.** `manifest.json`/`BarWidget.qml`/`Model.js`/`Panel.qml`/`status.sh` mirrored **verbatim** — no Wayland/Hyprland/Pipewire (curl → wttr.in / open-meteo / open-meteo geocoding, `FileView` on `weather.json`). `bin/omarchy-weather-{status,location,icon}` + `omarchy-notification-{weather,send}` vendored verbatim (`omarchy-notification-send` is pure `busctl`→dunst; `busctl` present via elogind). `shell.json`: `local.weather` → `omarchy.weather`. **2026-09-03:** deleted the unused local Open-Meteo stack `shell/scripts/{weather,weather-forecast}.sh` (Milan/`METEO_CITY`); live weather is this panel only. | — (verbatim) |
| 5 | `plugins/panels/clock/Panel.qml` | **n/a.** The visible-bar clock (`plugins/bar/widgets/Clock.qml`, `omarchy.clock`) is the local minimal X11 clock — no calendar. The working calendar is the LocalHost popup-host `Bar/widgets/Clock.qml` on IPC target `calendar` (a `PopupCard` month grid); `$MOD+Ctrl+$ALT+d` → `omarchy-shell -q calendar toggle` already opens it. No upstream clock panel ported. | — |
| 5 | `plugins/panels/audio/` | **done 2026-08-31.** `Model.js` + `manifest.json` **verbatim**. `Panel.qml` (~800 lines, from upstream's 1248): `Quickshell.Services.Pipewire`/`.Mpris` imports + `PwObjectTracker`×3 + `PwNodePeakMonitor` + all `mpris*` wiring removed; `Pipewire.{defaultAudioSink,defaultAudioSource,nodes,preferredDefaultAudioSink,preferredDefaultAudioSource}` → `Audio.*` (see `Services/Audio.qml` graph API); `node.id` → `node.index`; `manageIpc:false` + explicit `IpcHandler` (matches bt/net/power); `outputIcon()` re-glyphed to the Material Design volume set (`󰕾`/`󰖀`/`󰕿`/`󰝟`, as `local.volume` used) — upstream's Waybar/FontAwesome set (U+F026–F028, U+EEE8) renders tiny/tofu in this Nerd Font build. **Dropped:** the input VU/peak meter (`PwNodePeakMonitor` — no pactl equal) and MPRIS stream-label enrichment (dropped for simplicity — per-app rows show the raw app name). `bin/omarchy-audio-{output-set-default,input-set-default,output-sink,sink-availability,output-volume,output-switch}` vendored verbatim (`wpctl` first-choice lines are harmless no-ops here); `omarchy-audio-tuning` = stub (no PipeWire filter-chains), `omarchy-restart-audio` → `pulseaudio -k`. `shell.json`: `local.volume` → `omarchy.audio`. **Smoke:** panel renders hero + OUTPUT (sink list + slider) + INPUT (source list + slider); default-device highlight, volume-name ladder, card positioning all correct. | `pactl` |
| 6 | `plugins/services/idle/Service.qml` | **done 2026-08-31.** 360-line Hyprland `IdleMonitor` (idle → screensaver window / lock / DPMS wake) reduced to ~70 lines: the idle-lock automation is **dropped** (manual lock only, AGENTS.md). Kept just the `StayAwake` bar-indicator contract — `stayAwake` bool ← `~/.local/state/omarchy/indicators/stay-awake`, `setIdleEnabled`/IpcHandler `toggle` flip it + run `xset s off -dpms` / `xset s on +dpms; xset s default`; re-asserts on a session that had it on. IpcHandler `target: "idle"` (`status`/`refresh`/`stayAwakeOn`/`stayAwakeOff`/`toggle`). `manifest.json` verbatim. | `T1`/adapt-poll |
| 6 | `plugins/services/nightlight/Service.qml` | **done 2026-08-31.** `manifest.json` + `NightlightModel.js` verbatim. `hyprsunset`/`hyprctl hyprsunset` → `redshift` one-shot (`-P -O <temp>` night / `-x` day). redshift is stateless → applied temp tracked in `~/.local/state/omarchy/nightlight.temp` (read on probe, written on apply); `enabled = temp < 6000`. IpcHandler `target: "nightlight"` (`status`/`refresh`/`enable`/`disable`/`toggle`). | `T3`/adapt-poll |
| 6 | `bin/omarchy-toggle-nightlight` | **done 2026-08-31.** Vendored + adapted: `hyprsunset`/`hyprctl` → `redshift` + same `nightlight.temp` state file; `--status` emits `{enabled,temperature}`; calls `omarchy-shell -q nightlight refresh`. For the CLI / a future keybind. | `T3` |
| 6 | `plugins/bar/indicators/Dnd.qml` | **done 2026-08-31 (decision 4).** Upstream reads/writes DND on the ported-out `omarchy.notifications` service → this profile keeps dunst: 5s poll of `dunstctl is-paused` → `root.paused`, `onPressed` → `dunstctl set-paused true|false`. | `adapt-poll` |
| 6 | `plugins/services/media/Service.qml` | **not ported** (836 lines) — the *service* only needs Pipewire for window-title enrichment, low value. But `Quickshell.Services.Mpris` itself **works** (statically linked into the `quickshell` binary — `nm` shows `qs::service::mpris::MprisPlayer`; the `Blackholed import URL` log line is benign, same as `Qt.labs.folderlistmodel` which also works). So `plugins/bar/widgets/Media.qml` (`omaxian.media`) covers MPRIS players directly (including MPD via `mpDris2`). `local.mpd` was retired. **2026-09-03:** every `Text {}` in `Media.qml` sets `textFormat: Text.PlainText` (4.0.2 remote-image hardening; this file is local so it was not in the upstream PlainText pass). | `local` |
| 6 | `plugins/services/battery/Service.qml` | **deferred** (clean, UPower). The Phase-5 `omarchy.power` panel already carries its own battery reads; port only if a bar battery *indicator* is wanted. | — |
| 6 | `plugins/bar/widgets/ActiveWindow.qml` | **excluded for now** (2026-09-01) — not a rejection, just not built. Adaptation path stays: `ToplevelManager.activeToplevel` → `i3-msg -t subscribe '["window"]'`. Revisit if a focused-window-title bar item is wanted. | `T3` |
| 8 | `plugins/bar/Bar.qml` | **done 2026-08-31.** `import Quickshell.Hyprland`→`Quickshell.I3`, `Quickshell.Wayland` dropped; `BarPanel` `WlrLayershell.namespace/.layer` → `aboveWindows: true` (X11 `XPanelWindow` auto-docks + `ExclusionMode.Auto` emits `_NET_WM_STRUT_PARTIAL` — verified: i3 reflows ws by `barSize`); `Hyprland.focusedMonitor` → `I3.focusedMonitor`; **`DragGhostPanel` + `BarMoveGhostPanel` components + their 2 `Variants` blocks deleted**; the in-slot `barDrag*`/`barMove*` state + handlers left inert. | `T1`/`T3` |
| 8 | `plugins/bar/widgets/Workspaces.qml` | **done 2026-08-31; click path restored 2026-09-13.** Upstream widget T3'd: `Quickshell.Hyprland`→`Quickshell.I3` for *state* (`I3.workspaces` / focused / monitor). Focus commands use `bash -c 'unset I3SOCK; exec i3-msg -q …'` (not `I3.dispatch` / `ws.activate()`): Quickshell.I3 does not reconnect after an i3 IPC restart (`PeerClosedError` → "IPC connection is not open"), so in-process dispatch can stay dead while the live socket still works. `unset I3SOCK` is still load-bearing for a stale env socket; `bash -c` (not `-lc`) avoids login-shell stalls. Multi-monitor left-click pull kept. Same `unset I3SOCK` guard in `I3Windows.qml`, `BindingMode.qml`, `scripts/power.sh`, `i3_bar`, `i3_autostart`. | `T3` |
| 8 | `plugins/bar/widgets/KeyboardLayout.qml` | **done 2026-08-31.** Replaced with the local X11 version (2s `Timer` poll of `scripts/keyboard.sh`), `moduleName` → `omarchy.keyboard-layout`; upstream `KeyboardLayoutModel.js` deleted. **Click-to-cycle 2026-09-03** — see the seeded KeyboardLayout row. | `adapt-poll` |
| 8 | `plugins/bar/widgets/Indicators.qml` | **done 2026-08-31 (Phase 6).** `defaultIndicatorEntries` → `["NightLight", "Reminder", "Dnd", "StayAwake"]` (`Reminder` re-added 2026-08-31 once `omarchy-reminder` was Devuan-ported — see Phase 9 row). Dropped `Dictation` (Wayland, not mirrored), `ScreenRecording` (no recorder on this box). | — |
| 8 | `plugins/bar/widgets/{Bluetooth,Network,Vpn,Updates,Notifications,Battery,SysStats,Mpd}.qml` + `*.manifest.json` | **done 2026-08-31 (bar-fill).** The `local` `Bar/widgets/*` copied into `plugins/bar/widgets/` as first-party `bar-widget` plugins, id `omaxian.<name>` (avoids the Phase-5 `omarchy.<name>` ids). `SysStats`/`Mpd` reshaped `Row`→`BarWidget`. `shell.json` layout expanded. **`local.weather` + `local.volume` removed 2026-08-31** (Phase-5 cleanup) once `omarchy.weather`/`omarchy.audio` landed — their `plugins/bar/widgets/` + `Bar/widgets/` files deleted and the two `!widgetsOnly` Loader refs dropped from `Bar/Bar.qml`; kills the `another handler … target weather` WARN. | `local` |
| 8 | `plugins/bar/widgets/Microphone.qml` + `.manifest.json` | **done 2026-08-31.** Mirrored; `Quickshell.Services.Pipewire` → `qs.Services` (`Audio.defaultAudioSource` / `Audio.nodes`), `PwObjectTracker` dropped. `inUse` highlight driven by `Audio._captures` (source-outputs), added to the graph for this. Click = mute, wheel = input vol, middle-click = `omarchy.audio`. `visible` only when a default source exists. Added to `shell.json` right cluster after `omarchy.audio`. | `pactl` |
| 8 | `plugins/bar/widgets/ActiveWindow.qml` | **excluded for now** — see the Phase 6 row and the "Not ported" list below. | `T3` |
| 8 | `plugins/bar/widgets/{MenuButton,HelpButton,PowerButton}.qml` + `*.manifest.json` | **done 2026-08-31 (LocalHost round-2).** Moved from the invisible `Bar/Bar.qml` host into the visible bar as first-party `bar-widget` plugins — `omaxian.menu` (launcher now on `shell.appLibrary`, not `scripts/apps.py`; keeps the `launcher`/`runner` IPC + `scripts/run.sh`), `omaxian.help` (`scripts/help-bindings.py`, `help` IPC), `omaxian.powermenu` (`scripts/power.sh` + `powermenu-header.sh`, `powermenu` IPC — id avoids the Phase-5 `omarchy.power` battery panel). Deleted from `Bar/widgets/`; `Bar/Bar.qml` drops the 3 instantiations. `omaxian.powermenu` bar glyph re-set to MDI `󰐥` (was a tiny/absent FontAwesome `` U+F011). `shell.json`: `omaxian.menu` → left, `omaxian.help` + `omaxian.powermenu` → right. Verified: all 3 render + popups open, launcher shows Papirus icons + title-cased names. | `local` |
| 8 | `Bar/widgets/Timer.qml` + `Bar/WindowsPopup.qml` | **dropped 2026-08-31.** Unused — no keybinding referenced the `timer` / `windows` IPC targets (only the retired `polybar/modules.ini`). Deleted; `Bar/Bar.qml` loses the `Timer {}` slot + the `WindowsPopup {}` block + the `menuButton` anchor stub. | — |
| 8 | `plugins/bar/widgets/WallpaperButton.qml` + `.manifest.json` | **done 2026-08-31.** Moved into the visible bar as `omaxian.wallpapers` (right cluster). Data source changed: `scripts/wallpapers-list.py` (hardcoded `~/wallpapers`, absent here) → a Qt `FolderListModel` over `~/.local/state/omarchy/current/theme/backgrounds/` (survives QS's `Blackholed import URL` warning). Pick → `omarchy-theme-bg-set` — **vendored + X11-adapted**: drops `omarchy-shell -q background set` (no `background` plugin ported), does `hsetroot -cover` (feh/xwallpaper fallback) + persists over `~/.config/i3/themes/default/wallpaper` + keeps the `current/background` symlink. Also vendored: `omarchy-theme-bg-{current,next}` (verbatim; `bg-next` for a cycle keybind). Deleted: `Bar/widgets/WallpaperButton.qml`, `scripts/wallpapers-list.py`, `scripts/wallpaper-set.sh`. Verified: 8 gruvbox thumbnails render, click swaps the wallpaper, `bg-next` cycles. | `local` |
| 8 | `marcello/.config/i3/wallpaper` + `wallpaper.sh` | **flattened 2026-09-01.** `~/.config/i3/themes/default/` and `~/.config/i3/themes/apply.sh` deleted, along with the untracked legacy `rofi/`, `polybar/`, `naivecalendar/` trees and their driver scripts. Wallpaper restore moved to `~/.config/i3/wallpaper.sh` (prefers `current/background`). **2026-09-06:** seeded `~/.config/i3/wallpaper` fallback image removed — `wallpaper.sh` exits 0 when the symlink is missing. | `local` |
| 8 | `plugins/bar/widgets/Clock.qml` | **done 2026-08-31.** The `calendar` month-grid `PopupCard` + `IpcHandler { target: "calendar" }` folded in from the retired LocalHost `Bar/widgets/Clock.qml`. `omarchy.clock` click behaviour: left → calendar, middle → alt format, right → `omarchy-menu-timezone`. `$MOD+Ctrl+$ALT+d` → `omarchy-shell -q calendar toggle` unchanged. | `local` |
| 8 | **LocalHost `Bar/` tree** | **retired 2026-08-31.** The whole `Bar/` dir deleted (`Bar.qml` + 13 dead `widgets/` copies). Every widget it hosted now lives in `plugins/bar/widgets/`: `omaxian.menu` / `omaxian.help` / `omaxian.powermenu` / `omaxian.wallpapers` + the `omarchy.clock` calendar fold; `timer` + `windows` dropped. `shell.qml` loses `import "Bar" as LocalHost` + the invisible host `Loader`; `i3_bar` comment updated (`QS_WIDGETS_ONLY` export left, now inert). Verified: 20 bar-widgets enabled, all popups + the calendar keybind work, no load errors. | `local` |
| 8 | `plugins/bar/widgets/SystemUpdate.qml` | **deferred** — Arch `checkupdates`; adapt to `apt list --upgradable` via `omarchy-cmd` before adding to the layout. | — |
| 9 | `plugins/panels/wifiqr/` | **done 2026-08-31.** `Model.js` + `manifest.json` **verbatim**; `omarchy-network-{qr,password}` vendored in Phase 5. `Panel.qml`: full-screen `WlrLayershell` scrim overlay → `Ui/CenteredModal` (content-sized centred card, no scrim). Verified: summon → centred card renders (shows "No active Wi-Fi connection" here — box is ethernet-only — but the QR grid / password-reveal path is intact), IPC toggle clean, no black-out. | `T1` (`CenteredModal`) |
| 9 | `plugins/panels/{speedtest,disk-speedtest}/` | **done 2026-08-31.** `Panel.qml` + `manifest.json` **verbatim** (they just drive `Ui/SpeedTestOverlay`, now `CenteredModal`-based). `bin/omarchy-{network-speedtest,disk-speedtest,cmd-present}` vendored verbatim (bash `ip route` / `/sys/class/{net,block}` / `curl` / `dd` — no systemd/Wayland). Verified live: `omarchy.speedtest` → centred dial cluster, **fast.com run measured 1,173 Mbps down** with the gauge sweeping live; `omarchy.disk-speedtest` → cluster + `omarchy-disk-speedtest`'s "need ≥2048MB free" error rendered on the card. Summonable from the network panel (`summonWifiQr`/`summonSpeedTest`) + `omarchy-shell shell summon omarchy.{speedtest,disk-speedtest}`. | `T1` (`CenteredModal`) |
| 9 | `bin/omarchy-reminder` + `bar/indicators/Reminder.qml` | **done 2026-08-31 (Devuan port).** `omarchy-reminder` rewritten: each reminder is a detached `setsid` `sleep` sleeper (argv0 `omarchy-reminder-sleeper` so `clear` `pkill -f`s it) + a state file `$XDG_RUNTIME_DIR/omarchy-reminders/r-<fire_epoch>-<minutes>-<rand>` holding the message — replaces `systemd-run --user --on-active` + `systemctl --user list-timers`. `show`/`show --json` (same JSON shape: `{count,active,tooltip,reminders[{unit,timer,minutes,message,label,remaining,remainingSeconds,at,atTime}]}`) / `clear` all reimplemented off the state dir; nothing survives a reboot (runtime dir wiped), same as the systemd version. `-i` → `omarchy-shell shell summon omarchy.reminders` (the ported QS overlay — see next row; a first rofi-based `-i` was dropped because the repo's `.rasi` theme files segfault rofi 1.7.5). `bar/indicators/Reminder.qml` is a verbatim mirror (polls `omarchy-reminder show --json`); re-added `"Reminder"` to `Indicators.qml` `defaultIndicatorEntries`. **On fire:** a **critical** (non-expiring) notification + `paplay /usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga`. Verified: set (±message), fire-on-time, alarm sound + toast, indicator lights, `clear` kills sleepers. | `adapt-poll` |
| 9 | `plugins/reminders/` (`ReminderFlow.qml`, `ReminderFlowModel.js`, `manifest.json`) | **done 2026-08-31.** `ReminderFlowModel.js` + `manifest.json` **verbatim**. `ReminderFlow.qml`: full-screen `WlrLayershell` scrim overlay → `Ui/CenteredModal` (small centred card, the two-step minutes→message `Keys.onPressed` prompt kept as-is). Summoned by `omarchy-reminder -i` → `omarchy-shell shell summon omarchy.reminders`. Verified: centred prompt card renders, no black-out. | `T1` (`CenteredModal`) |
| 10 | `plugins/panels/monitor/` | **done 2026-09-01.** From-scratch `local` plugin, not a port — upstream's `omarchy.monitor` (vendored, unported) is a brightness+fractional-scale+on/off panel with a different feature set; this is an xrandr resolution picker with autorandr-style per-topology profiles, replacing the hardcoded `i3_display.sh` (deleted). `bin/omarchy-monitor-{list,apply,set}`: `list` parses `xrandr --query` + lid state into JSON; `apply` is the decision engine (connected-output signature, laptop dropped when the lid is closed and another output remains → saved-profile replay, or a sensible laptop/dual/chained-external fallback that's immediately persisted) behind one `flock`-guarded writer of `~/.local/state/omarchy/monitor/profiles.json`; `set` is the panel's thin per-output mutator (mode/off/primary/position), re-snapshotting after every manual change. `Panel.qml`/`Model.js`/`manifest.json`: bar-icon dropdown (`Ui/KeyboardPanel`, `manageIpc:false` + own `IpcHandler`, matches bluetooth/network/power), one section per connected output with resolution pills + an off/on toggle (shown only when 2+ outputs are connected), no scale/brightness/mirror controls. `shell.json`: `omaxian.monitor` added to the right cluster after `omarchy.network`. `$MOD+Ctrl+d` (previously `i3_display.sh menu`, a no-op) → `omarchy-shell -q shell toggle omaxian.monitor`; the `exec_always` startup call and the watcher's re-apply call both → `omarchy-monitor-apply`. | `local` |

---

## 4.0.2 (2026-09-03)

Upstream `v4.0.2` (`omarchy-quattro/version`). Shell change vs v4.0.1 is almost
entirely `textFormat: Text.PlainText` (already present on every ported file)
plus the bar hide/show IPC below. Arch installer / SSH / CUPS / Plymouth /
notifications-plugin / unported plugins skipped.

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/bar/Bar.qml` | `IpcHandler { target: "omarchy.bar"; function syncHidden() }` so `omarchy-toggle-bar` can re-probe `bar-off` when the toggles-dir watch goes quiet | **done 2026-09-03.** Handler copied verbatim after the existing `FileView` watch. T1/T3 deltas from Phase 8 unchanged. | — | **keep** (T1/T3) + this hunk **converged** | Smoke: `omarchy-toggle-bar` hides the bar (parks off-screen, no strut); second call restores it. |
| `bin/omarchy-toggle` | generic flag file under `~/.local/state/omarchy/toggles/` | **verbatim 2026-09-03.** Pure bash, no Wayland/systemd. | — | **converged** | Needed by `omarchy-toggle-bar`. |
| `bin/omarchy-toggle-bar` | `omarchy-toggle bar-off` then `omarchy-shell -q omarchy.bar syncHidden` | **verbatim 2026-09-03.** `-q` already best-effort when the shell is down. | — | **converged** | No i3 keybind (upstream has none either); invoke from PATH. |
| `bin/omarchy-dns` | heredoc annotation comments (`omarchy:heredoc-expands paths=none`) on the NM drop-in and `resolved.conf` writers | **done 2026-09-03.** Comments only; existing `systemctl`→`sv`/`resolvconf` + NM DNS delta unchanged. | — | **keep** | No behaviour change. |
| `Ui/*` PlainText, ported panels/osd/polkit/reminders/tray | `textFormat: Text.PlainText` on `Text {}` | already present (Phase 2 catch-up). `Button`/`ConfirmDialog`/`Dropdown`/`MultiSelect`/`NumberField`/`OpticalGlyph`/`PanelActionButton`/`PanelHero`/`PanelSectionHeader`/`PanelToolTip`/`SearchableDropdown`/`Toggle`/`WidgetButton` are **byte-identical** to 4.0.2. | — | **converged** | Known T1/T2 rows (`KeyboardPanel`/`PopupCard`/`SpeedTestOverlay`/`qmldir`) unchanged. |
| `plugins/notifications/NotificationLogic.js` | strip `<img src>` before StyledText | **not ported** (dunst). | — | — | Recorded so a silent omission is not mistaken for drift. |

## 4.0.3 (2026-09-09)

Upstream tag **v4.0.3** (`OMARCHY_UPSTREAM_REF`). Quirk: `omarchy-quattro/version`
still reads `4.0.0.alpha` — trust the git tag / `describe`. Shell change is the
plugin **authentication / host-API boundary** (third-party plugins no longer
retain live `ShellRoot` / registry / lock-polkit services). Hermes / OpenClaw /
T3 / Cursor-CLI Arch installers and their menu rows are **not ported**. Impact
note: [v4_0_3.md](v4_0_3.md).

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `Ui/PluginBarApi.qml` + `services/AuthServiceStore.js` + `services/Plugin{Shell,Registry,BarWidgetRegistry,AppLibrary,BarState,FirstPartyService}Api.qml` | Detached facades + per-importer auth store so plugins cannot reach lock/polkit or the host shell | **copied verbatim 2026-09-09.** | — | **converged** | X11-safe; `PluginAppLibraryApi` sits in front of the port's AppLibrary deltas. |
| `Ui/qmldir` | registers `PluginBarApi` | **done.** Added the line; kept local `CenteredModal` / `FolderPicker`. | `local` | **keep** | |
| `services/PluginRegistry.qml` | `trustedCapabilities` / `stampHostCapabilities` / `__hostCapabilities` on clones | **done.** Hunks applied; **kept** `deployFrozen` / `omaxian-deploy.lock`. | `local` | **keep** | |
| `shell.qml` | AuthServiceStore + Plugin*Api factories; `configureBar` / panels / `ensureService` inject proxies; `serviceKeepLoaded` unload path; `publicPluginManifest` | **merged onto port** (not raw upstream). **Kept** S1–S5, `defaultsPath`→`shell.json`, deploy freeze, empty-read/remount, no `Style.scheduleRefresh()`. | multiple | **keep** (S1–S5 + local) + auth hunks **converged** | |
| `plugins/bar/Bar.qml` | `PluginBarApi` for non-first-party widgets; `setCenterHoverRevealSuppressed` | **done** on T1/T3 bar. First-party still gets live bar. | `T1`/`T3` | **keep** | |
| `plugins/panels/{weather,clock}/Panel.qml` | prefer `bar.setCenterHoverRevealSuppressed()` when present | **done** (weather keeps local safe-read). Clock panel tree retained. | — | **converged** (setter) | |
| `plugins/services/idle/Service.qml` | `idleConfig` also reads `shell.idleConfig` (facade path) | **expression only** on the X11 stay-awake stub. | `T1` | **keep** | Do not restore Hyprland IdleMonitor. |
| `plugins/polkit/manifest.json` | `omarchy.capabilities: ["authentication"]` | **done.** Still disabled by default in `shell.json`. | — | **converged** | |
| `plugins/lock/` | same capability + lock hardening upstream | **not ported** (`i3lock`). AuthServiceStore still ships for polkit. | — | — | |
| `bin/omarchy-theme-set` | calls `omarchy-theme-set-hermes` / `-t3code` | **skipped** — port script is the X11 rewrite; those helpers are Arch/app-skin only. | `local` | **keep** | |
| Hermes / OpenClaw / T3 / Perplexity / Muse / Cursor-CLI installers + menu AI rows | Arch `omarchy-install-ai-*` / `omarchy-pkg-*` | **not ported.** Port menu overlay stays stripped of Install/Remove AI trees. | — | — | |
| `config/kitty` / `etc/xdg/kitty` | `allow_remote_control socket-only` | **done** in `omaxian/.config/kitty/kitty.conf`. Archcraft `i3/kitty/` dropped; `i3_term` / `i3_music` use that path. | — | **converged** | Upstream moved system defaults to `/etc/xdg/kitty`; Omaxian keeps a full user conf. |

## 4.0.4 (2026-09-16)

Upstream tag **v4.0.4** (`OMARCHY_UPSTREAM_REF`). Quirk: `omarchy-quattro/version`
still reads `4.0.0.alpha` — trust the git tag / `describe`. Release is
**linux-omarchy** kernel + matching DKMS headers + Limine defaults. Impact
note: [v4_0_4.md](v4_0_4.md).

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `shell/` (entire tree) | unchanged vs v4.0.3 | **no port work** — byte-identical to previous pin | — | — | Confirmed with `diff -rq` against a v4.0.3 snapshot. |
| `bin/omarchy-install-gaming-xbox-controllers` | small update | **not ported** (Arch gaming) | — | — | Sole `bin/` difference in the tag range. |
| `install/hardware/*`, Limine, kernel migrations / tests | Arch ISO path | **not ported** | — | — | |

## 4.5.0 (2026-11-05)

Upstream tag **v4.5.0** (`OMARCHY_UPSTREAM_REF`, SHA `ac2690c…`). Quirk:
`omarchy-quattro/version` still reads `4.0.0.alpha` — trust the git tag /
`describe`. Stable 4.5 over rc3: 102 commits. GitHub compare lists only 300
files, so the shell diff is from a local rc3 snapshot. Impact note:
[v4_5_0.md](v4_5_0.md). Branch: `port/omarchy-v4.5.0`.

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `Ui/{Button,Dropdown,MultiSelect,OpticalGlyph,PanelSlider,SearchableDropdown}.qml` | slider end, dropdown second-click, button measure, glyph centering | **remirrored** (were byte-identical to rc3) | — | **converged** | |
| `plugins/agents/collectors.py` | Codex `.jsonl.zst` rollouts | **remirrored** | — | **converged** | Uses `compression.zstd` when the interpreter has it. |
| `plugins/bar/Bar.qml` | tooltip hidden until surface scale matches the bar | **merged** onto T1/T3 bar | `T1`/`T3` | **keep** | |
| `plugins/bar/widgets/Tray.qml` | symbolic icons painted through alpha, not MultiEffect colorization | **merged** | — | **keep** | Port still uses `anchors.centerIn` for icon placement. |
| `plugins/emojis/Emojis.qml` | no-match column width + elide | **merged** | `T1` | **keep** | |
| `services/PluginRegistry.qml` | skip `__pycache__` reload loops | **already kept** — port skips any path containing `__pycache__` | `local` | **keep** | Deploy freeze unchanged. |
| `plugins/services/nightlight/Service.qml` + `bin/omarchy-toggle-nightlight` | hyprsunset identity matrix when off | **skipped** | `local` | **keep** | Port already resets with `redshift -x` at day temperature. |
| `bin/omarchy-agent-account-{add,rename,state}` | refuse bare `--reauth`; rename hint includes provider; dangling shared symlink | **remirrored** (were identical to rc3) | — | **converged** | |
| `bin/omarchy-battery-status` | ignore unreadable sysfs rate | **merged** `read_sysfs_number` | `local` | **keep** | Port still uses BAT-only UPower match and English status lines. Upstream “100% on AC while discharging” line has no counterpart here. |
| `bin/omarchy-system-stats` | `LC_ALL=C top`, comma → space | **remirrored** | — | **converged** | |
| `bin/omarchy-notification-send` | `--transient` hint | **merged** onto dunst sender (no `--action` buttons) | `local` | **keep** | |
| `bin/omarchy-capture-screenrecording` | stay quiet when stop finds no file | **already quiet** | `local` | **keep** | X11 Flatpak recorder rewrite. |
| background, clipboard, lock, notifications, dropbox, media, keyboard-layout model | quattro backports | **not ported** | — | — | Same deferrals as rc2. |
| i18n `cli.json` / `menu.json`, themes, `default/` | translations + templates | **install.sh** | — | — | Port menu/agents overlays still win. |

---

## 4.5.0-rc3 (2026-11-02)

Upstream tag **v4.5.0-rc3** (was pin; SHA `8d19ad7…`). Quirk:
`omarchy-quattro/version` still reads `4.0.0.alpha` — trust the git tag /
`describe`. Small RC over rc2 (28 commits): DST-safe clock tick, PluginRegistry
multi-kind enable fix, Arch update/sudo/sshd, Hyprland fullscreen bar mask.
Impact note: [v4_5_0_rc3.md](v4_5_0_rc3.md). Branch: `port/omarchy-v4.5.0-rc3`. Pin moved to **v4.5.0**.

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/panels/clock/WallClock.qml` + `BarWidget.qml` / `Panel.qml` / `Model.js` | epoch `Timer` replaces `SystemClock` (DST fold) | **remirrored** — kept `calendar` IPC alias + Settings schema | — | **keep** (alias/schema) | `msUntilNextTick` exported from Model.js. |
| `services/PluginRegistry.qml` | multi-kind clone `plugins[]` filter; enable keyed on bar presence | **merged** — kept `deployFrozen` / deploy lock / pycache skip | `local` | **keep** | `restoreCloneSource` / `setEnabled` match upstream aside from freeze. |
| `plugins/bar/widgets/Tray.qml` | `Math.round` tray icon x/y | **N/A** — port uses `anchors.centerIn` | — | — | Larger tray-section remirror still deferred. |
| `plugins/bar/Bar.qml` + `BarModel.js` | Hyprland fullscreen input mask / `fullscreenOn` | **skipped** | — | — | X11 bar has no WlrLayershell strip mask. |
| `bin/omarchy-locale-generate` | single-locale `localedef` + `cd /` | **merged** — `$OMARCHY_PATH` registry | `local` | **keep** | Avoids full `locale-gen` rebuild. |
| `bin/omarchy-theme-set`, `omarchy-capture-screenrecording` | OWE stderr / Omacut i18n | **no change** | — | — | Port lacks those code paths. |
| `bin/omarchy-bar`, channel/update/sudo/sshd/pacman/hyprland-* | Arch / Hyprland | **not ported** | — | — | |

---

## 4.5.0-rc2 (2026-10-28)

Upstream tag **v4.5.0-rc2** (was pin; SHA `5978d93…`). Quirk:
`omarchy-quattro/version` still reads `4.0.0.alpha` — trust the git tag /
`describe`. Feature RC: i18n, OverlayWindow, notifications rewrite, dock,
elsewhen, Appearance/intros, agents expansion. Impact note:
[v4_5_0_rc2.md](v4_5_0_rc2.md). Branch: `port/omarchy-v4.5.0-rc2`. Pin moved to
**v4.5.0-rc3**; deferred plugins below remain deferred.

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `Commons/{I18n,Plural,Numbers,Translations,AudioNodes*,Input*,IpcRegistry,ShellIpc,UntypedInput,Color,Border,qmldir}` | new / updated | **remirrored** | — | **converged** | I18n reads `default/i18n` (seeded by `install.sh`). |
| `Commons/Style.qml` | notch/iconSize + `reduceMotion`/`duration`/`easeOut` + hyprctl animations | **merged** — kept static radii/font; took new bar tokens + motion helpers; **no** hyprctl/`Hyprland` | `drop-hyprctl` | **keep** | `reduceMotion` not compositor-driven on X11. |
| `Commons/Util.qml` | `itemContainsPoint` / `isVideoPath` / `readingKey` / tray layout sections | **merged** — kept `omarchyBinDir`/`loginShellCommand`/`plain`/`notify` | `local` | **keep** | |
| `Ui/OverlayWindow.qml` | fullscreen WlrLayershell + Hyprland scale gate | **X11 shim** (`PanelWindow`, near-opaque fill, no Wayland) | `T1` | **keep** | Callers must drop `WlrLayershell.*` attached props. Prefer `CenteredModal` for card-only overlays. |
| `Ui/*` kit (excl. PopupCard/KeyboardPanel/SpeedTestOverlay/CenteredModal/FolderPicker/ScreenMoveRemap) | 4.5 updates | **remirrored** | — | **converged** | Delta files still pending merge. |
| `bin/omarchy-{language,i18n,locale-generate}` + `~/.xsessionrc` | uwsm/Hyprland LANG apply | **ported** — `session-env` + `environment.d`; registry via `$OMARCHY_PATH` | `local` | **keep** | |
| `plugins/agents/` + `collectors.py` + assets | 23 providers, accounts, sync, I18n | **remirrored** | — | **converged** | Uses port `KeyboardPanel` (T1) including lazy `content:` — do not rewrite to eager children. |
| `bin/omarchy-agent{,-prompt,-crash}`, `omarchy-default-agent`, `omarchy-agent-usage-*`, `omarchy-agent-account-*` | full CLI surface | **ported** — `wl-copy`→`xclip`; no `omarchy-pkg-present`; usage-update sets `OMARCHY_PATH` | `local` | **keep** | Arch `omarchy-install-*` / mise still upstream calls when present. |
| `bin/omarchy-launch-{tui,browser}` | uwsm-app / handoff | **X11** — `i3_term` / private-flag browser | `local` | **keep** | Needed by agent launch + account-add. |
| `shell.json` | agents on default right cluster | **added** `omarchy.agents` after keyboard-layout | `local` | **keep** | User `~/.config/omarchy/shell.json` not overwritten. |
| `shell.qml` | IpcRegistry/ShellIpc, BrightnessKeys, BackgroundIntro, panel ListModel | **merged** — kept S1–S5 + deploy freeze + shellHasUserConfig; stubbed BrightnessKeys/BackgroundIntro; dropped Hyprland import | multiple | **keep** | Intro/brightness deferred. |
| `services/PluginRegistry.qml` + auth API facades | 4.5 registry + I18n paths | **merged** deploy freeze / pycache skip; remirrored Shell/BarState/FirstParty APIs | `local` | **keep** | |
| `services/AppLibrary.qml` | terminal → `omarchy-launch-tui` | **merged** terminalCommand path onto X11 setsid/gtk-launch launch | `local` | **keep** | |
| `plugins/panels/elsewhen/` | world clock + globe | **ported** — QML/assets verbatim; `timedatectl` → `omarchy-timezone-{list,current,set}` (zoneinfo + pkexec) | `local` | **keep** | Stock `shell.json` places after `omarchy.clock`. Needs `curl` (Open-Meteo / GitHub); `jq` optional for handles. |
| `bin/omarchy-timezone-{list,current,set}` + `omarchy-menu-timezone` | Arch `timedatectl` | **local** helpers; menu-timezone calls them | `local` | **keep** | Shared by Elsewhen “here” picker and Update → Timezone. |
| `plugins/panels/{power,weather,clock}` | 4.5 I18n + lazy `content:` | **remirrored** — KeyboardPanel lazy content; power/clock keep Settings `schema` overlays; clock keeps `calendar` IPC alias | — | **keep** (schema/alias) | weather keeps local `status.sh` if present. |
| `plugins/panels/bluetooth` | Pipewire auto-route + lazy content | **remirrored** — dropped Pipewire import + audio-route block | `pactl` | **keep** | |
| `plugins/panels/network` | captive portal / OWE + lazy content | **remirrored** — `wl-copy`→`xclip`/`xsel`; Custom DNS → `i3_term --float` | `T1`/`xclip` | **keep** | |
| `plugins/panels/audio` | Pipewire/Mpris panel | **remirrored** — `Audio.*` graph (`pactl`); `node.index`; no Pw*/Mpris | `pactl` | **keep** | |
| `plugins/panels/{wifiqr,speedtest,disk-speedtest}` | OverlayWindow / SpeedTestOverlay | **remirrored** — wifiqr `CenteredModal`; speedtests keep `SpeedTestOverlay` + `anchorWindow` (overlay now has 4.5 I18n/RTL/duration) | `T1` | **keep** | |
| `plugins/{osd,reminders,emojis}` | OverlayWindow consumers | **remirrored** — drop Wayland/`WlrLayershell.*`; use X11 `Ui/OverlayWindow` shim | `T1` | **keep** | |
| `plugins/polkit` | WlrLayershell Exclusive | **remirrored** — `aboveWindows` + `focusable` + `focus-polkit.py`; **2026-10-30** focus nudge + 220ms retry, re-nudge when PAM switches to password | `T1` | **keep** | Still disabled by default. |
| `plugins/menu` | OverlayWindow + pacman guards + bar-widget | **remirrored** — `CenteredModal` + `FilterInput`; `dpkg-query` guards; `loginShellCommand`; bare AppLibrary unwrap; `kinds: ["menu"]` only (no BarWidget). **2026-10-30:** re-focus FilterInput when modal opens (rowsLoaded race). | `T1`/`local` | **keep** | |
| `plugins/notifications`, upstream `plugins/dock`, lock, clipboard, OWE/intros, BrightnessKeys, BackgroundIntro | new / rewritten | **not this pass** | — | — | See impact note. |

---

## 4.0.6 (2026-10-20)

Upstream tag **v4.0.6** (`OMARCHY_UPSTREAM_REF`, SHA `237f1b4…`). Quirk:
`omarchy-quattro/version` still reads `4.0.0.alpha` — trust the git tag /
`describe`. OpenClaw migration/update path, lock-before-suspend, Limine
console / non-Latin vconsole. Impact note: [v4_0_6.md](v4_0_6.md).

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `shell/` (except lock) | unchanged vs v4.0.5 | **no port work** — byte-identical to previous pin | — | — | Confirmed with `diff -rq` against a v4.0.5 snapshot. |
| `plugins/lock/Service.qml` | `currentlyLocked()` for suspend lock | **not ported** | — | — | Port lock is `i3lock-omaxian` + `xss-lock`. |
| `bin/omarchy-agent`, OpenClaw install/launch/remove | OpenClaw package / own-install guards | **agent launch ported in 4.5**; OpenClaw install/launch/remove **not ported** | — | — | mise / own CLI when present; no Arch OpenClaw seed. |
| migrations / mkinitcpio vconsole / OpenClaw tests | Arch ISO + update path | **not ported** | — | — | |

## 4.0.5 (2026-10-18)

Upstream tag **v4.0.5** (`OMARCHY_UPSTREAM_REF`, SHA `94a8fbc…`). Quirk:
`omarchy-quattro/version` still reads `4.0.0.alpha` — trust the git tag /
`describe`. Qt 6.12 palette qualification, bar startup coalescing, calendar
UTC grid, agents usage expiry, Wi-Fi QR / audio sink / cmd-present hardening.
Impact note: [v4_0_5.md](v4_0_5.md).

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `Commons/Border.qml` + byte-identical `Ui/{Button,ButtonGroup,CursorSurface,MultiSelect,NumberField,OpticalGlyph,PanelActionButton,PanelHero,PanelSectionHeader,PanelSeparator,PanelSlider,PanelToolTip,SearchableDropdown,TextField,Toggle,ToggleSwitch}.qml` | `import qs.Commons as Commons` + bare `Color.*` → `Commons.Color.*` | **copied verbatim** | — | **converged** | Mechanical Qt 6.12 singleton fix. |
| Port-local + delta files that used bare `Color.*` | same qualify pattern | **qualified in place** (Style / PopupCard / KeyboardPanel / SpeedTestOverlay / ConfirmDialog / Dropdown / Panel / WidgetButton / Tray / panels / osd / polkit / menu / emojis / reminders / agents / shell / Bar / Indicators + every `omaxian.*` local widget/settings/dock/controlpanel / `CenteredModal` / `FolderPicker` / `BarPalette`) | — | **keep** (deltas) + qualify **converged** | Never leave bare `Color.` next to `import qs.Commons`. |
| `shell.qml` | `//@ pragma OmarchyLoadPatch`; keep `__sourceDir` on public third-party manifests; `Commons.Color.load*` | **merged.** Kept S1–S5 + `UseQApplication`, shell.json path, deploy freeze, no `Style.scheduleRefresh()`. | multiple | **keep** (S1–S5 + local) | `__sourceDir` fix is #11925 (third-party plugin scripts). |
| `plugins/bar/Bar.qml` | `pluginObjectOwners: new Map()`, `schedulePluginBarApiSync` / layout snapshot, inline popout sync, `Math.floor` indicator, hover-guarded `cursorShape` | **merged** onto T1/T3 bar. | `T1`/`T3` | **keep** | Bar startup stall fix (#11015). |
| `plugins/bar/widgets/Indicators.qml` | single-orientation `Loader` (stops doubled indicator processes) | **done.** Kept X11 `defaultIndicatorEntries` + `alwaysShowIndicators` settings-bag wrapper. | — | **keep** | |
| `plugins/panels/clock/{Model.js,Panel.qml}` | UTC month grid / `stepMonth`; `viewDate` at local noon | **done.** Kept port `clockNeedsSeconds` + second-bearing formats. | — | **keep** (seconds) + UTC **converged** | |
| `plugins/agents/Panel.qml` + `bin/omarchy-agent-usage-claude` | expired usage windows → 0% | **done** (panel + collector). Launch is `omarchy-agent --pick` (4.5). | — | **keep** | |
| `bin/omarchy-cmd-present`, `omarchy-network-qr`, `omarchy-audio-output-sink` | `--` operand; empty `route_device`; EasyEffects 8 / `pw-link` | **copied verbatim** | — | **converged** | `pw-link` no-ops without PipeWire. |
| `bin/omarchy-launch-editor` | `--` before editor args | **`--` applied** on X11 `i3_term` / `setsid` path. | `local` | **keep** | |
| `bin/omarchy-launch-webapp`, `omarchy-cmd-{default-browser,browser-handoff}`, `omarchy-launch-browser` | Chromium handoff / mimeapps | **not taken** — port webapp stays `xdg-open`; no `uwsm`. | `local` | **keep** | |
| `bin/omarchy-restart-shell`, `omarchy-system-shutdown` | longer kill wait / systemd-inhibit | **skipped** — port keeps picom-safe restart + `omarchy-host poweroff`. | `local` | **keep** | |
| `plugins/services/idle/*`, upstream `plugins/panels/monitor/`, lock/notifications/clipboard/… | IdleMonitor timeout-0; hyprctl display toggle; Arch/Hyprland | **not ported** (idle stay-awake stub; omaxian.monitor is local xrandr). | — | — | |
| Hermes / OpenClaw / gaming / pacman / Limine / kernel / OPR priority | Arch ISO / package ring | **not ported** | — | — | `install.sh` still refreshes `themes/` + `default/` from the pin. |

## 2026-09-03 follow-up (post 4.0.2)

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/bar/widgets/KeyboardLayout.qml` + `shell/scripts/keyboard.sh` | Hyprland `switchxkblayout current next` on click | Click → `keyboard.sh next` (`XkbLockGroup`). Label from **`keyboard.sh watch`** (XkbStateNotify), not a poll. | `adapt-event` | **keep** | 2026-09-08. |
| `plugins/bar/widgets/Media.qml` | `plugins/services/media/` (not ported) | All `Text {}` use `textFormat: Text.PlainText` so MPRIS titles cannot trigger Qt AutoText `<img src>` fetches. | `local` | **keep** | Matches 4.0.2's tray/panel hardening; this widget is port-authored so it was not in the upstream file list. |
| `shell/scripts/weather.sh`, `shell/scripts/weather-forecast.sh` | none (local leftover) | **deleted.** Unused Open-Meteo + Milan/`METEO_CITY` stack from the pre-`omarchy.weather` eww/Bar widget. | — | — | Live weather is `plugins/panels/weather/` + `omarchy-weather-*`. |
| `plugins/panels/controlpanel/` | none | **local** tabbed panel (audio / bluetooth / wallpaper / theme / monitor) behind `omaxian.controlpanel` on the default bar. IPC: `showTab <name>` plus compat `theme` / `wallpapers` toggles (those standalone bar widgets are off the default layout). **4.5 I18n:** audio/bluetooth tabs + Model helpers use catalog keys (`audio.*` / `bluetooth.*` incl. rotating phrases); sidebar/wallpaper/theme/monitor use those where they map, else `controlpanel.*` with English fallbacks. **Audio DSP:** `AudioTab` resolves volume/mute through `omarchy-audio-output-sink` (EasyEffects / speaker-tuning), watches `easyeffectsrc`, filters sinks via `omarchy-audio-sink-availability` + `AudioNodes.platformHides`. | `local` | **keep** | No upstream counterpart. Menu Style → Theme/Background and Alt+Ctrl+T use these. |
| `plugins/panels/settings/Panel.qml` | none | **local** tabbed editor. **2026-09-04:** `CenteredModal` → Quickshell `FloatingWindow` (real i3 toplevel). i3 rule `title="^Omaxian Settings$"` floats, focuses, centres, `border none`. Title-strip drag via `startSystemMove()`. | `local` | **keep** | Super+Ctrl+S / menu Setup → Settings. Bar tab hides `barWidget.deprecated: true` widgets from the available list (2026-12-10). |
| `bin/omarchy-restart-shell` | (X11 port) | Self-`setsid` once before kill/relaunch so a menu-invoked restart (via QS `execDetached`) is not SIGHUP'd mid-flight when QS dies. | `local` | **keep** | Without detach, Update → Process → Shell left the bar gone. |
| `default/omarchy/omarchy-menu.jsonc` | Arch/Hyprland full tree (Install/Remove/AUR/hyprland/…) | Port subset: System, Learn (+ Debian/Devuan/Community), Trigger (capture OCR/QR/screenrecord, share, emoji), Style, Setup (Settings, Defaults, Config i3/picom/dunst), Update (wifi/bt restart). About → `https://omaxian.org`. Style theme/background → controlpanel `showTab`. `install.sh` overlays this file after copying upstream `default/`. | `local` | **keep** | Overlay-merge cannot delete items, so the file is replaced, not extended. |
| `bin/omarchy-default-{browser,terminal,editor}`, `omarchy-launch-editor`, `omarchy-restart-{wifi,bluetooth}`, `omarchy-launch-discord-community` | Hyprland/`uwsm`/`xdg-terminal-exec` originals | X11 ports: no `uwsm`; TUI editors via `i3_term --float`; terminal preference writes `xdg-terminals.list` (+ notify if `xdg-terminal-exec` missing). | `local` | **keep** | Menu Setup → Defaults / Update → Hardware / Learn → Community. |
| `bin/omarchy-capture-{text,qr,region,screenrecording}`, `omarchy-gpu-screen-recorder` | `grim`/`slurp`/`hyprpicker`/`gpu-screen-recorder` | `maim`+`tesseract`/`zbarimg`+`xclip`; region via `slop`/`xrandr`; recorder via Flatpak `com.dec05eba.gpu_screen_recorder` (PATH fallback). No webcam overlay. | `local` | **keep** | Menu Trigger → Capture; bar `ScreenRecording` indicator re-enabled. |
| `bin/omarchy-file-select`, `omarchy-menu-share`, `omarchy-localsend` | portal + `wl-paste` + `systemd-run` localsend | Portal chooser with `zenity` fallback; clipboard via `xclip`; LocalSend via Flatpak/`setsid` (no systemd). | `local` | **keep** | Menu Trigger → Share. |
| `plugins/emojis/` + `bin/omarchy-menu-emoji{,-insert}` | `WlrLayershell` overlay + `wl-copy`/`wtype` | **T1** `Ui/CenteredModal`; insert via `xclip` + `xdotool shift+Insert`. | `T1` | **keep** | Menu Trigger → Emoji. |
| `plugins/bar/widgets/ThemeButton.qml` (`omaxian.themes`) | `omarchy.image-picker` (not ported, needs vips) | Thumbnail grid of `preview.png`; pick → `omarchy-theme-set`. | `local` | **keep** | Replaces the upstream carousel. |
| `plugins/menu/` (`Menu.qml`, `MenuModel.js`, `manifest.json`) | full-screen `WlrLayershell` overlay + pacman `guardHelpers` + `kinds: ["menu","bar-widget"]` | **done 2026-09-03.** T1 via `Ui/CenteredModal` (no scrim). `MenuModel.js` `guardHelpers()` uses `dpkg-query -W` instead of `pacman -Q`. Manifest `kinds: ["menu"]` only — the bar cat stays `omaxian.menu`. Guard/provider `Process`es wrap scripts with `Util.loginShellCommand` (same PATH fix as `Util.execDetached`). `mergeAppRows` accepts bare `AppLibrary.sortedEntries` rows (omaxian unwrap for dock) as well as upstream `{ entry }` wrappers — without that, Apps + typeahead search stayed empty. | `T1` | **keep** | Super+L / left-click `omaxian.menu` summons this plugin. |
| `plugins/bar/widgets/MenuButton.qml` | local launcher PopupCard over `AppLibrary` | Left-click + `launcher` IPC → `shell.toggle("omarchy.menu")`. Launcher PopupCard removed. Right-click / `runner` IPC unchanged. **Glyph** from layout `settings.icon` / `settings.iconFont` via `BarWidget.setting()` (default U+F011B cat). | `local` | **keep** | Unifies Super+L with the Omarchy palette; user-editable icon in `shell.json`. |
| `Ui/WidgetButton.qml` optical icon path | always `paintedSize: Style.bar.iconSize` (~12) for PUA glyphs | **keep** — `resolvedIconPaintedSize/Canvas = max(bar icon tokens, fontSize)` so oversized logos (`MenuButton` `display+2`) are not shrunk by the 4.5 OpticalGlyph path. | `local` | **keep** | Status icons that leave default `fontSize` stay at bar `iconSize`. |
| `bin/omarchy-menu{,-select,-input,-plugin,-keybindings,-timezone}` + `omarchy-launch-{webapp,floating-terminal-with-presentation,config-editor}` + `omarchy-system-{lock,logout,reboot,shutdown}` + `omarchy-toggle-{enabled,idle,notification-silencing}` + `omarchy-plugin-{list,enable,disable,add,clone,remove}` | Hyprland/`uwsm`/`systemctl`/`timedatectl` originals | X11/elogind/i3 wrappers. Timezone writes `/etc/timezone` + `/etc/localtime`. Notifications toggle is `dunstctl`. | `local` | **keep** | Only the helpers kept JSONC rows actually call. |
| Port-authored plugin ids | `local.*` | **Renamed 2026-09-03** to `omaxian.*` (`id`, `moduleName`, IPC targets, `shell.json`, i3 `shell toggle`). | `local` | **keep** | Distinguishes from upstream `omarchy.*`. Retired `local.weather` / `local.volume` / `local.mpd` names left as history (plugins already gone). |

## Agents meter (2026-10-11) — superseded by 4.5 + 2026-10-30 UX

Historical first meter-only pass. Current state is the 4.5.0-rc2 rows above
(`plugins/agents/`, agent bins, stock `shell.json`) plus the menu/hotkey close:

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `default/omarchy/omarchy-menu.jsonc` | `setup.default.agent.*` (branded `iconFont: omarchy`) | **ported** — same actions/checked; Nerd Font `󰚩` / Copilot `` (no omarchy.ttf) | `local` | **keep** | Needed by `omarchy-agent --pick` when no default is set. |
| `config/i3/config.d/02_keybindings.conf` | Hypr `SUPER+SHIFT+CTRL+A` → `omarchy-agent --pick` | **added** `$MOD+Shift+Ctrl+a` | `local` | **keep** | |

## 4.6.0-rc1 (2026-11-27)

Impact note: [v4_6_0_rc1.md](v4_6_0_rc1.md).

| File | Upstream | omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/agents/Panel.qml` | wlr `ToplevelManager` focus, `uwsm-app` launch | `i3-msg` focus by class, else `gtk-launch` | `T3` | **keep** | |
| `plugins/agents/Panel.qml` | theme / plugin / app / game starter tiles | theme and plugin only | `local` | **keep** | App and game skills and Game Vibes are not ported. |
| `plugins/agents/` | `omarchy.local-models` service | absent; the panel's null checks leave local models out | — | **keep** | Some add-screen copy still mentions local models. |
| `plugins/panels/tailscale/` | full panel | `TailscaleIcon.qml` only | — | **keep** | Imported by the agents panel. |
| `Ui/qmldir`, `Ui/ScreenMoveRemap.qml` | removed | kept | `T1` | **keep** | Port bar and dock use it. |
| `plugins/bar/**` (`Bar.qml`, `BarModel.js`, `Tray`, `Workspaces`, `ScreenRecording`) | bar changes | port version | — | **keep** | Only the changes listed in the rows below are merged. |
| `plugins/bar/widgets/Indicators.qml`, `Bar.qml` | hover zone replaces the centre-section peek; blocks mirror by `fixedEdge` | hover zone merged; `fixedEdge` only places the zone, blocks are not mirrored | `local` | **keep** | `Bar.fixedEdgeFor` derives the edge from the section. |
| `plugins/panels/monitor/` | rebuilt display panel | port xrandr panel | — | **keep** | |
| `plugins/menu/Menu.qml`, `services/AppLibrary.qml`, `services/hidden-entries.sh`, `plugins/services/idle/Service.qml`, `shell.qml`, `Ui/KeyboardPanel.qml` | changes | port version | — | **keep** | Not merged for 4.6.0-rc1. |
| `bin/omarchy-tray-context-menu` | `hyprctl cursorpos` + monitor scaling | `xdotool getmouselocation` | `drop-hyprctl` | **keep** | |
| `plugins/menu/Menu.qml` | Delete on an app asks to uninstall it | Delete unbound | `local` | **keep** | `AppLibrary.qml` has no `remove()`. |
| `bin/omarchy-install-ai-cli` | installs from pacman | checks `PATH`, wires dispatcher and instructions | `local` | **keep** | |
| `bin/omarchy-agent-make` | omarchy skills, app and game | omaxian skill, theme and plugin | `local` | **keep** | |
| `bin/omarchy-agent-account-add`, `bin/omarchy-default-agent` | `omarchy-agent-launcher` per agent | dropped | `local` | **keep** | `omarchy-agent-launcher` is not ported. |
| `services/AppLibrary.qml` (icon sets) | drawn icons found by the icon index | lists the hicolor links into `current/icons` and prefers those names | `local` | **keep** | The port asks the icon theme before the index, so Papirus would win. |
| `plugins/menu/Menu.qml` (icon sets) | image picker with previews | `icon-sets` menu provider | `local` | **keep** | `omarchy-icons-switcher` and `-preview` not ported. |
| `bin/omarchy-theme-set-templates` | `--icons` mode | same mode on the port's `sed` renderer | `local` | **keep** | |
| `bin/omarchy-icons-install` | requires `gum` | falls back to `read` | `local` | **keep** | |
| `plugins/bar/Bar.qml` (`foldedPanel`) | audio and Bluetooth panels sit on the bar | when not placed, their hotkeys and clicks open the Control Panel tab | `local` | **keep** | |
| `plugins/panels/controlpanel/{Audio,Bluetooth}Tab.qml` | — | follow 4.6.0-rc1: unplugged inputs hidden, BlueZ sink shortcut, `omarchy-bluetooth` | `local` | **keep** | Separate rewrites: re-check on each upstream panel change. List caching, MPRIS stream names and keyboard navigation not ported. |
| `bin/omarchy-theme-install` | requires `gum` | falls back to `read` | `local` | **keep** | |
| `bin/omarchy-theme-set` (installed themes) | denies `.lua`, terminal configs, `vscode.json` | also denies `i3.conf` and `fastfetch.jsonc` | `local` | **keep** | Add any new template that can run a command. No `alacritty.toml` palette conversion. |
| `bin/omarchy-theme-set` (`icons.theme`) | no GTK icon theme file | name restricted before it reaches `sed` | `local` | **keep** | |
| `bin/omarchy-toggle-window-gaps` | `omarchy-hyprland-window-gaps-toggle` | i3 include plus `border pixel` on open windows | `drop-hyprctl` | **keep** | |
| `bin/omarchy-window-corners`, `bin/omarchy-window-style-apply` | `omarchy-hyprland-corners`, Lua toggles | `picom.conf` radius and `window-style.json` for the shell | `drop-hyprctl` | **keep** | Theme and sharp windows are both square; sharp also squares the shell. |
| `.xsessionrc` | `env-bootstrap` leads `PATH` with `agent-accounts/bin` | same, in `.xsessionrc` | `local` | **keep** | |
| `bin/omarchy-notification-send` | `--sticky` shell hint | also sets expiry 0 for dunst | `local` | **keep** | |

## Notification history for dunst (2026-11-28)

| File | Upstream | Omaxian | Kind | Verdict | Notes |
|---|---|---|---|---|---|
| `plugins/bar/widgets/Notifications*` (`omaxian.notifications`) | `plugins/notifications` is itself the notification daemon (service: pop-ups, stacks, actions, history, Do Not Disturb) | dunst stays the daemon and draws the pop-ups. The widget adds a bell with a new-notification count and a history panel: grouped by app, show again, remove, clear all, Do Not Disturb. The service re-reads `dunstctl` when dunst signals a change (`gdbus monitor`) via `shell/scripts/notifications-state.sh` | `local` | **keep** | No code shared with upstream. Not possible from dunst's history: on-screen and held-back notifications (held-back ones are only counted), action buttons, images sent as data. Bodies are shown as plain text. History is 50 entries (`history_length` in both dunstrcs). `Super+Shift+Alt+,` opens it, as upstream. Replaces the "pop last" button and `scripts/notifications.sh`. |

## 4.6.0-rc2 (2026-12-01)

Impact note: [v4_6_0_rc2.md](v4_6_0_rc2.md). Rows from earlier sections still
apply unless replaced here.

| File | Upstream | Omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/agents/Panel.qml` | Kimi sign-in runs `omarchy-agent-launcher` | step dropped | `local` | **keep** | `omarchy-agent-launcher` is not ported. |
| `bin/omarchy-agent` | installs a missing CLI from pacman, then launches | reports the missing agent | `local` | **keep** | `--session`, `--continue`, `--check`, `--account-home` and the window title are merged. |
| `bin/omarchy-agent-account-add` | runs the installer on a PTY to read pacman progress | port version | — | **keep** | The port installs no CLI itself. |
| `bin/omarchy-battery-status` | health, charge limit, sleep drain | health only | `local` | **keep** | No `limit_*` or `sleep_*` keys, so the power panel hides those controls. |
| `plugins/panels/power/` | calls `omarchy-battery-limit`, reads the `omarchy.battery` service | remirrored; both absent | — | **keep** | "Top up once" needs the service to restore the limit, so the two come together or not at all. The history section is hidden without the service. |
| `bin/omarchy-launch-tui` | `--app-id`, `--title` through `omarchy-launch-terminal` | `--title` set from inside kitty; `--app-id` still ignored | `local` | **keep** | Without `--title` the window keeps kitty's own title. |
| `bin/omarchy-launch-editor` | falls back to `vi` without `WAYLAND_DISPLAY` | same against `DISPLAY` | `local` | **keep** | |
| `bin/omarchy-bluetooth-power` | blocks the `hci*` switches | same, with `bluetoothctl` when `rfkill` is absent | `local` | **keep** | |
| `bin/omarchy-launch-shell`, `Commons/Util.qml` | jemalloc `MALLOC_CONF`, scrubbed for launched apps | same | `local` | **keep** | Apps started outside `Util.exec*` (launcher, Startup tab) inherit it. |
| `Commons/Util.qml` (`wheelScroll`) | scales touchpad pixels by `Style.touchpadScrollFactor` | unscaled, as the port menu already was | `local` | **keep** | `Ui/WheelScroll.qml` is verbatim and does scale. |
| `scripts/install.sh` (themes) | `omarchy-theme-list` hides themes by `hardware` file | such themes are not installed | `local` | **keep** | `omarchy-theme-available` is not ported. |
| `plugins/bar/Bar.qml`, `BarTab.qml`, `shell.json`, `shell.qml` | clear bar by default through `bar.background` | same default through `bar.transparent` | `local` | **keep** | Wallpaper mist and Quake console fill not ported. |
| `plugins/menu/Menu.qml` | back button, right-click back | same; the button is hidden in dmenu mode | `local` | **keep** | |
| `plugins/panels/dock/` | `plugins/dock` visibility (`always`, `first-app`, `hidden`, `off`), moves off the bar edge | port dock: three modes, default `always`, moves to the top under a bottom bar | `local` | **keep** | Disabling the plugin is `off`. Old `auto-hide` still reads as `hidden`. |
| `plugins/bar/widgets/Indicators*` | `PasswordlessLogin` indicator | absent | — | **keep** | Hover tracking is merged. |
| `shell.qml` | lazy bar widgets, service load order, startup and shutdown covers | lazy widgets and load order merged; no covers | `local` | **keep** | The emoji and reminder overlays still load on demand (manifests remirrored). |
| `Ui/OverlayWindow.qml`, `services/AppLibrary.qml`, `plugins/services/idle/` | changes | port version | — | **keep** | |

## 4.6.0-rc3 (2026-12-02)

Impact note: [v4_6_0_rc3.md](v4_6_0_rc3.md). Rows from earlier sections still
apply unless replaced here.

| File | Upstream | Omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `bin/omarchy-agent-account-add` | ready-again and not-switched notices; installs the Claude browser extension | notices merged; extension step dropped | `local` | **keep** | `omarchy-install-chromium-claude` is not ported. |
| `bin/omarchy-install-ai-cli` | dispatches to `omarchy-install-ai-cli-<agent>`; skips every account dispatcher | detection only | `local` | **keep** | No packages to install. |
| `bin/omarchy-bar-text-color`, `plugins/bar/Bar.qml`, `shell.qml` | speckle mist, `--spans`, Quake console fill | port version | — | **keep** | Wallpaper mist is not ported. |
| `plugins/menu/Menu.qml` | Snapshots title/detail rows | port version | — | **keep** | `MenuModel.js` merged. |
| `plugins/services/nightlight/Service.qml`, `bin/omarchy-toggle-nightlight` | `omarchy-runs-hyprsunset` | `redshift` | `local` | **keep** | |
| `bin/omarchy-shell`, `bin/omarchy-default-editor`, `bin/omarchy-launch-floating-terminal-with-presentation` | `lock wake`; Grok Build label; `OOMPolicy` | port version | — | **keep** | |

## 4.6.0 (2026-12-05)

Impact note: [v4_6_0.md](v4_6_0.md). Rows from earlier sections still apply
unless replaced here.

| File | Upstream | Omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `bin/omarchy-weather-location` | IP auto-detect through `geo.omarchy.org` | `wttr.in` | `local` | **keep** | `--country` merged. |
| `shell.qml` | `effectiveBarConfig()` placement in `syncPluginWidgets` | merged | — | **converged** | |
| `plugins/bar/widgets/KeyboardLayout.qml` | `hyprctl switchxkblayout --` | port version | `T3` | **keep** | |
| `bin/omarchy-audio-tuning` | persists the tuned default sink | stub | — | **keep** | |

## 4.6.1 (2026-12-10)

Impact note: [v4_6_1.md](v4_6_1.md). Rows from earlier sections still apply
unless replaced here.

| File | Upstream | Omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `plugins/panels/bluetooth/Panel.qml` | stable selection, grouped discovery rows | merged; Pipewire auto-route still dropped | `pactl` | **keep** | The 2026-08-31 Pipewire removal still applies. |
| `plugins/panels/bluetooth/Model.js` | `discoveryRows`, `rowKey` | verbatim | — | **converged** | |
| `plugins/panels/controlpanel/{Model.js,BluetoothTab.qml}` | bluetooth panel's per-address dedup and repeated-name discovery groups | same behaviour in the local Control Panel tab (mouse only: click a group to expand, members show their address) | `local` | **keep** | No keyboard cursor, so upstream's stable-selection change has nothing to apply to. |
| `plugins/menu/MenuModel.js` | `important` field and tie-break | merged | `local` | **keep** | `dpkg-query` guard helpers unchanged. |
| `default/omarchy/omarchy-menu.jsonc` | `update.omarchy` marked `important` | no `update.omarchy` entry | `local` | **keep** | |
| `bin/omarchy-theme-set` | `jq` stderr silenced | no `hyprctl` path | `local` | **keep** | |

## 4.6.2 ports (pin unchanged)

Selective ports from Omarchy v4.6.2. `OMARCHY_UPSTREAM_REF` stays `v4.6.1`. These rows record the adaptations that must stay if a later bump remirrors the files.

| File | Upstream | Omaxian | Transform | Status | Notes |
|---|---|---|---|---|---|
| `Commons/PulseAudio.qml` | pactl sink ports; default sink from `Quickshell.Services.Pipewire` | pactl for ports and `pactl get-default-sink`; also refreshes on `on server` events. `UntypedInput.qml` kept | `pactl` | **keep** | PipeWire QML module is a type-only stub. Uses `pactl -f json`, matching `Services/Audio.qml`. |
| `plugins/panels/elsewhen/{Panel.qml,Model.js,CityRow.qml}` | keyed row reorder | merged; `omarchy-timezone-*` kept | `local` | **keep** | |
| `plugins/panels/network/Panel.qml` | `portal_iface` from `omarchy-network-status` | merged; captive-portal helper still unshipped | `T1` | **keep** | Detection only. The panel button still calls the missing helper. |
| `plugins/app-grid/AppGrid.qml` | no upstream file (upstream changed `plugins/dock/AppGrid.qml`) | `HoverHandler` + `TapHandler` so touch and pen can flick the grid | `local` | **keep** | Do not copy the dock file. |
| `plugins/osd/{Osd.qml,OsdModel.js}` | headphone glyph via PulseAudio; invalid payload is an error | same, Material volume glyphs kept | `pactl` | **keep** | |
| `bin/omarchy-osd` | `--audio-sink` | X11 shim accepts `--audio-sink` and puts `audioSink` in the payload | `local` | **keep** | |
| `bin/omarchy-network-speedtest` | `sudo -n iw … scan abort` | user-level `iw` abort; the test continues if abort fails | `local` | **keep** | No sudoers drop-in. |
| `bin/omarchy-menu-share` | `share.pathMissing` i18n | English fallback for a checkout older than 4.6.2; `xclip` and `setsid` kept | `xclip` | **keep** | |

## 4.6.3 pin

As of 2027-01-01, `OMARCHY_UPSTREAM_REF` is `v4.6.3`, replacing the `v4.6.1` in the section above. Nothing in 4.6.2..4.6.3 needed porting.

| Upstream change | Omaxian | Status | Notes |
|---|---|---|---|
| `bin/omarchy-network-wifi-powersave`, `etc/NetworkManager/` | not ported | **skip** | Arch/Omarchy system setup; the port ships neither. |
| `bin/omarchy-install-hermes-cli`, `omarchy-remove-ai-hermes` | not ported | **skip** | No Install/Remove tree. |
| `default/hypr/` | unused | **skip** | Hyprland only. |
| `default/omarchy/launcher.hides` | taken from upstream | **converged** | Hides the Hermes desktop entry. |

## Not ported (absent from omaxian by decision — not a divergence to track)

`plugins/{lock,background,clipboard,notifications,image-picker,dev-gallery}`,
`plugins/panels/{tailscale,dropbox}` (`monitor` is no longer in this list — see
the Phase 10 row above; a `local`-authored plugin now covers resolution
picking, upstream's brightness/scale panel remains deliberately unported),
`bar/indicators/Dictation.qml`,
`plugins/bar/widgets/ActiveWindow.qml` (excluded for now, not rejected — see
the Phase 6/8 rows above for the adaptation path if it's wanted later).
(`plugins/agents` meter is ported — see the Agents meter section above;
`model-usage` was renamed into `agents` upstream and does not exist as a
separate plugin in this pin. `plugins/emojis` is ported — see the menu row
above.)

`plugins/services/tmux/` + `bar/indicators/TmuxAlert.qml` — **removed
2026-09-01, not a divergence to reconsider.** Upstream deleted the whole
feature itself (commit `bdcdfeb4`, "this tmux alert system didn't work as
nicely as I imagined"): `bin/omarchy-tmux-alert`, `services/tmux/`, and
`indicators/TmuxAlert.qml` are all gone from current upstream, with a
migration that strips the tmux hooks + indicator entry from existing users'
configs. Our `omarchy-quattro` snapshot predates that removal and still
carried the deleted files; `TmuxAlert.qml` had been mirrored into marcello
but was never wired to a working `omarchy.tmux` service (never in
`Indicators.qml`'s `defaultIndicatorEntries` either), so it was permanently
inert. Deleted rather than rebuilt from scratch against a feature its own
author walked back.
Rationale in omarchy-migration.md §2c / §0.
