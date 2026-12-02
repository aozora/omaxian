#!/bin/bash
# install.sh — seed ~/.local/share/omarchy and ~/.config/omarchy from this
# repo. Idempotent for the dock settings file; themes/default/bin are always
# refreshed from upstream + the port. Does NOT deploy i3/QS dotfiles — that
# is deploy.sh.
#
# Layout (do not confuse these):
#   ~/.local/share/omarchy/themes/   ← upstream themes + Omaxian overlays (nebula-ridge, …)
#   ~/.local/share/omarchy/default/  ← upstream themed/*.tpl templates
#   ~/.local/share/omarchy/bin/      ← omaxian-ported omarchy-* commands
#   ~/.config/omarchy/themes/        ← user overrides only (empty by design)
#   ~/.config/omarchy/themed/        ← created empty; deploy.sh fills *.tpl
#
#   ./scripts/install.sh
#   OMARCHY_UPSTREAM_URL=… OMARCHY_UPSTREAM_REF=… ./scripts/install.sh
#
# Must run as the login user (paths under that user's home). If invoked via
# sudo, re-execs as $SUDO_USER so themes do not land in /root/.
# Prefer ./omaxian-install.sh for first-time setup (TUI). Root ./install.sh is a shim.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/ui.sh
source "$SCRIPT_DIR/lib/ui.sh"

# --- resolve install target (never seed root's home by accident) -------------
if [ "$(id -u)" -eq 0 ]; then
	if [ -z "${SUDO_USER:-}" ] || [ "$SUDO_USER" = root ]; then
		omaxian_err "refuse to install as root — run:  ./scripts/install.sh"
		echo "   (or:  sudo -u \$USER -H ./scripts/install.sh)" >&2
		exit 1
	fi
	omaxian_msg "re-exec as $SUDO_USER (was root via sudo)"
	exec sudo -u "$SUDO_USER" -H "$0" "$@"
fi

TARGET_HOME="${HOME}"
OMARCHY_SHARE="$TARGET_HOME/.local/share/omarchy"
OMARCHY_CONFIG="$TARGET_HOME/.config/omarchy"

REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Upstream Omarchy is not vendored — it is cloned into omarchy-quattro/ (pinned).
# Override either with an env var: OMARCHY_UPSTREAM_URL=… OMARCHY_UPSTREAM_REF=…
UPSTREAM_URL="${OMARCHY_UPSTREAM_URL:-https://github.com/omacom/omarchy.git}"
UPSTREAM_REF="${OMARCHY_UPSTREAM_REF:-v4.6.0-rc3}"
# Since 4.6 the stock wallpapers live in their own repository.
BACKGROUNDS_URL="${OMARCHY_BACKGROUNDS_URL:-https://github.com/omacom/omarchy-themes-backgrounds.git}"
BACKGROUNDS_REF="${OMARCHY_BACKGROUNDS_REF:-v2026.11.30}"

omaxian_banner
omaxian_msg "install  $(id -un)  $TARGET_HOME"
omaxian_info "repo $REPO_DIR"
omaxian_info "upstream $UPSTREAM_URL @ $UPSTREAM_REF"

# --- step 1: populate omarchy-quattro/ from upstream --------------------------
# Clone only when absent — an existing checkout is left untouched so upstream
# bumps stay deliberate (re-clone by deleting the dir, or bump
# OMARCHY_UPSTREAM_REF, then re-run). Either way we continue to step 2.
omaxian_phase "1/4  upstream Omarchy"
UPSTREAM_DIR="$REPO_DIR/omarchy-quattro"
if [ -e "$UPSTREAM_DIR/.git" ]; then
	omaxian_info "omarchy-quattro/ kept ($(git -C "$UPSTREAM_DIR" describe --tags --always 2>/dev/null || echo unknown))"
