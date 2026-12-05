#!/bin/bash
# Omaxian / Debian install for Omamail (standalone NSH mail and calendar app).
# Run from this directory, or: community-apps/omamail/install.sh
#
#   ./install.sh              # upstream's pinned binary → ~/.local
#   ./install.sh --skip-apt   # do not apt-get install deps
#   ./install.sh --no-plugin  # do not install the bar widget
#
# Upstream builds with the NSH toolchain; this port installs upstream's release
# tarball, checked against the sha256 below. To bump: change VERSION and both
# checksums (from the release's SHA256SUMS), .omaxian-upstream-commit,
# .omaxian-upstream-version, and plugin/manifest.json.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
BIN_DIR="$PREFIX/bin"
APP_HOME="$PREFIX/share/omamail/Omamail"
APPS_DIR="$PREFIX/share/applications"
DESKTOP_ID="dev.huacnlee.omamail"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
PLUGIN_DIR="$HOME/.config/omarchy/plugins/omamail"
I3_BINDS="$CONFIG_HOME/i3/config.d/99-omamail-default-mail.conf"

VERSION="$(<"$ROOT/.omaxian-upstream-version")"
SHA256_x86_64="fb43cbedcf4a7ea63f7f7dea8c110867120b5a4ff7934020a73f2d57389fc161"
SHA256_aarch64="7a6963bd6df6b5fb67a516807c0b08e11bde52dc8cfd6a69944e473e980f4486"

SKIP_APT=0
PLUGIN=1

usage() {
  cat <<'USAGE'
Usage: install.sh [--skip-apt] [--no-plugin]

  (default)      upstream's pinned binary → ~/.local, plus the bar widget
  --skip-apt     do not apt-get install deps
  --no-plugin    do not install the bar widget
  --from-source  accepted for the community-apps helper; there is no source build
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --skip-apt) SKIP_APT=1 ;;
    --no-plugin) PLUGIN=0 ;;
    --from-source) echo "note: Omamail has no source build here; installing upstream's binary" ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "unknown option: $arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if (( EUID == 0 )); then
  echo "refuse to install as root — run as your login user" >&2
  exit 1
fi

case "$(uname -m)" in
  x86_64) arch=x86_64; sha=$SHA256_x86_64 ;;
  aarch64) arch=aarch64; sha=$SHA256_aarch64 ;;
  *) echo "error: Omamail publishes x86_64 and aarch64 binaries only" >&2; exit 1 ;;
esac

glibc=$(getconf GNU_LIBC_VERSION | awk '{ print $2 }')
if [[ $(printf '%s\n' 2.39 "$glibc" | sort -V | head -n1) != "2.39" ]]; then
  echo "error: Omamail needs glibc 2.39 or newer (found $glibc)" >&2
  exit 1
fi

# shellcheck source=../lib/prebuilt.sh
source "$ROOT/../lib/prebuilt.sh"
app_deps_read

if (( ! SKIP_APT )); then
  if command -v apt-get >/dev/null; then
    echo ">> apt packages: ${apt_runtime[*]}"
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${apt_runtime[@]}"
  else
    echo "apt-get not found; install runtime deps yourself (see omaxian.deps.json)" >&2
  fi
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

# Omamail updates itself, so an installed copy can be newer than the pin.
installed=""
if [[ -f $APP_HOME/nsh/app.json ]]; then
  installed=$(jq -r '.version // empty' "$APP_HOME/nsh/app.json")
fi

if [[ -n $installed && $installed != "$VERSION" &&
  $(printf '%s\n' "$VERSION" "$installed" | sort -V | tail -n1) == "$installed" ]]; then
  echo ">> Omamail $installed is installed (newer than the pinned $VERSION); keeping it"
