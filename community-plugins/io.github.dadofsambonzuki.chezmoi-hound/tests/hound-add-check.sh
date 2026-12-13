#!/bin/sh
# Omaxian: chezmoi-hound-act commit must never add a folder's contents.
#
# Runs the real chezmoi against a throwaway $HOME and source. A managed folder
# drifts in mode while holding a file nobody manages; the commit must leave that
# file out of the source, for a mode chezmoi can record and for one it cannot.
set -u

ACT=${ACT:-$(dirname "$0")/../bin/chezmoi-hound-act}
WORK=$(mktemp -d "${TMPDIR:-/tmp}/hound-add-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT INT TERM
HOME=$WORK/home
XDG_CONFIG_HOME=$HOME/.config
XDG_RUNTIME_DIR=$WORK
GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export HOME XDG_CONFIG_HOME XDG_RUNTIME_DIR
export GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL
SRC=$WORK/src

pass=0
fail=0
ok() { printf 'ok   %s\n' "$1"; pass=$((pass + 1)); }
no() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }

umask 022
for mode in 700 770; do
    rm -rf "$HOME" "$SRC"
    mkdir -p "$XDG_CONFIG_HOME" "$HOME/dir"
    git init -q "$SRC" || exit 1
    echo kept >"$HOME/dir/managed"
    chezmoi --source "$SRC" add "$HOME/dir" || exit 1
    git -C "$SRC" add -A && git -C "$SRC" commit -qm init || exit 1
    echo private >"$HOME/dir/unmanaged"
    chmod "$mode" "$HOME/dir"

    out=$(sh "$ACT" commit --source "$SRC" --message test 2>&1)
    echo "$out" | sed 's/^/     /'
    if [ -z "$(find "$SRC" -name '*unmanaged*')" ]; then
        ok "mode $mode: the unmanaged file stays out of the source"
    else
        no "mode $mode: the unmanaged file stays out of the source"
    fi
done
case "$out" in
    *'could not capture the folder itself'*) ok "an unrecordable mode is reported, not claimed as captured" ;;
    *) no "an unrecordable mode is reported, not claimed as captured" ;;
esac

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
