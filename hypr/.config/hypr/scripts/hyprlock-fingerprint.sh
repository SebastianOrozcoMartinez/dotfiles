#!/usr/bin/env bash
# Color-only fingerprint glyph for hyprlock.
# Called as: hyprlock-fingerprint.sh "$FPRINTPROMPT" "$FPRINTFAIL" \
#   "$color8" "$color2" "$color9"

prompt=${1:-}
fail=${2:-}
c_muted=${3:-#665d72}
c_accent=${4:-#687395}
c_fail=${5:-#c45b70}

hex() {
    case "$1" in
        \#*) printf '%s' "$1" ;;
        *) printf '#%02x%02x%02x' $(sed -E 's/^rgba\(([0-9]+),([0-9]+),([0-9]+).*/\1 \2 \3/' <<<"$1") ;;
    esac
}

muted=$(hex "$c_muted")
accent=$(hex "$c_accent")
failed=$(hex "$c_fail")

if [[ -n "$fail" ]]; then
    color=$failed
elif [[ "$prompt" == *[Ss]canning* ]]; then
    color=$accent
else
    color=$muted
fi

printf '<span foreground="%s">&#xf0237;</span>' "$color"
