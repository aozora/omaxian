#!/bin/bash
# setup.sh — install every system dependency Omaxian needs on a fresh
# Debian (systemd or sysvinit) or Devuan install. Idempotent; safe to re-run.
#
#   sudo ./scripts/setup.sh              required + recommended + the tools the scripts call
#   sudo ./scripts/setup.sh --minimal    only the hard-required set (no media/menus/extras)
#   sudo ./scripts/setup.sh --optional   also VM / GPU / niche extras (spice, …)
#   sudo ./scripts/setup.sh --deploy     after installing, run install.sh + deploy.sh as you
#
# Step 1 always clones upstream Omarchy into omarchy-quattro/ (pinned; override
# with OMARCHY_UPSTREAM_URL / OMARCHY_UPSTREAM_REF). It does NOT deploy the port
# itself (install.sh + deploy.sh) beyond the bundled fonts and the one
# session-D-Bus toggle Quickshell needs to reach the bus.
#
# Prefer ./omaxian-install.sh for first-time setup (TUI). Root ./setup.sh is a shim.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/ui.sh
source "$SCRIPT_DIR/lib/ui.sh"

# Upstream Omarchy is cloned into omarchy-quattro/ (pinned), not vendored.
# Override with: OMARCHY_UPSTREAM_URL=… OMARCHY_UPSTREAM_REF=…
UPSTREAM_URL="${OMARCHY_UPSTREAM_URL:-https://github.com/omacom/omarchy.git}"
UPSTREAM_REF="${OMARCHY_UPSTREAM_REF:-v4.6.1}"

WITH_RECOMMENDED=1
WITH_OPTIONAL=0
RUN_DEPLOY=0
for arg in "$@"; do
	case "$arg" in
		--minimal)   WITH_RECOMMENDED=0 ;;
		--optional)  WITH_OPTIONAL=1 ;;
		--deploy)    RUN_DEPLOY=1 ;;
		-h|--help)   sed -n '2,14p' "$0"; exit 0 ;;
		*)           echo "unknown option: $arg" >&2; exit 2 ;;
	esac
done

