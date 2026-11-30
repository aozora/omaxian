#!/bin/bash
# omaxian-plugins.sh — TUI to add or remove shell plugins on an installed
# Omaxian desktop. Every choice is opt-in: nothing new is preselected, and
# nothing changes until you confirm.
#
#   ./omaxian-plugins.sh
#   ./omaxian-plugins.sh --help
#
# Install: community-plugins/ ports, with installed ones shown checked. Newly
# checked ones go through scripts/install-community-plugins.sh (with apt deps
# from omaxian.deps.json); unchecking removes nothing.
# Remove: any plugin in ~/.config/omarchy/plugins/, through
# omarchy-plugin-remove. Needs the running desktop; apt packages are kept.
# Output of each action is saved to ~/.cache/omaxian/plugins-<timestamp>.log.

# Box sizes come from $(fit H W) and are split on purpose ("rows cols").
# shellcheck disable=SC2046

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_HELPER="$REPO_DIR/scripts/install-community-plugins.sh"
PLUGINS_DST="$HOME/.config/omarchy/plugins"
# shellcheck source=scripts/lib/ui.sh
source "$REPO_DIR/scripts/lib/ui.sh"
# shellcheck source=scripts/lib/tui.sh
source "$REPO_DIR/scripts/lib/tui.sh"

OMAXIAN_VERSION="unknown"
if [[ -f $REPO_DIR/version ]]; then
	OMAXIAN_VERSION=$(tr -d '[:space:]' <"$REPO_DIR/version")
fi
TUI_BACKTITLE="Omaxian plugins  ${OMAXIAN_VERSION}"

# The omarchy-* commands may be off PATH outside the X session.
export OMARCHY_PATH="${OMARCHY_PATH:-$HOME/.local/share/omarchy}"
export PATH="$OMARCHY_PATH/bin:$PATH"

LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/omaxian"
LOG_FILE="$LOG_DIR/plugins-$(date +%Y%m%d-%H%M%S).log"

case "${1:-}" in
	"") ;;
	-h|--help)
		awk 'NR == 1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
		exit 0
		;;
	*)
		omaxian_err "unknown option: $1 (see --help)"
		exit 2
		;;
esac

if (( $(id -u) == 0 )); then
	omaxian_err "run as your login user, not root:  ./omaxian-plugins.sh"
	exit 1
fi
if [[ ! -t 0 || ! -t 1 ]]; then
	omaxian_err "needs a terminal; for scripts use scripts/install-community-plugins.sh"
	exit 1
fi
for tool in whiptail jq rsync; do
	if ! command -v "$tool" >/dev/null 2>&1; then
		omaxian_err "missing $tool — sudo apt install $tool"
		exit 1
	fi
done
if [[ ! -x $OMARCHY_PATH/bin/omarchy-plugin-validate ]]; then
	omaxian_err "Omaxian is not installed for this user — run ./omaxian-install.sh first"
	exit 1
fi

plugin_installed() {
	[[ -e $PLUGINS_DST/$1 || -L $PLUGINS_DST/$1 ]]
}

# Number of repo ports that are not installed.
count_available() {
	local dir id n=0
	while IFS=$'\t' read -r dir id _; do
		[[ -n $dir ]] || continue
		plugin_installed "$id" || n=$(( n + 1 ))
	done < <("$PLUGIN_HELPER" --list)
	echo "$n"
}

# Print "id<TAB>name" for installed plugins. Hidden entries are removal backups.
list_installed() {
	local path id name
	for path in "$PLUGINS_DST"/*; do
		[[ -d $path || -L $path ]] || continue
		id=${path##*/}
		name=$(jq -r '.name // empty' "$path/manifest.json" 2>/dev/null) || name=""
		printf '%s\t%s\n' "$id" "${name:-$id}"
	done
}

# Run a command on the plain terminal (so apt and sudo can prompt), keeping a copy.
run_logged() {
	local ec=0
	mkdir -p "$LOG_DIR"
	printf '\n== %s  (%s)\n' "$*" "$(date -Is)" >>"$LOG_FILE"
	"$@" 2>&1 | tee -a "$LOG_FILE" || ec=$?
	return "$ec"
}

pause() {
	echo
	echo "   log: $LOG_FILE"
	read -r -p "   Press Enter to return to the menu… " _ || true
}

