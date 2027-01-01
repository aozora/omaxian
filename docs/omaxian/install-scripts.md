# Install scripts

Day-one install is **[`omaxian-install.sh`](../../omaxian-install.sh)** (TUI) or
**[`bootstrap.sh`](../../bootstrap.sh)** (`curl | bash`). The three privilege-split
scripts live under [`scripts/`](../../scripts/); root `setup.sh` / `install.sh` /
`deploy.sh` are thin shims.

Agent-oriented rules:
[`agents/skills/install-scripts.md`](../../agents/skills/install-scripts.md).
Upstream clone / pin bumps:
[`docs/omarchy-port/upstream-tracking.md`](../omarchy-port/upstream-tracking.md).

---

## At a glance

| Script | Who runs it | Privilege | What it does |
| --- | --- | --- | --- |
| [`omaxian-install.sh`](../../omaxian-install.sh) | first-time / guided | **user** (sudo for apt) | whiptail TUI: setup → install → deploy → optional community plugins + apps |
| [`bootstrap.sh`](../../bootstrap.sh) | first-time remote | **user** | clone repo (or reuse), then `exec` `omaxian-install.sh` |
| [`scripts/setup.sh`](../../scripts/setup.sh) | once per machine (or when deps change) | **root** (`sudo`) | `apt` packages, session D-Bus, root-owned `omarchy-dns`, bundled fonts; may clone `omarchy-quattro/` |
| [`scripts/install.sh`](../../scripts/install.sh) | login user | **user** (refuses root) | seed `~/.local/share/omarchy/{themes,default,bin}` from upstream + the port |
| [`scripts/deploy.sh`](../../scripts/deploy.sh) | login user | **user** (refuses root) | copy `omaxian/` into `$HOME` (i3, Quickshell, `.xsessionrc`, …) |
| [`scripts/install-community-plugins.sh`](../../scripts/install-community-plugins.sh) | opt-in | **user** (+ sudo for plugin apt) | copy selected `community-plugins/` ports; install `omaxian.deps.json` apt packages |
| [`scripts/install-community-apps.sh`](../../scripts/install-community-apps.sh) | opt-in | **user** (+ sudo via each app’s `install.sh`) | run selected `community-apps/*/install.sh` |

```text
  omaxian-install.sh / bootstrap.sh
       └─► scripts/setup.sh     → system packages + /etc + /usr/local/libexec
       └─► scripts/install.sh   → ~/.local/share/omarchy  (themes / default / bin)
       └─► scripts/deploy.sh    → ~/.config, ~/.local/share (shell, …), ~/.xsessionrc
       └─► (optional) install-community-plugins.sh
       └─► (optional) install-community-apps.sh
```

Desktop `setup` / `install` / `deploy` never copy community plugins or apps.
The TUI (or the helpers above) does that only when you opt in.

---

## Why keep setup / install / deploy separate

1. **Privilege boundary** — `setup.sh` must use `apt` and write under `/etc` and
   `/usr/local`. `install.sh` / `deploy.sh` must never seed `/root` or run as
   root. A single blob still needs the same split internally.
2. **Re-run cadence** — after `git pull` you usually want `./scripts/install.sh`
   and/or `./scripts/deploy.sh`, not another `apt-get`.
3. **Partial / multi-user setups** — an admin can run `sudo ./scripts/setup.sh`
   once; each login user runs install + deploy.
4. **Safety on a live i3 session** — `deploy.sh` pauses picom and freezes shell
   file-reload; it must not be mixed with privileged package install paths.

They are **not** candidates for a full merge. Convenience wrappers:
`omaxian-install.sh`, `bootstrap.sh`, and `scripts/setup.sh --deploy`.

---

## First-time install

```sh
curl -fsSL https://raw.githubusercontent.com/aozora/omaxian/main/bootstrap.sh | bash
```

Or from a clone:

```sh
./omaxian-install.sh
# noninteractive: ./omaxian-install.sh --yes
```

Advanced (no TUI):

