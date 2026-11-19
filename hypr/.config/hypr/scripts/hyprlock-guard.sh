#!/usr/bin/env bash
# Skip idle locks while HyprCaffeine is keeping the session awake.
# Usage: hyprlock-guard.sh [lock|sleep]
set -uo pipefail

state_file="${HOME}/.cache/hyprcaffeine/state.json"

caffeine_active() {
	[[ -r "${state_file}" ]] || return 1

	local status duration activated_at now
	status="$(sed -n 's/.*"status"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${state_file}")"
	duration="$(sed -n 's/.*"duration"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' "${state_file}")"
	duration="${duration:-0}"

	if [[ "${status}" == "active" ]]; then
		# duration 0 means infinite
		if (( duration == 0 )); then
			return 0
		fi
		activated_at="$(sed -n 's/.*"activated_at"[[:space:]]*:[[:space:]]*"\([0-9]*\)".*/\1/p' "${state_file}")"
		now="$(date +%s)"
		if [[ -n "${activated_at}" ]] && (( now < activated_at + duration )); then
			return 0
		fi
	fi

	# "Keep display on" and "Block lid" are independent caffeine features.
	grep -Eq '"(monitor|lid)"[[:space:]]*:[[:space:]]*true' "${state_file}"
}

if caffeine_active; then
	exit 0
fi

case "${1:-lock}" in
	lock)  pidof hyprlock >/dev/null 2>&1 || exec hyprlock ;;
	sleep) exec loginctl lock-session ;;
esac
