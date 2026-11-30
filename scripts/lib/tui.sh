# Shared whiptail helpers for the Omaxian TUIs.
# Sourced by omaxian-install.sh and omaxian-plugins.sh, which set REPO_DIR and
# TUI_BACKTITLE first.
# shellcheck shell=bash
# Box sizes come from $(fit H W) and are split on purpose ("rows cols").
# shellcheck disable=SC2046

wt() {
	whiptail --backtitle "$TUI_BACKTITLE" "$@"
}

# Print "rows cols" for the controlling terminal (fallback 24×80).
term_size() {
	local size
	size=$(stty size 2>/dev/null </dev/tty) || size=""
	if [[ ! $size =~ ^[0-9]+\ [0-9]+$ ]]; then
		size="${LINES:-24} ${COLUMNS:-80}"
	fi
	echo "$size"
}

# fit H W → "h w" clamped to the terminal, so an 80×25 console still fits.
fit() {
	local rows cols h=$1 w=$2
	read -r rows cols < <(term_size)
	if (( h > rows - 2 )); then h=$(( rows - 2 )); fi
	if (( w > cols - 2 )); then w=$(( cols - 2 )); fi
	echo "$h $w"
}

# --- whiptail checklist → selected tags (one per line) ------------------------
# checklist <title> <prompt> <tag> <label> <state> …
checklist() {
	local title="$1" prompt="$2" h w list_h
	shift 2
	read -r h w < <(fit 20 64)
	list_h=$(( h - 8 ))
	if (( list_h < 3 )); then list_h=3; fi
	wt --title "$title" --separate-output --checklist "$prompt" \
		"$h" "$w" "$list_h" "$@" 3>&1 1>&2 2>&3
}

# --- shared dependency confirmation -------------------------------------------
# confirm_deps <title> <tree> <filter fn> <apt heading> <footer> <dirs[]> <names[]>
# Unions packages from each selected dir's omaxian.deps.json, drops the ones
# already installed, and asks to continue. names[] is parallel to dirs[].
# <filter fn> is called with a dir and prints the jq filter for its packages.
confirm_deps() {
	local title="$1" tree="$2" filter_fn="$3" apt_heading="$4" footer="$5"
	local -n dirs_ref="$6" names_ref="$7"
	local pkgs=() manuals=() need=() deps pkg note i msg filter

	if (( ${#dirs_ref[@]} == 0 )); then
		return 0
	fi
	for i in "${!dirs_ref[@]}"; do
		deps="$REPO_DIR/$tree/${dirs_ref[$i]}/omaxian.deps.json"
		[[ -f $deps ]] || continue
		filter=$("$filter_fn" "${dirs_ref[$i]}")
		while IFS= read -r pkg; do
			[[ -n $pkg ]] && pkgs+=("$pkg")
		done < <(jq -r "$filter | .[]" "$deps")
		while IFS= read -r note; do
			[[ -n $note ]] && manuals+=("$note")
		done < <(jq -r '.manual // [] | .[]' "$deps")
	done

	if (( ${#pkgs[@]} > 0 )); then
		mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -u)
	fi
	for pkg in "${pkgs[@]+"${pkgs[@]}"}"; do
		if dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed'; then
			continue
		fi
		need+=("$pkg")
	done

	msg="Selected:\n"
	for i in "${!dirs_ref[@]}"; do
		msg+="  • ${names_ref[$i]:-${dirs_ref[$i]}}\n"
	done
	msg+="\n"
	if (( ${#need[@]} > 0 )); then
		msg+="$apt_heading\n"
		for pkg in "${need[@]}"; do
			msg+="  • $pkg\n"
		done
	else
		msg+="No extra apt packages needed.\n"
	fi
	if (( ${#manuals[@]} > 0 )); then
		mapfile -t manuals < <(printf '%s\n' "${manuals[@]}" | sort -u)
		msg+="\nManual follow-up:\n"
		for note in "${manuals[@]}"; do
			msg+="  • $note\n"
		done
	fi
	msg+="\n$footer"

	wt --title "$title" --scrolltext --yesno "$msg" $(fit 22 72)
}

# Short checklist tag (left column) — directory names like
# omaxian-speaker-pulseaudio-calibrator overflow a ~78-col whiptail box.
plugin_checklist_tag() {
	local dir="$1"
	case "$dir" in
		omaxian-speaker-pulseaudio-calibrator) echo "spk-pulse" ;;
		omaxian-speaker-pipewire-calibrator)   echo "spk-pipe" ;;
		omaxian-speaker-calibrator)            echo "spk-calib" ;;
		*.*) echo "${dir##*.}" ;;
		*)   echo "$dir" ;;
	esac
}

# Short friendly label (right column) — name only, not "Name (long.id)".
plugin_checklist_label() {
	local dir="$1" name="$2"
	case "$dir" in
		omaxian-speaker-pulseaudio-calibrator) echo "Speaker (Pulse)" ;;
		omaxian-speaker-pipewire-calibrator)   echo "Speaker (PipeWire)" ;;
		*) echo "$name" ;;
	esac
}

plugin_deps_filter() {
	echo '.apt // []'
}

confirm_plugin_deps() {
	confirm_deps "Plugin dependencies" community-plugins plugin_deps_filter \
		"apt packages (sudo):" "Continue?" \
		SELECTED_PLUGIN_DIRS SELECTED_PLUGIN_NAMES
}