else
	command -v git >/dev/null 2>&1 || { omaxian_err "git not found — cannot fetch upstream"; exit 1; }
	omaxian_step "cloning upstream Omarchy ($UPSTREAM_REF)"
	tmp="$UPSTREAM_DIR.tmp.$$"
	rm -rf "$tmp"
	if ! git clone --depth 1 --branch "$UPSTREAM_REF" "$UPSTREAM_URL" "$tmp" 2>/dev/null; then
		omaxian_info "'$UPSTREAM_REF' not a branch/tag — full clone + checkout"
		rm -rf "$tmp"
		git clone "$UPSTREAM_URL" "$tmp"
		git -C "$tmp" checkout --detach "$UPSTREAM_REF"
	fi
	mkdir -p "$UPSTREAM_DIR"
	( shopt -s dotglob nullglob; mv "$tmp"/* "$UPSTREAM_DIR"/ )
	rm -rf "$tmp"
	omaxian_info "ready ($(git -C "$UPSTREAM_DIR" describe --tags --always 2>/dev/null || echo "$UPSTREAM_REF"))"
fi

# Same rule as above: cloned once, then left alone. A failed fetch is not fatal:
# themes still apply, only their wallpapers are missing until a re-run.
BACKGROUNDS_DIR="$REPO_DIR/omarchy-backgrounds"
if [ -e "$BACKGROUNDS_DIR/.git" ]; then
	omaxian_info "omarchy-backgrounds/ kept ($(git -C "$BACKGROUNDS_DIR" describe --tags --always 2>/dev/null || echo unknown))"
else
	omaxian_step "cloning theme backgrounds ($BACKGROUNDS_REF)"
	tmp="$BACKGROUNDS_DIR.tmp.$$"
	rm -rf "$tmp"
	if git clone --depth 1 --branch "$BACKGROUNDS_REF" "$BACKGROUNDS_URL" "$tmp" 2>/dev/null; then
		rm -rf "$BACKGROUNDS_DIR"
		mv "$tmp" "$BACKGROUNDS_DIR"
		omaxian_info "backgrounds ready"
	else
		rm -rf "$tmp"
		omaxian_err "could not fetch theme backgrounds — re-run install.sh when online"
	fi
fi

# --- step 2: sanity-check the checkout ---------------------------------------
omaxian_phase "2/4  verify layout"
if [ ! -d "$UPSTREAM_DIR/themes" ] || [ ! -d "$UPSTREAM_DIR/default" ]; then
	omaxian_err "omarchy-quattro/ has no themes/ or default/ — wrong upstream ref?"
	exit 1
fi
THEME_COUNT=$(find "$UPSTREAM_DIR/themes" -mindepth 1 -maxdepth 1 -type d | wc -l)
omaxian_info "themes/ ($THEME_COUNT) and default/ OK"

# --- step 3: refresh ~/.local/share/omarchy ----------------------------------
# themes + default come from upstream; bin/ comes from the omaxian port
# (X11-adapted wrappers). Always replace those three trees so a re-run picks
# up upstream bumps and port changes; leave the rest of the share dir alone.
#
# ~/.config/omarchy/themes stays empty here on purpose — that dir is for
# user-installed overrides (omarchy-theme-list merges it with the share tree).
omaxian_phase "3/4  seed share"
mkdir -p "$OMARCHY_SHARE" "$OMARCHY_CONFIG"/{themes,themed}
rm -rf "$OMARCHY_SHARE"/{themes,default,bin,icons}

cp -r "$UPSTREAM_DIR/themes" "$OMARCHY_SHARE/themes"

# A theme carrying a hardware file is made for one vendor's machines. The port
# has no hardware gate, so it is not offered.
for marker in "$OMARCHY_SHARE/themes"/*/hardware; do
	[ -f "$marker" ] && rm -rf "${marker%/hardware}"
done
INSTALLED=$(find "$OMARCHY_SHARE/themes" -mindepth 1 -maxdepth 1 -type d | wc -l)

# 4.6 themes ship neither wallpapers nor icons.theme. Add both back, only where
# the checkout has none (an older pinned ref still carries its own).
for theme_dir in "$OMARCHY_SHARE/themes"/*/; do
	name=$(basename "$theme_dir")
	if [ ! -d "$theme_dir/backgrounds" ] && [ -d "$BACKGROUNDS_DIR/$name" ]; then
		cp -r "$BACKGROUNDS_DIR/$name" "$theme_dir/backgrounds"
	fi
done
while read -r name icon; do
	theme_dir="$OMARCHY_SHARE/themes/$name"
	if [ -d "$theme_dir" ] && [ ! -f "$theme_dir/icons.theme" ]; then
		printf '%s\n' "$icon" >"$theme_dir/icons.theme"
	fi
done <"$SCRIPT_DIR/lib/theme-icons"

# Omaxian-only themes (e.g. nebula-ridge, the default) live under the port tree
# and are not in upstream. Overlay them so install alone (before deploy) still
# has the first-run theme.
PORT_THEMES="$REPO_DIR/omaxian/.local/share/omarchy/themes"
if [ -d "$PORT_THEMES" ]; then
	PORT_THEME_COUNT=0
	for theme_dir in "$PORT_THEMES"/*/; do
		[ -d "$theme_dir" ] || continue
		name=$(basename "$theme_dir")
		rm -rf "$OMARCHY_SHARE/themes/$name"
		cp -r "$theme_dir" "$OMARCHY_SHARE/themes/$name"
		PORT_THEME_COUNT=$((PORT_THEME_COUNT + 1))
	done
	if [ "$PORT_THEME_COUNT" -gt 0 ]; then
		INSTALLED=$(find "$OMARCHY_SHARE/themes" -mindepth 1 -maxdepth 1 -type d | wc -l)
		omaxian_info "themes $INSTALLED (incl. $PORT_THEME_COUNT port)"
	else
		omaxian_info "themes $INSTALLED"
	fi
else
	omaxian_info "themes $INSTALLED"
fi

cp -r "$UPSTREAM_DIR/default" "$OMARCHY_SHARE/default"

# Overlay the Devuan/X11 menu definition. Upstream's JSONC is Arch/Hyprland
# (Install/Remove/AUR/…). User extensions cannot delete items, so this
# replaces the file the omarchy.menu plugin reads.
PORT_MENU="$REPO_DIR/omaxian/.local/share/omarchy/default/omarchy/omarchy-menu.jsonc"
if [ -f "$PORT_MENU" ]; then
	mkdir -p "$OMARCHY_SHARE/default/omarchy"
	cp "$PORT_MENU" "$OMARCHY_SHARE/default/omarchy/omarchy-menu.jsonc"
fi

# Replace Arch/Hyprland end-user agent skills with the Omaxian set
# (i3, apt, maim, no uwsm). deploy.sh also copies this tree.
PORT_AGENTS="$REPO_DIR/omaxian/.local/share/omarchy/default/agents"
if [ -d "$PORT_AGENTS" ]; then
	rm -rf "$OMARCHY_SHARE/default/agents"
	cp -r "$PORT_AGENTS" "$OMARCHY_SHARE/default/agents"
fi

cp -r "$REPO_DIR/omaxian/.local/share/omarchy/bin" "$OMARCHY_SHARE/bin"

# App icon sets. Draw the current one now when a theme is already active;
# otherwise the next omarchy-theme-set does it.
if [ -d "$UPSTREAM_DIR/icons" ]; then
	cp -r "$UPSTREAM_DIR/icons" "$OMARCHY_SHARE/icons"
	if [ -f "$TARGET_HOME/.local/state/omarchy/current/theme/colors.toml" ]; then
		HOME="$TARGET_HOME" OMARCHY_PATH="$OMARCHY_SHARE" PATH="$OMARCHY_SHARE/bin:$PATH" \
			omarchy-theme-set-icons || omaxian_info "icon set not drawn; it will be on the next theme change"
	fi
else
	omaxian_info "no icons/ in omarchy-quattro/ — remove it and re-run to get the icon sets"
fi

# Seed applications from upstream (webapp .desktop files), then overlay the
# port's handler (omarchy-launch-editor.desktop for Setup → Default → Editor).
if [ -d "$UPSTREAM_DIR/applications" ]; then
	mkdir -p "$OMARCHY_SHARE/applications"
	cp -a "$UPSTREAM_DIR/applications/." "$OMARCHY_SHARE/applications/"
fi
PORT_APPS="$REPO_DIR/omaxian/.local/share/omarchy/applications"
if [ -d "$PORT_APPS" ]; then
	mkdir -p "$OMARCHY_SHARE/applications"
	cp -a "$PORT_APPS/." "$OMARCHY_SHARE/applications/"
fi

# Runtime version for Settings → About (`omarchy-system-info`).
if [ -f "$REPO_DIR/version" ]; then
	cp "$REPO_DIR/version" "$OMARCHY_SHARE/version"
fi
omaxian_info "default/ + bin/ + menu/agents/applications overlays"

if [ "$INSTALLED" -eq 0 ]; then
	omaxian_err "no themes landed in $OMARCHY_SHARE/themes — aborting"
	exit 1
fi

# --- step 4: seed dock settings (once) ---------------------------------------
# docs/dock.md — write defaults only when missing so a reinstall never
# clobbers an existing customization.
omaxian_phase "4/4  dock settings"
DOCK_SETTINGS="$OMARCHY_CONFIG/dock-settings.json"
if [ ! -f "$DOCK_SETTINGS" ]; then
	cat > "$DOCK_SETTINGS" <<'EOF'
{
  "fullWidth": false,
  "roundedCorners": true,
  "hoverAnimation": true
}
EOF
	omaxian_info "wrote defaults"
else
	omaxian_info "kept existing"
fi

omaxian_done "install done — $INSTALLED themes → $OMARCHY_SHARE"
if [[ ${OMAXIAN_NESTED:-0} != 1 ]]; then
	omaxian_info "next: ./scripts/deploy.sh"
fi