# --- install ----------------------------------------------------------------
install_flow() {
	local list args=() dir id name tag selected tok label state unchecked
	local -A tag_to_dir=() dir_to_id=() dir_to_name=() was_installed=()
	SELECTED_PLUGIN_DIRS=()
	SELECTED_PLUGIN_NAMES=()

	list=$("$PLUGIN_HELPER" --list) || true
	if [[ -z $list ]]; then
		wt --title "Install plugins" --msgbox "No community plugins found under community-plugins/." $(fit 8 60)
		return 0
	fi
	while IFS=$'\t' read -r dir id name; do
		tag=$(plugin_checklist_tag "$dir")
		if [[ -n ${tag_to_dir[$tag]:-} ]]; then
			tag=$dir
		fi
		tag_to_dir[$tag]=$dir
		dir_to_id[$dir]=$id
		dir_to_name[$dir]=$(plugin_checklist_label "$dir" "$name")
		label=${dir_to_name[$dir]}
		state=OFF
		if plugin_installed "$id"; then
			was_installed[$dir]=1
			label+=" (installed)"
			state=ON
		fi
		args+=("$tag" "$label" "$state")
	done <<<"$list"

	selected=$(checklist "Install plugins" \
		"Check plugins to add; checked ones are installed. Unchecking removes nothing. One speaker calibrator at most." \
		"${args[@]}") || return 0
	# Only newly checked plugins are installed.
	unchecked=${#was_installed[@]}
	while IFS= read -r tok; do
		[[ -n $tok ]] || continue
		dir=${tag_to_dir[$tok]}
		if [[ -n ${was_installed[$dir]:-} ]]; then
			unchecked=$(( unchecked - 1 ))
			continue
		fi
		SELECTED_PLUGIN_DIRS+=("$dir")
		SELECTED_PLUGIN_NAMES+=("${dir_to_name[$dir]}")
	done <<<"$selected"
	if (( unchecked > 0 )); then
		wt --title "Install plugins" --msgbox \
			"Unchecking does not remove a plugin.\n\nUse \"Remove plugins\" in the main menu." $(fit 10 60)
	fi
	if (( ${#SELECTED_PLUGIN_DIRS[@]} == 0 )); then
		return 0
	fi

	# One audio stack only, counting a calibrator that is already installed.
	local picked=0 present=0
	for dir in omaxian-speaker-pulseaudio-calibrator omaxian-speaker-pipewire-calibrator; do
		if [[ " ${SELECTED_PLUGIN_DIRS[*]} " == *" $dir "* ]]; then
			picked=$(( picked + 1 ))
		elif plugin_installed "$(jq -r '.id' "$REPO_DIR/community-plugins/$dir/manifest.json")"; then
			present=$(( present + 1 ))
		fi
	done
	if (( picked > 0 && picked + present > 1 )); then
		wt --title "Speaker calibrator" --msgbox \
			"The PulseAudio and PipeWire calibrators are mutually exclusive.\n\nSelect only one, and remove the other first if it is installed." \
			$(fit 11 70)
		return 0
	fi

	confirm_plugin_deps || return 0

	clear
	run_logged "$PLUGIN_HELPER" "${SELECTED_PLUGIN_DIRS[@]}" || omaxian_err "the plugin installer reported an error"

	# The helper skips a plugin that fails validation and still exits 0.
	local failed=()
	for dir in "${SELECTED_PLUGIN_DIRS[@]}"; do
		plugin_installed "${dir_to_id[$dir]}" || failed+=("$dir")
	done
	if (( ${#failed[@]} > 0 )); then
		omaxian_err "not installed: ${failed[*]}"
	fi
	pause
}

# --- remove -----------------------------------------------------------------
remove_flow() {
	local list="$1" args=() id name tag selected tok msg
	local -A tag_to_id=() id_to_name=()
	local ids=()

	if [[ -z $list ]]; then
		wt --title "Remove plugins" --msgbox "No plugins are installed." $(fit 8 50)
		return 0
	fi
	if [[ $(omarchy-shell shell ping 2>/dev/null || true) != ok ]]; then
		wt --title "Remove plugins" --msgbox \
			"omarchy-shell is not responding.\n\nRemoval has to unload the plugin from the running shell. Run this from a terminal inside the Omaxian desktop." \
			$(fit 12 70)
		return 0
	fi
	while IFS=$'\t' read -r id name; do
		tag=$(plugin_checklist_tag "$id")
		if [[ -n ${tag_to_id[$tag]:-} ]]; then
			tag=$id
		fi
		tag_to_id[$tag]=$id
		id_to_name[$id]=$(plugin_checklist_label "$id" "$name")
		args+=("$tag" "${id_to_name[$id]}" OFF)
	done <<<"$list"

	selected=$(checklist "Remove plugins" \
		"Space toggles, Enter continues." "${args[@]}") || return 0
	if [[ -z $selected ]]; then
		return 0
	fi

	msg="Remove these plugins?\n\n"
	while IFS= read -r tok; do
		id=${tag_to_id[$tok]}
		ids+=("$id")
		msg+="  • ${id_to_name[$id]}\n    "
		# Mirrors what omarchy-plugin-remove does with each kind of install.
		if [[ -L $PLUGINS_DST/$id ]]; then
			msg+="symlink: unlinked, its target is kept\n"
		elif [[ -d $PLUGINS_DST/$id/.git ]]; then
			msg+="git checkout: DELETED, including local changes\n"
		else
			msg+="folder: moved to a hidden backup\n"
		fi
	done <<<"$selected"
	msg+="\napt packages stay installed."

	# A scrolling box takes the keyboard focus away from the buttons, so scroll
	# only when the list (two lines per plugin) does not fit.
	local h w scroll=()
	read -r h w < <(fit $(( 2 * ${#ids[@]} + 10 )) 72)
	if (( h < 2 * ${#ids[@]} + 10 )); then
		scroll=(--scrolltext)
	fi
	wt --title "Confirm removal" --defaultno "${scroll[@]}" --yesno "$msg" "$h" "$w" || return 0

	clear
	for id in "${ids[@]}"; do
		run_logged omarchy-plugin-remove "$id" --yes || omaxian_err "could not remove $id"
	done
	pause
}

# --- main -------------------------------------------------------------------
last=install
while true; do
	installed=$(list_installed)
	n_available=$(count_available)
	n_installed=$(grep -c . <<<"$installed" || true)
	choice=$(wt --title "Plugins" --cancel-button "Quit" --default-item "$last" \
		--menu "What do you want to do?" $(fit 14 64) 3 \
		install "Install plugins ($n_available available)" \
		remove "Remove plugins ($n_installed installed)" \
		quit "Quit" \
		3>&1 1>&2 2>&3) || break
	case "$choice" in
		install) install_flow ;;
		remove)  remove_flow "$installed" ;;
		*)       break ;;
	esac
	last=$choice
done