else
  asset="omamail-$VERSION-linux-$arch.tar.gz"
  echo ">> downloading $asset"
  curl --proto '=https' --tlsv1.2 -fsSL -o "$work/$asset" \
    "https://github.com/huacnlee/omamail/releases/download/v$VERSION/$asset"
  echo "$sha  $work/$asset" | sha256sum -c --quiet -
  echo ">> sha256 ok"
  tar -xzf "$work/$asset" --no-same-owner -C "$work"
  [[ -x $work/Omamail/Omamail ]] || { echo "error: tarball has no Omamail/Omamail" >&2; exit 1; }

  # Replace the app directory as a unit.
  mkdir -p "$(dirname "$APP_HOME")"
  rm -rf -- "$APP_HOME.new"
  mv "$work/Omamail" "$APP_HOME.new"
  rm -rf -- "$APP_HOME"
  mv "$APP_HOME.new" "$APP_HOME"
fi

mkdir -p "$BIN_DIR" "$APPS_DIR"
ln -sfn "$APP_HOME/Omamail" "$BIN_DIR/omamail-app"
sed -e "s|^Exec=.*|Exec=\"$APP_HOME/Omamail\" %u|" \
  -e "s|^Icon=.*|Icon=$APP_HOME/$DESKTOP_ID.png|" \
  -e '/^TryExec=/d' \
  "$APP_HOME/$DESKTOP_ID.desktop" > "$work/app.desktop"
install -m644 "$work/app.desktop" "$APPS_DIR/$DESKTOP_ID.desktop"

# The 0.12 plugin port registered omamail.desktop for mailto: and could bind
# Mod4+Shift+e to its panel. Neither target exists any more.
old_entry="$APPS_DIR/omamail.desktop"
if [[ -f $old_entry ]] && grep -q 'omarchy/plugins/omamail/' "$old_entry"; then
  was_default=$(xdg-mime query default x-scheme-handler/mailto 2>/dev/null || true)
  rm -f -- "$old_entry"
  if [[ $was_default == "omamail.desktop" ]]; then
    cat > "$APPS_DIR/$DESKTOP_ID.mailto.desktop" <<ENTRY
[Desktop Entry]
Type=Application
Name=Omamail
Exec="$APP_HOME/Omamail" %u
Icon=$APP_HOME/$DESKTOP_ID.png
Terminal=false
NoDisplay=true
MimeType=x-scheme-handler/mailto;
ENTRY
    xdg-mime default "$DESKTOP_ID.mailto.desktop" x-scheme-handler/mailto
    echo ">> mailto: links now open the Omamail app"
  fi
fi

if [[ -f $I3_BINDS ]] && grep -q 'shell summon omamail' "$I3_BINDS"; then
  sed -i \
    -e "s|^\(bindsym Mod4+Shift+e \).*|\1exec --no-startup-id \"$BIN_DIR/omamail-app\"|" \
    -e "s|^\(bindsym Mod4+Shift+Mod1+e \).*|\1exec --no-startup-id \"$BIN_DIR/omamail-app\" mailto:|" \
    "$I3_BINDS"
  echo ">> updated $I3_BINDS (reload i3: i3-msg reload)"
fi

if command -v update-desktop-database >/dev/null; then
  update-desktop-database "$APPS_DIR" || true
fi

if (( PLUGIN )); then
  if [[ -e $PLUGIN_DIR/.git ]]; then
    echo "note: $PLUGIN_DIR is a git checkout; left unchanged" >&2
  else
    mkdir -p "$PLUGIN_DIR.new"
    install -m644 "$ROOT/plugin/manifest.json" "$ROOT/plugin/BarWidget.qml" "$PLUGIN_DIR.new/"
    install -m755 "$ROOT/plugin/omamail-app.sh" "$PLUGIN_DIR.new/"
    rm -rf -- "$PLUGIN_DIR"
    mv "$PLUGIN_DIR.new" "$PLUGIN_DIR"
    if command -v omarchy-shell >/dev/null; then
      omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
    fi
  fi
fi

cat <<DONE

Installed:
  app      $APP_HOME
  command  $BIN_DIR/omamail-app
  desktop  $APPS_DIR/$DESKTOP_ID.desktop
$( (( PLUGIN )) && echo "  plugin   $PLUGIN_DIR (enable it in Settings → Bar)" )

Open Omamail from the launcher, the bar widget, or: omamail-app
DONE