```sh
sudo ./scripts/setup.sh
./scripts/install.sh && ./scripts/deploy.sh
# or: sudo ./scripts/setup.sh --deploy
```

**Then log out and back in** (not `i3 restart`) so i3 inherits `PATH` /
`OMARCHY_PATH` from `~/.xsessionrc`.

Smoke:

```sh
omarchy-shell shell ping                 # → ok
omarchy-shell shell listPlugins | jq length
pgrep -x quickshell
```

---

## `omaxian-install.sh` (TUI)

- Preflight: requires `apt-get` / `dpkg-query` / `sudo`; warns (on the
  Welcome screen, or on stderr with `--yes`) about an untested distribution,
  less than 3 GB free in `$HOME`, or no DNS for `github.com`.
- Installs `whiptail` + `dialog` + `git` only when missing, after asking on the
  terminal. Only then does it run `apt-get update`; `setup.sh` runs its own.
  `--yes` installs `git` only, because `setup.sh` clones upstream before it
  installs packages.
- Asks for the sudo password in a whiptail password box, then refreshes the
  sudo ticket in the background until the installer exits, so long community
  app builds do not hit a hidden sudo prompt.
- Shows each phase (setup, install, deploy, plugins, apps) in a `dialog
  --gauge` that redraws in place: a spinner, the current step, elapsed time,
  a progress bar, and the last lines of output. Every phase is also appended
  to `~/.cache/omaxian/install-<timestamp>.log`; the failure box shows the
  last lines plus that path, and so does the final screen. Ctrl-C stops the
  running phase and its children.
- The step label comes from the phase's own output, using the
  `scripts/lib/ui.sh` line shapes: `-- section` (`-- i/N section` also moves
  the bar), `:: message`, `>> message`, and `   label ...` (`omaxian_step`,
  printed by `omaxian_spin` too). Label a quiet loop or a slow command with
  `omaxian_step` / `omaxian_spin` so the TUI names it.
- `omaxian_spin` draws a terminal spinner on a TTY. Under the TUI
  (`OMAXIAN_TUI_SPINNER=1`) it prints only start/end lines; elsewhere
  (`--yes`, logs) it prints a heartbeat with elapsed time every ~10 s.
- The installer's own `apt-get update` / install of `whiptail` / `dialog` /
  `git` (before the TUI exists) uses the terminal spinner.
- Box sizes are clamped to the terminal, so an 80×25 console still fits.
- Package installs run with `DEBIAN_FRONTEND=noninteractive` (passed through
  `sudo env`) so a debconf question cannot hang behind the gauge.
- Package radiolist: recommended (default) / minimal / + optional.
- Runs `scripts/setup.sh` (no `--deploy`), then `install.sh`, then `deploy.sh`.
- Checks that **Quickshell** is on `PATH` after setup. If missing, shows
  README-aligned install instructions (apt, Debian Forky / Devuan Freia pinning,
  or build-from-source) and flags the final checklist; does not abort the rest
  of the install.
- Asks whether to install community plugins; if yes, checklist + deps confirm
  (union of each port’s `omaxian.deps.json` `apt` list), then
  `scripts/install-community-plugins.sh`.
