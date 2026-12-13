#!/bin/bash
# Omaxian / Debian install for Folio (Qt Quick file manager).
# Run from this directory, or: community-apps/folio/install.sh
#
#   ./install.sh                 # pinned pre-built binary when available
#   ./install.sh --from-source   # always compile
#   ./install.sh --skip-apt
#
# Upstream builds with CMake only (Qt6 + GIO). There is no Arch makepkg script here.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
BIN_DIR="$PREFIX/bin"
APP_DIR="$PREFIX/share/applications"
ICON_DIR="$PREFIX/share/icons/hicolor/scalable/apps"
PLUGIN_DIR="$PREFIX/share/folio/plugins"
PORTAL_DIR="$PREFIX/share/xdg-desktop-portal/portals"
DBUS_DIR="$PREFIX/share/dbus-1/services"
NAME="folio"

SKIP_APT=0
FROM_SOURCE=0

usage() {
  cat <<'EOF'
Usage: install.sh [--from-source] [--skip-apt]

  (default)      pinned pre-built binary (runtime apt only) → ~/.local;
                 falls back to apt build deps + cmake build
  --from-source  always apt build deps + cmake build
  --skip-apt     do not apt-get install deps
EOF
  exit 0
}

for arg in "$@"; do
  case "$arg" in
    --skip-apt) SKIP_APT=1 ;;
    --from-source) FROM_SOURCE=1 ;;
    -h|--help) usage ;;
    *)
      echo "unknown option: $arg" >&2
      usage
      ;;
  esac
done

if (( $(id -u) == 0 )); then
  echo "refuse to install as root — run as your login user" >&2
  exit 1
fi

# Package lists live in omaxian.deps.json (the TUI reads the same file).
# shellcheck source=../lib/prebuilt.sh
source "$ROOT/../lib/prebuilt.sh"
app_deps_read

# apt's qt6-*-dev must match the Qt already on the system. A stock Excalibur
# box has 6.8 for both. A newer libqt6core with an older qt6-base-dev candidate
# would downgrade the desktop Qt.
refuse_qt_downgrade() {
  local installed candidate inst_mm cand_mm
  installed=$(dpkg-query -W -f '${Version}' libqt6core6t64 2>/dev/null || true)
  [[ -z $installed ]] && return 0
  candidate=$(apt-cache policy qt6-base-dev 2>/dev/null | awk '/Candidate:/ && !seen {print $2; seen=1}')
  [[ -z $candidate || $candidate == "(none)" ]] && return 0
  inst_mm=${installed%%+*}
  inst_mm=${inst_mm%.*}
  cand_mm=${candidate%%+*}
  cand_mm=${cand_mm%.*}
  if [[ $inst_mm != "$cand_mm" ]]; then
    echo "Installed Qt is $installed but apt's qt6-base-dev candidate is $candidate." >&2
    echo "Refusing to apt-install Qt packages: that would mix or downgrade the desktop Qt." >&2
    echo "Install matching Qt headers yourself (or use ~/.local/opt/omaxian-qt6-<mm>/) and re-run with --skip-apt." >&2
    exit 1
  fi
}

# Qt headers/libs built for the Qt already on this machine, kept out of apt so
# the desktop libraries are not downgraded. Same layout Monologue/Signed use:
# ~/.local/opt/omaxian-qt6-<major.minor>/usr
local_qt_prefix=""

find_local_qt_prefix() {
  local dir prefix
  shopt -s nullglob
  for dir in "$HOME"/.local/opt/omaxian-qt6-*/usr; do
    [[ -x $dir/bin/qmake6 || -f $dir/lib/x86_64-linux-gnu/cmake/Qt6/Qt6Config.cmake ]] || continue
    local_qt_prefix=$dir
  done
  shopt -u nullglob
  local installed inst_mm
  installed=$(dpkg-query -W -f '${Version}' libqt6core6t64 2>/dev/null || true)
  [[ -z $installed ]] && return 0
  inst_mm=${installed%%+*}
  inst_mm=${inst_mm%.*}
  prefix="$HOME/.local/opt/omaxian-qt6-${inst_mm}/usr"
  if [[ -x $prefix/bin/qmake6 || -f $prefix/lib/x86_64-linux-gnu/cmake/Qt6/Qt6Config.cmake ]]; then
    local_qt_prefix=$prefix
  fi
}

use_local_qt_if_present() {
  find_local_qt_prefix
  [[ -n $local_qt_prefix ]] || return 0
  if [[ -f $local_qt_prefix/lib/x86_64-linux-gnu/cmake/Qt6/Qt6Config.cmake ]]; then
    CMAKE_PREFIX_PATH="${local_qt_prefix}${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
    export CMAKE_PREFIX_PATH
  fi
  PATH="$local_qt_prefix/bin${PATH:+:$PATH}"
  export PATH
  echo ">> local Qt prefix $local_qt_prefix"
}

