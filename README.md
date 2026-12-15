<p align="center">
  <img src="./banner.png" alt="OMAXIAN" width="620">
</p>

# Omaxian

Omaxian is a port of [Omarchy](https://omarchy.org) for **Devuan / Debian + X11/XLibre + i3**.
Same bar, themes, launcher, and `omarchy-*` commands — no Wayland, Hyprland, and no dependency on systemd or other init systems.

You get a top bar (workspaces, clock, media, network, weather, tray, …),
popups for audio / bluetooth / Wi-Fi / power, a live theme switcher, a settings editor, an
Omarchy menu (apps + commands), and a command runner. Notifications use
**dunst**; the compositor is **picom**.

Porting notes and file-by-file diffs live in [`docs/omarchy-port/`](docs/omarchy-port/).

## Gallery

<p align="center">
  <a href="https://www.youtube.com/watch?v=-JV9oh1XsAU">
    <img src="https://img.youtube.com/vi/-JV9oh1XsAU/sddefault.jpg" alt="Omaxian demo video" width="620">
  </a>
</p>

<table>
  <tr>
    <td align="center" width="33%"><img src="gallery/menu-nebula-ridge.png" alt="Menu" width="100%"/><br/><sub>Menu</sub></td>
    <td align="center" width="33%"><img src="gallery/media-everforest.png" alt="Media" width="100%"/><br/><sub>Media</sub></td>
    <td align="center" width="33%"><img src="gallery/weather-matte-black.png" alt="Weather" width="100%"/><br/><sub>Weather</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="gallery/settings-miasma.png" alt="Settings" width="100%"/><br/><sub>Settings</sub></td>
    <td align="center" width="33%"><img src="gallery/key-bindings-retro82.png" alt="Key bindings" width="100%"/><br/><sub>Key bindings</sub></td>
    <td align="center" width="33%"><img src="gallery/control-panel-catpuccin.png" alt="Control Panel" width="100%"/><br/><sub>Control Panel</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="gallery/power-menu-vantablack.png" alt="Power menu" width="100%"/><br/><sub>Power menu</sub></td>
    <td align="center" width="33%"><img src="gallery/calendar-lupine.png" alt="Calendar" width="100%"/><br/><sub>Calendar</sub></td>
    <td align="center" width="33%"><img src="gallery/netowrk-hackerman.png" alt="Network" width="100%"/><br/><sub>Network</sub></td>
  </tr>
</table>

---

## What Omaxian adds (Omarchy does not ship these)

Omaxian is not only a backend swap. Several first-party pieces have **no
upstream counterpart** — they exist because X11/i3/Debian needed them, or
because a GUI was missing.

| Piece                                                     | What you get                                                                                                                                                                                                                                                                                                           |
| --------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Control Panel** (`Super+Ctrl+O`)                        | One gear on the bar: audio, Bluetooth, wallpaper, theme, and monitors in a single tabbed popup. Omarchy keeps those as separate widgets (the separate widgets are still available).                                                                                                                                    |
| **Settings** (`Super+Ctrl+S`, or Menu → Setup → Settings) | A window to edit bar layout/position, dock chrome, widget options, plugin on/off, font/spacing, extra wallpaper folder, and **startup apps**. Omarchy edits the bar by drag gestures (not ported here) and has no equivalent editor.                                                                                   |
| **Floating island bar**                                   | Optional inset rounded bar chrome (`island` / `islandMargin` / `islandRadius` in Settings → Bar). Same idea as the dock’s non-fullWidth pill; see [`docs/omaxian/customize/bar.md`](docs/omaxian/customize/bar.md).                                                                                                    |
| **Dock**                                                  | A persistent bottom dock (pinned apps, running-app dots, hover magnification). First-party here; upstream’s dock is a separate community plugin (https://github.com/rosakodu/omarchy-dock).                                                                                                                            |
| **Display profiles** (`Super+Ctrl+D`)                     | xrandr resolution / on / off / primary / position, with saved layouts per output topology and laptop-lid handling. Workspaces and wallpaper across outputs: [`docs/omaxian/customize/displays.md`](docs/omaxian/customize/displays.md). Omarchy’s monitor panel is brightness + fractional scale (Hyprland), not this. |
| **SysStats, VPN, apt updates**                            | CPU / GPU / RAM on the bar; a VPN indicator; an apt-upgradable count. None of those are Omarchy bar widgets (upstream updates are Arch `checkupdates`).                                                                                                                                                                |
| **Media widget**                                          | MPD shows up next to other MPRIS players via `mpDris2`. It's a modified version of the Omarchy Media Control (https://github.com/MrDemonc/Omarchy-media-control) by  @mrDemonc                                                                                                                                         |
| **Help on the bar**                                       | Super+K / the `?` widget — a cheat-sheet of this session’s i3 binds.                                                                                                                                                                                                                                                   |
| **`omarchy-plugin-check`**                                | Static check of a community plugin against this X11 port (Wayland/Hyprland/PipeWire/systemd couplings). Upstream only has schema validation.                                                                                                                                                                           |
| **Optional community ports**                              | Curated X11/Debian-compatible third-party plugins live in [`community-plugins/`](community-plugins/README.md) (opt in via `~/.config/omarchy/plugins/`). Standalone apps live in [`community-apps/`](community-apps/README.md). Neither is installed by deploy.                                                        |
| **Debian / Devuan session**                               | Init-agnostic: systemd Debian uses logind; Devuan / sysvinit get **elogind**. Power/session via `omarchy-host` (`systemctl` → `loginctl` → `shutdown`). PulseAudio *or* PipeWire; `apt` instead of pacman; no `uwsm`. Reminders use `sleep`, not systemd timers; night light is **redshift**, not hyprsunset.          |

The shared Omarchy surface is still there: themes, the command menu, weather,
clock/calendar, tray, OSD, Wi-Fi QR, speed tests, and the `omarchy-*` CLI.

---

## Install

You need an X11 session with **i3** and a login path that runs
`/etc/X11/Xsession` (most display managers do; `startx` with a proper
`.xsession` also works).

### One-shot (recommended)

From a machine with `curl` and `git` (or let the bootstrap install `git`):

```sh
curl -fsSL https://raw.githubusercontent.com/aozora/omaxian/main/bootstrap.sh | bash
```

Or after cloning:

```sh
git clone https://github.com/aozora/omaxian.git ~/projects/omaxian
cd ~/projects/omaxian
./omaxian-install.sh
```

The TUI (whiptail) runs system packages → themes/`bin` → home configs, then
optionally lets you pick community plugins and community apps (and installs
their declared apt deps). Noninteractive: `./omaxian-install.sh --yes`
(recommended packages, no plugins/apps).

**Then log out and back in** (not `i3 restart`) so i3 picks up `PATH`.
Pick the i3 / Omaxian session in your greeter.

### Advanced / re-run

The three scripts under [`scripts/`](scripts/) stay separate (privilege and
re-run cadence). Root `./setup.sh` / `./install.sh` / `./deploy.sh` are thin
shims.

```sh
sudo ./scripts/setup.sh          # packages, fonts, session D-Bus
./scripts/install.sh             # themes + omarchy-* commands
./scripts/deploy.sh              # i3 / Quickshell / ~/.xsessionrc
```

`setup.sh` flags: `--minimal`, `--optional`, `--deploy` (then install + deploy
as `$SUDO_USER`). Full roles:
[`docs/omaxian/install-scripts.md`](docs/omaxian/install-scripts.md).
To add or remove plugins on an installed desktop, run `./omaxian-plugins.sh`.

Community plugins / apps outside the TUI:
[`community-plugins/README.md`](community-plugins/README.md),
[`community-apps/README.md`](community-apps/README.md).

### Quickshell

The shell needs [Quickshell](https://quickshell.org) ≥ 0.2 (0.3.x tested).
Debian 13+ can `apt install quickshell`. 
On **Debian &lt; 13 / Devuan** it is not in apt — `setup.sh` warns and skips it. 
You can build it from source <https://quickshell.org/docs/guide/install/> or install it from the `testing` repository (see below).

### After install

```sh
omarchy-shell shell ping                 # → ok
omarchy-shell shell listPlugins | jq length   # → ~37
pgrep -x quickshell                      # one process
```

---

## Update

From the same clone you installed from, most updates are just:

```sh
cd ~/projects/omaxian
git pull
./scripts/install.sh       # refresh themes, default/, and omarchy-* commands
./scripts/deploy.sh        # refresh i3, Quickshell, and other home configs
```

Then **log out and back in** so Quickshell and the session pick up the new
tree. `deploy.sh` on a live i3 session pauses picom and freezes shell
file-reload; it does **not** reload i3 or restart Quickshell. After it
returns, optional binds-only: `i3-msg reload`.

**When to also run `sudo ./scripts/setup.sh`:** skip it for a normal update (bar, themes,
commands, i3 configs). Run it again only if this release needs a **new apt
package** on the machine — for example a new tool Omaxian now calls, updated
bundled fonts, or a change to the privileged `omarchy-dns` helper. If you are
unsure, check the release notes / commit message for apt or `setup.sh` changes;
re-running `setup.sh` is safe but usually unnecessary.

`~/.config/omarchy/shell.json` (Settings / bar layout) is left alone if it
already exists. Optional community plugins are **not** updated by these
scripts — use `omarchy-plugin-update` or see
[`community-plugins/README.md`](community-plugins/README.md).

When to re-run which script:
[`docs/omaxian/install-scripts.md`](docs/omaxian/install-scripts.md#what-to-re-run-when).

---

## Daily use

**Super** is the Windows key. Press **Super+K** for the full cheat-sheet.

| Key                         | Action                                                                  |
| --------------------------- | ----------------------------------------------------------------------- |
| Super+Return                | terminal                                                                |
| Super+Space / Alt+F2        | Omarchy menu / run a command                                            |
| Super+Esc                   | power menu                                                              |
| Super+K                     | keybinding help                                                         |
| Alt+Ctrl+T                  | theme picker                                                            |
| Super+Ctrl+A / B / W / P    | audio / bluetooth / network / power                                     |
| Super+Ctrl+O / Super+Ctrl+S | Control Panel / Settings                                                |
| Super+Shift+Alt+,           | notification history                                                    |
| Super+1…0                   | workspaces (global; see [displays](docs/omaxian/customize/displays.md)) |
| Super+Tab                   | next workspace on this monitor                                          |
| Super+Alt+arrows            | move window to adjacent monitor                                         |
| Super+Ctrl+D                | display settings                                                        |
| Super+Ctrl+C / Super+Ctrl+L | screenshot (region) / lock                                              |

Themes (default on first login: **nebula-ridge**):

```sh
omarchy-theme-list
omarchy-theme-set nebula-ridge
omarchy-theme-next
```

That restyles the bar, i3, dunst, GTK icons, kitty/alacritty, yazi, fastfetch,
and the wallpaper. Fastfetch reads a generated config (template:
`~/.config/omarchy/themed/fastfetch.jsonc.tpl`); run `fastfetch` in a terminal
after a theme switch.

Click bar widgets for their panels; the clock opens a calendar.

Bar layout (including the optional floating island), dock, plugins, appearance,
and extra startup apps are edited from **Settings** (`Super+Ctrl+S`). The same
data still lives in `~/.config/omarchy/shell.json` (and friends) if you prefer
a text editor. Restart the shell after QML or theme-file edits:

```sh
omarchy-restart-shell
```

The left menu glyph (default: Archcraft cat) is a widget setting — change it
in Settings → Widgets, or as a layout `settings` entry. The character must
exist in the bar font, or set `iconFont` to a family that has it:

```json
{ "id": "omaxian.menu", "settings": { "icon": "󰣇" } }
```

---

## Where it is not 1:1 with Omarchy

Omaxian is the same shell on X11/i3, not a Hyprland session. Things that
work differently or are missing:

- **Click-outside does not swallow the click.** A bar widget popup closes when
  you click another window or the desktop, but that click also reaches the
  window underneath (on Hyprland it is consumed). Centred overlays (menu,
  Wi-Fi QR, speedtest, reminders) still close only with Escape, the same
  keybind, or a re-summon.
- **Lock screen is `i3lock-omaxian`, not Omarchy’s Wayland session-lock plugin.**
  Settings → Lock screen sets appearance (screenshot / image / random, blur
  effects, or a rotating slideshow locked by `xsecurelock`) and optional idle
  auto-lock via `xss-lock` + `xset`. Manual lock
  remains Super+Ctrl+L. There is no in-shell password UI or fingerprint PAM.
  Lid close / suspend locking is owned by `xss-lock -l` (not
  `xfce4-power-manager` / `xfce4-screensaver`), so you should not see a second
  XFCE greeter unlock after `i3lock-omaxian`.
- **No dimming overlay.** Full-screen Omarchy scrims (lock, some pickers) would
  go black under picom; panels are small popups instead. Escape dismisses them.
- **Bar cannot be dragged** to another screen or reordered by dragging widgets.
  Use Settings → Bar, or edit `~/.config/omarchy/shell.json`.
- **Display panel is layout only** (resolution, on/off, position). Omarchy's
  brightness / fractional-scale panel is not ported; use the brightness keys.
- **Audio panel has no input VU meter**; per-app rows show the raw app name.
- **No Omarchy clipboard history, image carousel, agents, or built-in
  notification daemon.** Notifications stay on **dunst**. Theme picking is a
  thumbnail grid, not the vips carousel. The Omarchy menu (`Super+Space`) skips
  Arch Install/Remove trees and Hyprland-only actions. Emoji picker, OCR/QR
  capture, LocalSend share, and screen recording are ported (see below).
- **Screen recording** uses Flatpak `com.dec05eba.gpu_screen_recorder` (or
  `gpu-screen-recorder` on `PATH`) with an X11 region picker (`slop`). Install
  with `flatpak install flathub com.dec05eba.gpu_screen_recorder`. Webcam
  overlay and dictation are not ported.
- **Share** uses LocalSend (`flatpak install flathub org.localsend.localsend_app`
  or a native `localsend` binary).
- **`i3 restart` is not a full reload.** Log out and back in after the first
  deploy, or run `omarchy-restart-shell`.

The full skip list is in [`docs/omarchy-port/deltas.md`](docs/omarchy-port/deltas.md).

---

## Requirements in short

`setup.sh` installs these. The important ones:

- **Must have:** i3, Quickshell, picom, dunst, kitty, NetworkManager, PulseAudio
  (or pipewire-pulse), a polkit agent (`mate-polkit`), `i3lock`, `xss-lock`, and
  the bundled fonts (otherwise the bar shows tofu). A display manager is **not**
  packaged; use whatever already starts your X session.
- **Recommended (default `setup.sh`):** `imagemagick` + `maim` (lock compose /
  screenshots for `i3lock-omaxian`), `xsecurelock` + `mpv` (slideshow lock),
  `i3lock-fancy` (fallback locker),
  `fastfetch`, plus the other screenshot / media / Bluetooth tools in that script.
- **`python3-xlib`:** without it, typing in the Omarchy menu does nothing.
- **`python3-i3ipc`:** alternating split layout (`alternating_layouts.py`).
- **No systemd needed.** Session pieces are elogind (`loginctl`) and D-Bus.
  `setup.sh` turns on `use-session-dbus` in `/etc/X11/Xsession.options`.

---

## Ubuntu 26

Since in Ubuntu 26.04 shipped with X11 completely removed, you cannot install Omaxian normally.
The best workaround is to use Xubuntu, or install it on a Ubuntu system using `sudo apt install xubuntu-desktop`.

To install Quickshell follow the instructions on the [docs](https://quickshell.org/docs/v0.3.0/guide/install-setup/#ubuntu).



## Debian 13 and Devuan Excalibur

In Debian 13 and Devuan Excalibur quickshell is available only in the testing repository or in backports.
Instead of manually build it you can add the backports:

### Debian 13

```
# sources: deb http://deb.devuan.org/merged trixie-backports main
sudo apt update
sudo apt install -t trixie-backports quickshell
sudo apt install qml6-module-qtquick-shapes \
  qml6-module-qt-labs-folderlistmodel qml6-module-qtquick-effects \
  qt6-image-formats-plugins
```

### Devuan Excalibur


```
# sources: deb http://deb.devuan.org/merged excalibur-backports main
sudo apt update
sudo apt install -t excalibur-backports quickshell
sudo apt install qml6-module-qtquick-shapes \
  qml6-module-qt-labs-folderlistmodel qml6-module-qtquick-effects \
  qt6-image-formats-plugins
```

---

## Troubleshooting

| Problem                                                   | Fix                                                                                                                                                                                                                                                                                                                                                                                     |
| --------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Bar is empty (no widgets)                                 | Quickshell started without `OMARCHY_PATH`. Log out/in, or run `omarchy-restart-shell` from a terminal that has the omarchy commands.                                                                                                                                                                                                                                                    |
| Shell log: `module "QtQuick.Layouts" is not installed`    | `sudo apt install qml6-module-qtquick-layouts qml6-module-qtquick-controls qml6-module-qtquick-shapes` then `omarchy-restart-shell`. Same packages are in `setup.sh` REQUIRED.                                                                                                                                                                                                          |
| Shutdown / reboot from Menu or bar does nothing           | Deploy `omarchy-host` (probes `systemctl` → `loginctl` → `shutdown`; re-enters via `i3-msg exec` for polkit). Ensure a polkit agent (`mate-polkit` / `xfce-polkit`). Terminal: `systemctl poweroff` (systemd) or `loginctl poweroff` (elogind).                                                                                                                                         |
| Apps listed in the menu don't start                       | Restart the shell (`omarchy-restart-shell`). Check `~/.local/state/omarchy/shell.log`.                                                                                                                                                                                                                                                                                                  |
| Can't type in the menu / runner                           | `sudo apt install python3-xlib`                                                                                                                                                                                                                                                                                                                                                         |
| Empty bar after `i3 restart`                              | Log out/in, or `omarchy-restart-shell`                                                                                                                                                                                                                                                                                                                                                  |
| Bar / menus invisible or freeze; popups show only borders | Almost always picom `glx` + software GL (`llvmpipe`), even when the hypervisor “3D” checkbox is on. Check: `glxinfo -B \| grep renderer` — expect `virgl`/`Venus`/`AMD`/`Intel`/`NVIDIA`, not `llvmpipe`. Fix guest 3D, or set `PICOM_BACKEND=xrender` / `backend = "xrender"` and run `~/.config/i3/scripts/i3_comp`. Also: `sudo apt install qml6-module-qtquick-effects mesa-utils`. |
| Theme doesn't restyle GTK apps                            | Start `xsettingsd` (or install it and log in again)                                                                                                                                                                                                                                                                                                                                     |
| No wallpaper after i3 restart                             | `sudo apt install hsetroot`                                                                                                                                                                                                                                                                                                                                                              |
| `inotifywait … not found` in the log                      | Harmless. `apt install inotify-tools` to silence it.                                                                                                                                                                                                                                                                                                                                    |

Logs: `~/.local/state/omarchy/shell.log`. For live QML errors:

```sh
quickshell -n -p ~/.local/share/omarchy/shell
```

If your display manager does not run `/etc/X11/Xsession`, export `OMARCHY_PATH`
and put the omarchy `bin` on `PATH` wherever the session starts.

---

## Community plugins (ported)

Curated third-party Omarchy plugins already ported for X11/Debian live in
[`community-plugins/`](community-plugins/). They are **opt-in** — not installed
by `scripts/setup.sh` / `install.sh` / `deploy.sh`. Install via the TUI or from that
README (or Menu → Setup → Plugins).

| Plugin                                                                                      | What it does                                                    |
| ------------------------------------------------------------------------------------------- | --------------------------------------------------------------- |
| [Nag](community-plugins/jankeesvw.nag/)                                                     | Disposable bar alarms from a one-line timer                     |
| [Better Weather](community-plugins/io.github.guiestrela.weather/)                           | Open-Meteo / wttr.in forecast + RainViewer radar                |
| [Running Cat](community-plugins/io.github.kaiizu.runcat/)                                   | RunCat-style CPU load cat                                       |
| [System Monitor](community-plugins/harshith.system-monitor/)                                | Low-overhead `/proc`/`/sys` dashboard                           |
| [Speaker Calibrator (PulseAudio)](community-plugins/omaxian-speaker-pulseaudio-calibrator/) | Mic-based parametric speaker tuning (PulseAudio)                |
| [Speaker Calibrator (PipeWire)](community-plugins/omaxian-speaker-pipewire-calibrator/)     | Same upstream, PipeWire-only port                               |
| [Voxtype Aura](community-plugins/io.github.adamcbrewer.voxtype-aura/)                       | Voxtype dictation overlay                                       |
| [Calculator](community-plugins/io.github.canclini.calculator/)                              | Spotlight-style quick calculator                                |
| [Bose QC Ultra](community-plugins/io.github.borferkic.bose/)                                | Bose headphone battery, modes, ANC and EQ                       |
| [Chezmoi Hound](community-plugins/io.github.dadofsambonzuki.chezmoi-hound/)                 | chezmoi dotfile drift count with commit, push and apply actions |

Details, upstream links, and install steps:
[`community-plugins/README.md`](community-plugins/README.md).

---

## Community apps (ported)

Standalone Omarchy apps (GTK/Qt/…, not Quickshell plugins) live in
[`community-apps/`](community-apps/). Opt-in only — each app ships its own
`install.sh`.

| App                                                          | What it does                                                                                                                                                                    |
| ------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [Meeting Recorder](community-apps/omarchy-meeting-recorder/) | Mic + computer audio as two tracks, local whisper transcription, optional bar waveform                                                                                          |
| [Monologue](community-apps/monologue/)                       | Webcam recorder: one key to record, then trim and save                                                                                                                          |
| [Signed](community-apps/signed/)                             | Sign a PDF and place text or dates on a copy                                                                                                                                    |
| [disktree](community-apps/disktree/)                         | Disk treemap: see what fills a volume, then remove it                                                                                                                           |
| [Plain](community-apps/plain/)                               | Config/text editor: one file, Omarchy theme, careful saves. After install, `omarchy-default-editor plain` (Setup → Default → Editor) makes it the config/MIME/`$EDITOR` default |
| [Omacalc](community-apps/omacalc/)                           | Simple calculator that follows the Omarchy theme                                                                                                                                |
| [Omacut](community-apps/omacut/)                             | Video trimmer/editor (ffmpeg export)                                                                                                                                            |
| [Omawrite](community-apps/omawrite/)                         | Markdown writing app with auto-save and Omarchy theme                                                                                                                           |
| [Folio](community-apps/folio/)                               | File manager: grid/list/columns, Space previews, Omarchy theme                                                                                                                  |
| [Omaview](community-apps/omaview/)                           | Picture viewer and media player (Media Viewer in the launcher); installed by default                                                                                            |
| [Hype](community-apps/hype/)                                 | Markdown presentations with a visual slide editor; export to PDF or PowerPoint                                                                                                  |
| [Cards](community-apps/cards/)                               | Klondike solitaire in four card series                                                                                                                                          |
| [Checkmate](community-apps/checkmate/)                       | 3D chess for one or two players                                                                                                                                                 |
| [Aether](community-apps/aether/)                             | Theme maker: extract a palette from a wallpaper and apply it as an Omarchy theme                                                                                                |
| [omarchy-local-ai](community-apps/omarchy-local-ai/)         | Local model engine for Flowtunes and Fantasi, running models in rootless Podman on the GPU (no pairing or tailnet sharing)                                                      |
| [Omamail](community-apps/omamail/)                           | Gmail / Outlook / HEY / JMAP / IMAP mail and calendar app, with a bar widget                                                                                                    |
| [Flowtunes](community-apps/flowtunes/)                       | Endless music generated on your machine; needs omarchy-local-ai                                                                                                                 |
| [Fantasi](community-apps/fantasi/)                           | Image, video and music maker; needs omarchy-local-ai (only the music model has been run)                                                                                        |
| [Omareel](community-apps/omareel/)                           | Screen recorder and editor; records X11 through the gpu-screen-recorder Flatpak, and its overlays cannot be kept out of the capture                                             |

Details: [`community-apps/README.md`](community-apps/README.md).

---

## Going further

| Want to…                                  | See                                                                                                                                                                                                                                                         |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Understand `setup` / `install` / `deploy` | [`docs/omaxian/install-scripts.md`](docs/omaxian/install-scripts.md) — TUI, `scripts/` roles, flags, re-run guide; desktop packages live in `scripts/setup.sh`                                                                                              |
| Customize bar / dock / displays           | [`docs/omaxian/customize/`](docs/omaxian/customize/) — [bar](docs/omaxian/customize/bar.md) (incl. floating island), [dock](docs/omaxian/customize/dock.md), [displays](docs/omaxian/customize/displays.md), [settings](docs/omaxian/customize/settings.md) |
| Install optional community plugins        | [`community-plugins/README.md`](community-plugins/README.md) — opt-in only; not installed by setup/install/deploy                                                                                                                                           |
| Install optional community apps           | TUI, or `./scripts/install-community-apps.sh` — see [`community-apps/README.md`](community-apps/README.md)                                                                                                                                                  |
| Understand the port / bump upstream       | [`docs/omarchy-port/`](docs/omarchy-port/) — start with [migration](docs/omarchy-port/omarchy-migration.md) and [deltas](docs/omarchy-port/deltas.md)                                                                                                       |
| Tinker with the Quickshell tree           | [`docs/quickshell/`](docs/quickshell/)                                                                                                                                                                                                                      |

`omarchy-quattro/` is a pinned clone of upstream Omarchy (gitignored). Don't
edit it. To move to a newer tag:

```sh
rm -rf omarchy-quattro
OMARCHY_UPSTREAM_REF=v4.0.6 ./scripts/install.sh
```

Theme wallpapers come from a second pinned clone, `omarchy-backgrounds/`
(`OMARCHY_BACKGROUNDS_REF`); delete it too to fetch a newer set.

---

## Credits

[Omarchy](https://omarchy.org) by DHH / 37signals.
[Quickshell](https://quickshell.org) by outfoxxed.
i3 base config derived from [Archcraft](https://github.com/archcraft-os/archcraft-i3wm).
