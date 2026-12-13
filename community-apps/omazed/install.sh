#!/bin/bash
# Omaxian / Debian install for Omazed (Zed theme synced to the Omarchy theme).
# Run from this directory, or: community-apps/omazed/install.sh
#
#   ./install.sh              # scripts → ~/.local/bin, then `omazed setup`
#   ./install.sh --skip-apt   # do not apt-get install deps
#   ./install.sh --no-setup   # copy the scripts only; run `omazed setup` later
#
# Omazed is plain bash: there is nothing to build or download. It needs
# Omaxian's `omarchy-hook` (run by omarchy-theme-set) to follow theme switches.
# To bump: re-vendor the upstream files, keep the patches listed in README.md,
# and update .omaxian-upstream-commit and .omaxian-upstream-version.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
BIN_DIR="$PREFIX/bin"
: "${OMARCHY_PATH:=$HOME/.local/share/omarchy}"

# Upstream's layout: everything next to `omazed` in ~/.local/bin, where omazed
# and uninstall.sh look for them.
FILES=(omazed omazed-generator.sh omazed-font.sh omazed-theme.tpl)

SKIP_APT=0
SETUP=1

usage() {
  cat <<'USAGE'
Usage: install.sh [--skip-apt] [--no-setup]

  (default)      scripts → ~/.local/bin, then `omazed setup`
  --skip-apt     do not apt-get install deps
  --no-setup     do not run `omazed setup` (hooks + first sync)
  --from-source  accepted for the community-apps helper; it is always "from source"
USAGE
}

for arg in "$@"; do
  case "$arg" in
    --skip-apt) SKIP_APT=1 ;;
    --no-setup) SETUP=0 ;;
    --from-source) ;;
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

# shellcheck source=../lib/prebuilt.sh
source "$ROOT/../lib/prebuilt.sh"
app_deps_read

if (( ! SKIP_APT )) && (( ${#apt_runtime[@]} )); then
  if command -v apt-get >/dev/null; then
    echo ">> apt packages: ${apt_runtime[*]}"
    sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${apt_runtime[@]}"
  else
    echo "apt-get not found; install runtime deps yourself (see omaxian.deps.json)" >&2
  fi
fi

echo ">> installing omazed $(<"$ROOT/.omaxian-upstream-version") → $BIN_DIR"
mkdir -p "$BIN_DIR"
for f in "${FILES[@]}"; do
  install -m 0644 "$ROOT/$f" "$BIN_DIR/$f"
done
chmod 0755 "$BIN_DIR/omazed" "$BIN_DIR/omazed-generator.sh" "$BIN_DIR/omazed-font.sh"

# The hooks omazed writes call `omazed` and theme-set runs them from the X
# session, whose PATH (~/.xsessionrc) has ~/.local/bin but only when PREFIX is
# the default.
if [[ $BIN_DIR != "$HOME/.local/bin" ]]; then
  echo "warning: $BIN_DIR is not on the session PATH; theme-set hooks call bare \`omazed\`" >&2
fi

if ! PATH="$OMARCHY_PATH/bin:$PATH" command -v omarchy-hook >/dev/null; then
  echo "warning: omarchy-hook not found in $OMARCHY_PATH/bin — run ./scripts/deploy.sh;" >&2
  echo "         until then Zed only updates when you run \`omazed sync\`" >&2
fi

if ! command -v zed >/dev/null && ! command -v zeditor >/dev/null; then
  echo "note: Zed is not installed. The theme is written to ~/.config/zed and is" >&2
  echo "      picked up once you install it (see community-apps/omazed/README.md)." >&2
fi

if (( SETUP )); then
  # Sets Zed's theme to Omazed only on the first setup (~/.local/share/omazed/
  # initialized); after that the user's Zed theme choice is left alone.
  PATH="$BIN_DIR:$OMARCHY_PATH/bin:$PATH" "$BIN_DIR/omazed" setup
else
  echo ">> skipped setup; run: omazed setup"
fi