# Keep a package only when apt's candidate major.minor matches libqt6core
# (or there is no libqt6core yet). Avoids pulling Excalibur 6.8 QML onto a
# newer desktop Qt.
qt_pkg_matches_installed() {
  local pkg=$1 installed candidate inst_mm cand_mm
  installed=$(dpkg-query -W -f '${Version}' libqt6core6t64 2>/dev/null || true)
  [[ -z $installed ]] && return 0
  candidate=$(apt-cache policy "$pkg" 2>/dev/null | awk '/Candidate:/ && !seen {print $2; seen=1}')
  [[ -z $candidate || $candidate == "(none)" ]] && return 1
  inst_mm=${installed%%+*}
  inst_mm=${inst_mm%.*}
  cand_mm=${candidate%%+*}
  cand_mm=${cand_mm%.*}
  [[ $inst_mm == "$cand_mm" ]]
}

install_apt() {
  (( SKIP_APT )) && return 0
  if ! command -v apt-get >/dev/null; then
    echo "apt-get not found; install deps yourself (see omaxian.deps.json)" >&2
    return 0
  fi
  local packages=() pkg
  if [[ -n $local_qt_prefix ]]; then
    # Build against the local tree. Still pull matching runtime Qt packages
    # from apt when their candidate matches libqt6core. Never apt-install a
    # newer qt6-*-plugins candidate — that would try to upgrade the desktop Qt.
    for pkg in "${apt_runtime[@]}"; do
      case "$pkg" in
        xdg-*|gvfs*|udisks2|libarchive-tools|poppler-utils|ffmpegthumbnailer)
          packages+=("$pkg")
          ;;
        qml6-*|libqt6*|qt6-*)
          if qt_pkg_matches_installed "$pkg"; then
            packages+=("$pkg")
          else
            echo ">> skip $pkg (apt candidate does not match libqt6core)"
          fi
          ;;
        *)
          packages+=("$pkg")
          ;;
      esac
    done
    for pkg in "${apt_build[@]}"; do
      case "$pkg" in
        qmake6|qt6-*|libqt6*|qml6-*) ;;
        *) packages+=("$pkg") ;;
      esac
    done
    echo ">> matching Qt headers under $local_qt_prefix; skipping apt Qt -dev packages"
  else
    (( ${#apt_build[@]} == 0 )) || refuse_qt_downgrade
    packages=("${apt_runtime[@]}" "${apt_build[@]}")
  fi
  if (( ${#packages[@]} == 0 )); then
    return 0
  fi
  echo ">> apt packages: ${packages[*]}"
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${packages[@]}"
}

qt_build_ready() {
  local qt_lib
  qt_lib=$(dpkg-query -W -f '${Version}' libqt6core6t64 2>/dev/null || true)
  if [[ -n $local_qt_prefix ]]; then
    local qmake_bin=""
    [[ -x $local_qt_prefix/bin/qmake6 ]] && qmake_bin=$local_qt_prefix/bin/qmake6
    if [[ -n $qmake_bin ]]; then
      echo ">> qmake6 $($qmake_bin -query QT_VERSION) ($qmake_bin); libqt6core $qt_lib"
      return 0
    fi
    echo ">> local Qt $local_qt_prefix (libqt6core $qt_lib); cmake will probe"
    return 0
  fi
  if [[ -f /usr/lib/x86_64-linux-gnu/cmake/Qt6/Qt6Config.cmake ]]; then
    echo ">> cmake $(cmake --version | head -1 | awk '{print $3}'); system Qt $qt_lib"
    return 0
  fi
  if command -v qmake6 >/dev/null; then
    echo ">> qmake6 $(qmake6 -query QT_VERSION); libqt6core $qt_lib"
    return 0
  fi
  echo "No Qt6 build tools found. Install qt6-base-dev + qt6-declarative-dev, or a matching ~/.local/opt/omaxian-qt6-<mm>/." >&2
  exit 1
}

# Main.qml imports QtCore; tiles use Effects/Shapes. Preview Loader pulls
# Multimedia / Pdf when those modules exist.
needs_qml_wrapper() {
  local sys=/usr/lib/x86_64-linux-gnu/qt6/qml
  local local_qml=$HOME/.local/lib/qt6/qml
  [[ -d $local_qml ]] || return 1
  if [[ ! -d $sys/QtCore && -d $local_qml/QtCore ]]; then
    return 0
  fi
  if [[ ! -d $sys/QtQuick/Effects && -d $local_qml/QtQuick/Effects ]]; then
    return 0
  fi
  if [[ ! -d $sys/QtMultimedia && -d $local_qml/QtMultimedia ]]; then
    return 0
  fi
  if [[ ! -d $sys/QtQuick/Pdf && -d $local_qml/QtQuick/Pdf ]]; then
    return 0
  fi
  return 1
}

install_plugins() {
  mkdir -p "$PLUGIN_DIR"
  # Replace the stock set so an older deploy does not leave stale plugin files.
  rm -rf "$PLUGIN_DIR/dropbox" "$PLUGIN_DIR/localsend" "$PLUGIN_DIR/tailscale" "$PLUGIN_DIR/transcode"
  cp -a "$ROOT/plugins/." "$PLUGIN_DIR/"
  # Plugin helpers are executed; keep execute bits from the tree.
  find "$PLUGIN_DIR" -type f \( -name 'status' -o -name 'link' -o -name 'filestatus' -o -name 'machines' -o -name 'send' \) -exec chmod 0755 {} +
  # Folio only loads plugins that are not group/world-writable (trusted()).
  chmod -R go-w "$PLUGIN_DIR"
  echo ">> plugins $PLUGIN_DIR"
}

install_files() {
  mkdir -p "$BIN_DIR" "$APP_DIR" "$ICON_DIR" "$PORTAL_DIR" "$DBUS_DIR"
  install_plugins
  if needs_qml_wrapper; then
    mkdir -p "$PREFIX/libexec"
    install -m 0755 "$BUILT_BIN" "$PREFIX/libexec/$NAME"
    local lib_extra="$HOME/.local/lib"
    local qml_extra="$lib_extra/qt6/qml"
    local plugin_extra="$lib_extra/qt6/plugins"
    cat > "$BIN_DIR/$NAME" <<EOF
#!/bin/bash
export FOLIO_PLUGINS_PATH="$PLUGIN_DIR"
export LD_LIBRARY_PATH="\${LD_LIBRARY_PATH:+\$LD_LIBRARY_PATH:}$lib_extra"
export QML_IMPORT_PATH="\${QML_IMPORT_PATH:+\$QML_IMPORT_PATH:}$qml_extra"
export QT_PLUGIN_PATH="\${QT_PLUGIN_PATH:+\$QT_PLUGIN_PATH:}$plugin_extra"
exec "$PREFIX/libexec/$NAME" "\$@"
EOF
    chmod 0755 "$BIN_DIR/$NAME"
    echo ">> wrapper $BIN_DIR/$NAME (QML from $qml_extra)"
  else
    install -m 0755 "$BUILT_BIN" "$BIN_DIR/$NAME"
    if [[ ! -d /usr/lib/x86_64-linux-gnu/qt6/qml/QtCore ]]; then
      echo "warning: qml6-module-qtcore is not installed; Folio will exit on start" >&2
      echo "  install a package matching libqt6core, or place QtCore under ~/.local/lib/qt6/qml/" >&2
    fi
  fi
  # Desktop / icon / chooser come from upstream share/ (pkgbuild/ mirrors the pair).
  install -m 0644 "$ROOT/share/$NAME.svg" "$ICON_DIR/$NAME.svg"
  sed -e "s|^Exec=$NAME|Exec=$BIN_DIR/$NAME|" \
    "$ROOT/share/$NAME.desktop" > "$APP_DIR/$NAME.desktop"
  chmod 0644 "$APP_DIR/$NAME.desktop"
  sed -e "s|^Exec=$NAME|Exec=$BIN_DIR/$NAME|" \
    "$ROOT/share/folio-chooser.desktop" > "$APP_DIR/folio-chooser.desktop"
  chmod 0644 "$APP_DIR/folio-chooser.desktop"
  # xdg-desktop-portal FileChooser (optional; enable in portals.conf — see README).
  install -m 0644 "$ROOT/share/folio.portal" "$PORTAL_DIR/folio.portal"
  sed -e "s|^Exec=/usr/bin/folio|Exec=$BIN_DIR/$NAME|" \
    "$ROOT/share/org.freedesktop.impl.portal.desktop.folio.service" \
    > "$DBUS_DIR/org.freedesktop.impl.portal.desktop.folio.service"
  chmod 0644 "$DBUS_DIR/org.freedesktop.impl.portal.desktop.folio.service"
  if command -v update-desktop-database >/dev/null; then
    update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null; then
    gtk-update-icon-cache -q -t -f "$PREFIX/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  if [[ :$PATH: != *":$BIN_DIR:"* ]]; then
    echo "note: $BIN_DIR is not on PATH; the desktop entry uses the full path"
  fi
}

use_local_qt_if_present
BUILT_BIN="$ROOT/build/folio"
if prebuilt_fetch folio; then
  # Runtime packages only: the binary is already built.
  apt_build=()
  install_apt
  BUILT_BIN=$PREBUILT_BIN
else
  install_apt
  qt_build_ready
  echo ">> bin/build"
  "$ROOT/bin/build"
fi
install_files

cat <<EOF

Installed:
  binary   $BIN_DIR/$NAME
  desktop  $APP_DIR/$NAME.desktop
  chooser  $APP_DIR/folio-chooser.desktop
  portal   $PORTAL_DIR/folio.portal
  dbus     $DBUS_DIR/org.freedesktop.impl.portal.desktop.folio.service
  icon     $ICON_DIR/$NAME.svg
  plugins  $PLUGIN_DIR

Open Folio from the launcher, or:
  $BIN_DIR/folio
  $BIN_DIR/folio ~/Downloads

Default folder handler (optional):
  xdg-mime default folio.desktop inode/directory

Open/Save dialogs (optional): set FileChooser=folio in
  ~/.config/xdg-desktop-portal/portals.conf
then restart xdg-desktop-portal (see README).

EOF
