#!/usr/bin/env bash
# Run one command with a temporary phone display on the verified Waydroid guest.
set -euo pipefail
case "${1:-}" in
    primary) height=2400 dpi=440 scale=1.0 ;;
    short) height=2100 dpi=480 scale=1.0 ;;
    large) height=2100 dpi=480 scale=1.5 ;;
    largest) height=2100 dpi=480 scale=2.0 ;;
    *) echo 'Usage: bash scripts/waydroid-phone.sh primary|short|large|largest COMMAND ...' >&2; exit 2 ;;
esac
shift
(( $# > 0 )) || exit 2
serial=$(waydroid-check)
device() { adb -s "$serial" shell "$@"; }
display() {
    device wm size
    device wm density
    device settings get system font_scale
}
original=$(display)
if [[ ! "$original" =~ ^Physical\ size:\ [0-9]+x[0-9]+$'\n'Physical\ density:\ [0-9]+$'\n'null$ ]]; then
    echo 'Existing overrides or explicit font scale detected; leaving the guest untouched.' >&2
    exit 1
fi
restore() {
    set +e
    # Android can write 1.0 back while processing a change from enlarged text.
    device settings put system font_scale 1.0
    device wm size reset
    device wm density reset
    local stable=0 current attempt
    for ((attempt=0; attempt<10; attempt++)); do
        current=$(display)
        if [[ "$current" == "$original" ]]; then
            if (( ++stable == 3 )); then
                echo "Restored Waydroid display: $original" >&2
                return
            fi
        else
            stable=0
            if [[ "${current##*$'\n'}" == 1.0 || "${current##*$'\n'}" == "$scale" ]]; then
                device settings delete system font_scale >&2
            fi
        fi
        sleep .3
    done
    echo "Could not restore the display on $serial. Original settings: $original" >&2
    exit 1
}
trap restore EXIT
trap 'exit 1' HUP INT TERM
device wm size "1080x$height"
device wm density "$dpi"
device settings put system font_scale "$scale"
display >&2
device am get-config | sed -n '1p' >&2
ANDROID_SERIAL="$serial" "$@"