# --- step 1: populate omarchy-quattro/ from upstream (pinned) -----------------
# Clone only when absent — an existing checkout is left untouched so upstream
# bumps stay deliberate (re-clone by deleting the dir, or bump
# OMARCHY_UPSTREAM_REF, then re-run). Runs as the invoking user, before the
# sudo re-exec below.
ensure_upstream() {
	local dir="$REPO_DIR/omarchy-quattro" tmp
	if [ -e "$dir/.git" ]; then
		omaxian_info "omarchy-quattro/ kept ($(git -C "$dir" describe --tags --always 2>/dev/null || echo unknown))"
		return 0
	fi
	command -v git >/dev/null 2>&1 || { omaxian_err "git not found — cannot fetch upstream"; exit 1; }
	omaxian_step "cloning upstream Omarchy ($UPSTREAM_REF)"
	tmp="$dir.tmp.$$"
	rm -rf "$tmp"
	if ! git clone --depth 1 --branch "$UPSTREAM_REF" "$UPSTREAM_URL" "$tmp" 2>/dev/null; then
		omaxian_info "'$UPSTREAM_REF' not a branch/tag — full clone + checkout"
		rm -rf "$tmp"
		git clone "$UPSTREAM_URL" "$tmp"
		git -C "$tmp" checkout --detach "$UPSTREAM_REF"
	fi
	mkdir -p "$dir"
	( shopt -s dotglob nullglob; mv "$tmp"/* "$dir"/ )
	rm -rf "$tmp"
	if [ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then
		chown -R "$SUDO_USER:$(id -gn "$SUDO_USER")" "$dir"
	fi
	omaxian_info "ready ($(git -C "$dir" describe --tags --always 2>/dev/null || echo "$UPSTREAM_REF"))"
}
ensure_upstream

# --- become root for apt -------------------------------------------------------
if [ "$(id -u)" -ne 0 ]; then
	omaxian_msg "setup needs root — re-running under sudo"
	exec sudo -E "$0" "$@"
fi

TARGET_USER="${SUDO_USER:-root}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

omaxian_banner
omaxian_msg "setup  $TARGET_USER  $TARGET_HOME"
omaxian_info "repo $REPO_DIR"

# --- package sets -----------------------------------------------------------
# Hard-required: without one of these something core (bar, session, input
# focus, theming, audio/brightness keys, lock, notifications) does not work.
REQUIRED=(
	# bootstrap (rsync: live deploy must replace files by rename, not truncate)
	git rsync ca-certificates curl jq
	# window manager, compositor, session bus
	i3-wm picom dbus-x11
	x11-utils x11-xserver-utils x11-xkb-utils
	# terminal + notifications
	kitty dunst libnotify-bin
	# network / bluetooth / audio / power / brightness
	network-manager bluez rfkill pulseaudio-utils brightnessctl upower
	# wallpaper, lock, idle
	hsetroot i3lock xss-lock
	# launcher window-raise, clipboard, live GTK theme push
	xdotool xclip xsettingsd
	# python input-focus helper + i3 IPC (alternating splits) + plugin live watch
	python3 python3-xlib python3-i3ipc inotify-tools
	# polkit agent for pkexec prompts
	mate-polkit
	# process/query tools the scripts shell out to
	psmisc procps xdg-user-dirs
	# QML modules Quickshell plugins import (bar/layouts, controls, tray/effects, shapes, FolderPicker)
	qml6-module-qtquick-layouts
	qml6-module-qtquick-controls
	qml6-module-qtquick-shapes
	qml6-module-qt-labs-folderlistmodel
	qml6-module-qtquick-effects
	# Qt WebP/TIFF decoders — stock theme backgrounds are .webp (wallpaper thumbnails)
	qt6-image-formats-plugins
	# fonts + icons
	fontconfig fonts-jetbrains-mono fonts-noto-color-emoji papirus-icon-theme
	# Yaru variants named by the stock themes (icons.theme)
	yaru-theme-icon
)

# Recommended: every widget/panel people actually use.
RECOMMENDED=(
	# media keys / MPRIS (omaxian.media). MPD stack omitted — `mpd` postinst
	# fails on Devuan/sysvinit; install mpd/mpdris2/mpc yourself if wanted.
	playerctl
	# screenshots + `convert` for the colour-picker swatch
	maim flameshot imagemagick
	# Trigger → Capture → Text / QR Code
	tesseract-ocr tesseract-ocr-eng zbar-tools
	# region picker for screen recording (gpu-screen-recorder via Flatpak)
	slop
	# file chooser fallback for Trigger → Share (portal preferred)
	zenity
	# managers opened by widgets (FM is not pinned — Super+Shift+F uses omarchy-launch-files / XDG)
	blueman network-manager-gnome nm-connection-editor
	# battery %, Wi-Fi QR, colour picker, night light
	acpi qrencode gpick redshift
	# power manager started by i3_autostart
	xfce4-power-manager
	# fancy locker, slideshow lock (xsecurelock + mpv) + Intel backlight path + `light` fallback
	i3lock-fancy xsecurelock mpv xbacklight light
	# bar keyboard-layout click-to-cycle (falls back to xdotool / setxkbmap)
	xkb-switch
	# re-applies keyboard layouts after hotplug (omarchy-keyboard-watch)
	inputplug
	# themed system fetch (omarchy-theme-set → ~/.config/fastfetch/config.jsonc)
	fastfetch
	# honours ~/.config/xdg-terminals.list from Setup → Defaults → Terminal
	xdg-terminal-exec
	# fallback editor when Plain is not installed (Setup → Default → Editor)
	neovim
)

# Optional: hardware- or host-specific; nothing breaks without them.
OPTIONAL=(
	spice-vdagent          # VM clipboard sharing + display auto-resize
	thunar                 # XFCE file manager; Ubuntu/GNOME already ships Nautilus
	power-profiles-daemon  # omarchy-powerprofiles-*; sysvinit unit installed below
	openresolv             # lets omarchy-dns flush the resolver cache
	# PipeWire audio stack (Devuan/non-systemd: i3_audio starts these).
	# Use this *or* classic `pulseaudio` (usually already installed on PA-only
	# hosts). Clients always talk via pactl from REQUIRED pulseaudio-utils.
	pipewire-pulse wireplumber
	# PipeWire Bluetooth audio (A2DP/HFP). Without it WirePlumber registers no
	# endpoints and blueman fails with "No audio endpoints registered".
	libspa-0.2-bluetooth
)

# No systemd (Devuan / sysvinit Debian): pull elogind so loginctl / xss-lock /
# the locker's session hooks work. On systemd hosts logind already provides it.
if [ ! -d /run/systemd/system ]; then
	REQUIRED+=(elogind libpam-elogind)
fi

# --- resolve + install ----------------------------------------------------------
export DEBIAN_FRONTEND=noninteractive

omaxian_phase "apt"
# -qq is silent for minutes on slow mirrors; spinner keeps TUI/TTY alive.
omaxian_spin "apt update" apt-get update -qq

PKGS=("${REQUIRED[@]}")
if (( WITH_RECOMMENDED )); then PKGS+=("${RECOMMENDED[@]}"); fi
if (( WITH_OPTIONAL ));    then PKGS+=("${OPTIONAL[@]}");    fi

# Quickshell is only in Debian trixie (13) and newer — not in Devuan daedalus.
# Track it for the closing summary rather than aborting.
QUICKSHELL_OK=1
if apt-cache show quickshell >/dev/null 2>&1; then
	PKGS+=(quickshell)
else
	QUICKSHELL_OK=0
fi

# Drop anything this suite doesn't ship; report it once.
# One apt-cache/apt-get -s per package: quiet for a while on slow disks.
omaxian_step "checking which packages this suite ships"
AVAIL=()
MISSING=()
UNINSTALLABLE=()
while read -r p; do
	[ -n "$p" ] || continue
	if apt-cache show "$p" >/dev/null 2>&1; then
		# Some suites can briefly expose a package whose exact-version deps are no
		# longer satisfiable against the currently installed security updates
		# (observed with rfkill on Devuan Excalibur). Skip those instead of aborting
		# the whole bootstrap; the summary calls them out for manual follow-up.
		if apt-get install -s "$p" >/dev/null 2>&1; then
			AVAIL+=("$p")
		else
			UNINSTALLABLE+=("$p")
		fi
	else
		MISSING+=("$p")
	fi
done < <(printf '%s\n' "${PKGS[@]}" | sort -u)

omaxian_step "installing ${#AVAIL[@]} packages"
apt-get install -y "${AVAIL[@]}"

# --- session D-Bus (Quickshell must reach the bus) -----------------------------
omaxian_phase "session"
OPTS=/etc/X11/Xsession.options
if [ -f "$OPTS" ]; then
	if ! grep -qxF 'use-session-dbus' "$OPTS"; then
		echo 'use-session-dbus' >> "$OPTS"
		omaxian_info "enabled use-session-dbus"
	else
		omaxian_info "use-session-dbus already set"
	fi
else
	cat > "$OPTS" <<-'EOF'
	allow-failsafe
	allow-user-modmap
	allow-user-resources
	allow-user-xsession
	use-ssh-agent
	use-session-dbus
	EOF
	omaxian_info "created Xsession.options"
fi

# --- privileged helpers (root-owned; never elevate user-writable bin/) ---------
# omarchy-dns must re-exec a root-owned path under sudo/pkexec. Elevating the
# copy in ~/.local/share/omarchy/bin would be LPE on this port (no /usr/bin
# package). Keep this in sync when the script changes: re-run setup.sh.
DNS_SRC="$REPO_DIR/omaxian/.local/share/omarchy/bin/omarchy-dns"
DNS_DST=/usr/local/libexec/omaxian/omarchy-dns
if [ -f "$DNS_SRC" ]; then
	install -D -o root -g root -m 0755 "$DNS_SRC" "$DNS_DST"
	omaxian_info "omarchy-dns → $DNS_DST"
fi

# --- power-profiles-daemon on sysvinit/Devuan ---------------------------------
# Debian's package only ships a systemd unit (D-Bus Exec=/bin/false). Without
# an init script the daemon never starts and powerprofilesctl fails. Skip on
# systemd hosts where the packaged unit owns startup.
PPD_INIT_SRC="$REPO_DIR/packaging/sysvinit/power-profiles-daemon"
PPD_INIT_DST=/etc/init.d/power-profiles-daemon
if [ ! -d /run/systemd/system ] \
	&& [ -x /usr/libexec/power-profiles-daemon ] \
	&& [ -f "$PPD_INIT_SRC" ]; then
	install -D -o root -g root -m 0755 "$PPD_INIT_SRC" "$PPD_INIT_DST"
	update-rc.d power-profiles-daemon defaults >/dev/null
	if service power-profiles-daemon status >/dev/null 2>&1; then
		omaxian_info "power-profiles-daemon already running"
	elif service power-profiles-daemon start; then
		omaxian_info "started power-profiles-daemon"
	else
		omaxian_err "power-profiles-daemon init installed but start failed"
	fi
fi

# --- bundled fonts (JetBrainsMono/Iosevka Nerd, Weather Icons, Feather) --------
FONT_SRC="$REPO_DIR/omaxian/.local/share/fonts"
if [ -d "$FONT_SRC" ] && [ "$TARGET_USER" != root ]; then
	FONT_DST="$TARGET_HOME/.local/share/fonts"
	TARGET_GROUP="$(id -gn "$TARGET_USER")"
	install -d -o "$TARGET_USER" -g "$TARGET_GROUP" "$FONT_DST"
	cp -r "$FONT_SRC/." "$FONT_DST/"
	chown -R "$TARGET_USER:$TARGET_GROUP" "$FONT_DST"
	omaxian_spin "font cache" sudo -u "$TARGET_USER" fc-cache -f || true
	omaxian_info "bundled fonts → $FONT_DST"
fi

# --- optional: deploy the port ------------------------------------------------
if (( RUN_DEPLOY )); then
	if [ "$TARGET_USER" = root ]; then
		omaxian_err "--deploy skipped: run install.sh + deploy.sh as your user, not root"
	else
		omaxian_msg "running install.sh + deploy.sh as $TARGET_USER"
		sudo -u "$TARGET_USER" -H env OMAXIAN_NESTED=1 bash -c \
			"cd '$REPO_DIR' && '$SCRIPT_DIR/install.sh' && '$SCRIPT_DIR/deploy.sh'"
	fi
fi

# --- Media Viewer (community-apps/omaview), the picture viewer ----------------
# Packages are installed here as root; the app itself goes to the target user's
# ~/.local. A failure is reported and does not abort the rest of setup.
VIEWER_DIR="$REPO_DIR/community-apps/omaview"

viewer_apt() {
	local p pkgs=()
	while read -r p; do
		if apt-cache show "$p" >/dev/null 2>&1; then pkgs+=("$p"); fi
	done < <(jq -r ".$1 // [] | .[]" "$VIEWER_DIR/omaxian.deps.json")
	(( ${#pkgs[@]} )) && apt-get install -y --no-remove "${pkgs[@]}"
}

viewer_install() {
	sudo -u "$TARGET_USER" -H "$VIEWER_DIR/install.sh" --skip-apt "$@"
}

if (( WITH_RECOMMENDED )) && [[ $TARGET_USER != root ]]; then
	omaxian_step "installing Media Viewer"
	# No usable pre-built binary: add the build packages and compile.
	if ! { viewer_apt apt && { viewer_install || { viewer_apt apt_build && viewer_install --from-source; }; }; }; then
		omaxian_err "Media Viewer not installed; retry: ./community-apps/omaview/install.sh"
	fi
fi

# --- summary ----------------------------------------------------------------
omaxian_done "setup done"
if (( ! QUICKSHELL_OK )); then
	omaxian_err "quickshell not in this suite's apt — bar needs a manual install"
	omaxian_info "https://quickshell.org/docs/guide/install/"
fi
if [ "${#MISSING[@]}" -gt 0 ]; then
	omaxian_info "not in apt (optional): ${MISSING[*]}"
fi
if [ "${#UNINSTALLABLE[@]}" -gt 0 ]; then
	omaxian_info "in apt but not installable now: ${UNINSTALLABLE[*]}"
fi
if (( ! RUN_DEPLOY )) && [[ ${OMAXIAN_NESTED:-0} != 1 ]]; then
	omaxian_info "next: ./scripts/install.sh && ./scripts/deploy.sh"
	omaxian_info "  or: ./omaxian-install.sh"
fi
if [[ ${OMAXIAN_NESTED:-0} != 1 ]]; then
	omaxian_info "then: full login to an i3 / Omaxian session (not i3 restart)"
fi
