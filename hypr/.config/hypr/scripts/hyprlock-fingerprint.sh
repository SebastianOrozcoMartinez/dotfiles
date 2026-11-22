#!/usr/bin/env bash
# Animated fingerprint glyph for hyprlock.
# Called as: hyprlock-fingerprint.sh "$FPRINTPROMPT" "$FPRINTFAIL" \
#   "$color8" "$color2" "$color3" "$color9"

prompt=${1:-}
fail=${2:-}
c_muted=${3:-#665d72}
c_accent=${4:-#687395}
c_success=${5:-#6a8fa2}
c_fail=${6:-#c45b70}

hex() {
    printf '#%02x%02x%02x' $(sed -E 's/^rgba\(([0-9]+),([0-9]+),([0-9]+).*/\1 \2 \3/' <<<"$1")
}

muted=$(hex "$c_muted")
accent=$(hex "$c_accent")
success=$(hex "$c_success")
failed=$(hex "$c_fail")

if [[ -n "$fail" ]]; then
    state=fail
elif [[ "$prompt" == *[Ss]canning* ]]; then
    state=scanning
else
    state=waiting
fi

frame=$(( $(date +%s%3N) / 110 % 12 ))

breathe=(32000 32500 33000 33500 34000 34500 35000 34500 34000 33500 33000 32500)
sweep=(-6000 -4000 -2000 0 2000 4000 6000 4000 2000 0 -2000 -4000)
scan_size=(34000 35000 36000 37000 38000 37000 36000 35000 34000 35000 36000 37000)
shakes=('' '&#160;' '&#160;&#160;' '&#160;' '' '&#160;' '&#160;&#160;' '&#160;' '' '&#160;' '&#160;&#160;' '&#160;')

case "$state" in
    fail)
        printf '%s<span foreground="%s" size="%s">&#xf0237;</span>' \
            "${shakes[$frame]}" "$failed" "${breathe[$frame]}"
        ;;
    scanning)
        printf '<span foreground="%s" size="%s" rise="%s">&#xf0237;</span>' \
            "$accent" "${scan_size[$frame]}" "${sweep[$frame]}"
        ;;
    *)
        printf '<span foreground="%s" size="%s">&#xf0237;</span>' \
            "$muted" "${breathe[$frame]}"
        ;;
esac