- Asks whether to install community apps; if yes, checklist, then (when any
  selected app pins a pre-built binary) "Download pre-built binaries" or
  "Build everything from source", then deps confirm: `apt` for apps that
  download, `apt` + `apt_build` for apps that build. Then
  `scripts/install-community-apps.sh` (each app’s own `install.sh`;
  `--from-source` when chosen). See
  [`community-apps/README.md`](../../community-apps/README.md#pre-built-binaries-omaxian-prebuilt). A failed
  plugin or app install does not abort the run; the final screen names the
  apps that failed (`install-community-apps.sh --report FILE`).
- `--yes` / `OMAXIAN_INSTALL_NONINTERACTIVE=1`: recommended desktop only, skip
  plugins and apps (still prints the Quickshell warning when missing).

Bootstrap env: `OMAXIAN_DIR` (default `~/projects/omaxian`), `OMAXIAN_REF`,
`OMAXIAN_REPO`. `bootstrap.sh` runs everything from a `main` call on its last
line (a truncated download executes nothing), refreshes apt before installing
`git`, and starts the installer with `/dev/tty` as stdin.

---

## `omaxian-plugins.sh` (TUI)

Run as your login user, from the checkout, after Omaxian is installed. Nothing
new is preselected, and each action asks for confirmation.

- **Install** lists the `community-plugins/` ports, with installed ones shown
  checked. For the newly checked ones it shows apt and manual dependencies, then
  runs `scripts/install-community-plugins.sh` on the terminal. Unchecking an
  installed plugin removes nothing.
- **Remove** lists everything in `~/.config/omarchy/plugins/`, including plugins
  added from elsewhere, and runs `omarchy-plugin-remove` for each choice: a
  symlink is unlinked, a git checkout is deleted, any other folder is moved to
  a hidden backup. It needs the running desktop. apt packages are kept.
- It does not update installed plugins or manage community apps.
- Output is appended to `~/.cache/omaxian/plugins-<timestamp>.log`.

## `setup.sh` (system)

```sh
sudo ./scripts/setup.sh              # required + recommended
sudo ./scripts/setup.sh --minimal    # required only
sudo ./scripts/setup.sh --optional   # also VM / GPU / niche extras
sudo ./scripts/setup.sh --deploy     # then run install.sh + deploy.sh as you
```

| Concern | Detail |
| --- | --- |
| Privilege | Re-execs under `sudo` if needed. Desktop package installs live here. |
| Upstream | Clones `omarchy-quattro/` when missing (same pin as `install.sh`). |
| Packages | Arrays `REQUIRED`, `RECOMMENDED`, `OPTIONAL` in the script. Skips names this suite does not ship; warns (e.g. `quickshell` on Debian &lt; 13 / Devuan). |
| Session | Enables `use-session-dbus` in `/etc/X11/Xsession.options` so Quickshell reaches the bus. |
| Privileged helper | Installs root-owned `/usr/local/libexec/omaxian/omarchy-dns`. |
| Media Viewer | Installs [`community-apps/omaview`](../../community-apps/omaview/) into the target user’s `~/.local` as the picture viewer (not with `--minimal`). |
| Fonts | Copies bundled fonts into the target user’s `~/.local/share/fonts` and runs `fc-cache`. The `monospace` → JetBrainsMono Nerd Font alias is a dotfile: `deploy.sh` installs `~/.config/fontconfig/conf.d/50-omaxian.conf`. |
| Idempotent | Safe to re-run. |

On non-systemd hosts it may pull **elogind** so `loginctl` / `xss-lock` work.

Community-plugin and community-app apt packages are **not** in these arrays —
see each port’s `omaxian.deps.json` and the community install helpers.

---

## `install.sh` (share tree)

```sh
./scripts/install.sh
OMARCHY_UPSTREAM_URL=… OMARCHY_UPSTREAM_REF=… ./scripts/install.sh
```

| Concern | Detail |
| --- | --- |
| Privilege | Must be the login user. If invoked via `sudo`, re-execs as `$SUDO_USER`. |
| Upstream | Clones `omarchy-quattro/` when missing; leaves an existing checkout alone. |
| Writes | Always replaces `~/.local/share/omarchy/{themes,default,bin}`. Themes + `default/` from upstream; Omaxian-only themes (e.g. `nebula-ridge`) overlaid from `omaxian/`; `bin/` and menu/agents overlays from the port. |
| Leaves alone | `~/.config/omarchy/themes` (user overlays only — left empty on purpose). Dock settings file written only when missing. |
| Does not | Deploy i3 / Quickshell / `.xsessionrc` — that is `deploy.sh`. |

Bump upstream: wipe the clone, set the pin in **both** `scripts/setup.sh` and
`scripts/install.sh` (or pass `OMARCHY_UPSTREAM_REF`), then re-run `install.sh`. See
[upstream-tracking](../omarchy-port/upstream-tracking.md).

---

## `deploy.sh` (home configs)

```sh
./scripts/deploy.sh
```

| Concern | Detail |
| --- | --- |
| Privilege | Login user only; refuses root. |
| Copies | `omaxian/.config/*` → `~/.config/`; `omaxian/.local/share/*` → `~/.local/share/`; `omaxian/.xsessionrc`; `omaxian/.icons`. |
| `shell.json` | Seeds `~/.config/omarchy/shell.json` from `$OMARCHY_PATH/shell.json` **only when missing**. Settings / bar layout survive redeploy. Never delete that user file from automation. |
| `keyboard.json` | Seeds `~/.config/omarchy/keyboard.json` from `/etc/default/keyboard` **only when missing** (`omarchy-keyboard-apply --seed-config`). Never overwrite an existing user layout list. |
| Live i3 | Raises `$XDG_RUNTIME_DIR/omaxian-deploy.lock`, **stops picom** for the copy, rsyncs (temp + rename — no truncate of open scripts), restarts picom. Does **not** run `i3-msg reload` or `omarchy-restart-shell`. |
| QML | Applies on the **next full login**. Optional after deploy returns: `i3-msg reload` for binds only. |

`deploy.sh` overwrites files that exist in the port tree; it does not delete
orphans left from older deploys.

---

## What to re-run when

| Situation | Command |
| --- | --- |
| Fresh machine | `./omaxian-install.sh` or `curl …/bootstrap.sh \| bash` |
| Fresh machine (no TUI) | `sudo ./scripts/setup.sh` then `./scripts/install.sh && ./scripts/deploy.sh` (or `--deploy`) |
| New apt deps / fonts / `omarchy-dns` | `sudo ./scripts/setup.sh` |
| New upstream tag / themes / `bin/` | wipe `omarchy-quattro/` if bumping pin → `./scripts/install.sh` (often deploy too) |
| QML, i3, picom, dunst, or other `omaxian/` edits | `./scripts/deploy.sh`, then **log out / log in** for QML |
| Only i3 binds changed (already deployed) | `i3-msg reload` after deploy returns |
| Optional community plugin | TUI, or `./scripts/install-community-plugins.sh` — see [`community-plugins/README.md`](../../community-plugins/README.md) |
| Optional community app | TUI, or `./scripts/install-community-apps.sh` / per-app `install.sh` — see [`community-apps/README.md`](../../community-apps/README.md) |

---

## Paths cheat sheet

| Path | Role | Written by |
| --- | --- | --- |
| `omarchy-quattro/` | Pinned upstream clone (gitignored, read-only) | `setup.sh` / `install.sh` when absent |
| `omarchy-backgrounds/` | Pinned theme wallpapers (gitignored) | `install.sh` when absent |
| `~/.local/share/omarchy/` (`$OMARCHY_PATH`) | Stock themes, `default/`, `bin/`, shell after deploy | `install.sh` + `deploy.sh` |
| `~/.config/omarchy/shell.json` | User bar / Settings layout | `deploy.sh` once if missing |
| `~/.config/omarchy/keyboard.json` | XKB layouts (Settings → Keyboard) | `deploy.sh` once from `/etc/default/keyboard` if missing |
| `~/.config/omarchy/themes/` | User theme overlays | user (install leaves empty) |
| `~/.config/omarchy/plugins/` | Community / third-party plugins | TUI helper, `omarchy-plugin-add`, or rsync |
| `community-plugins/*/omaxian.deps.json` | Declared apt + manual deps for a port | maintainers |
| `community-apps/*/omaxian.deps.json` | Declared apt / apt_build + manual deps for an app (read by its `install.sh` and the TUI) | maintainers |
| `community-apps/*/.omaxian-prebuilt` | Pinned pre-built binary (url, sha256, source tree) | `.github/workflows/community-apps.yml` PRs; disktree by hand (no pin at present) |
| `~/.xsessionrc` | Exports `OMARCHY_PATH` and prepends `bin` to `PATH` | `deploy.sh` |
