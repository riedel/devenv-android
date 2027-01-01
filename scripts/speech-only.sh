#!/usr/bin/env bash
# Only for disposable Waydroid test data. Output is TalkBack TTS input, not audio.
set -euo pipefail
serial=${1:?usage: speech-only.sh SERIAL launch|tab|reverse|up|down|left|right|enter|space|back|listen|stop}
shift
[[ $# == 1 ]] || {
    echo 'Pass exactly one action per invocation.' >&2
    exit 2
}
app_config=${ANDROID_APP_CONFIG:-"${DEVENV_ROOT:-$PWD}/config/android-app.env"}
[[ -r "$app_config" ]] || {
    printf 'Could not read Android app config: %s\n' "$app_config" >&2
    exit 1
}
# The app config is a trusted local shell env file.
# shellcheck disable=SC1090
source "$app_config"
: "${ANDROID_APP_PACKAGE:?Set ANDROID_APP_PACKAGE in the Android app config.}"
android() { adb -s "$serial" shell "$@"; }
[[ $(android getprop ro.product.brand) == waydroid ]] || exit 1
pid=$(android pidof com.google.android.marvin.talkback)
[[ $pid =~ ^[0-9]+$ ]] || exit 1

# Optional local transcript. Record only speech, actions and public participant
# comments. Use one fresh session name per task, with one key per invocation.
if [[ -n ${SESSION:-} ]]; then
    [[ $SESSION =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
    umask 077
    output=${ANDROID_A11Y_OUTPUT_DIR:-"${DEVENV_ROOT:-$PWD}/build/speech"}
    dir="$output/$SESSION"
    if [[ $1 == launch ]]; then
        mkdir -p "$output"
        mkdir "$dir"
        printf '%s\n%s\n' "$serial" "$pid" > "$dir/device"
    else
        [[ $(cat "$dir/device") == "$serial"$'\n'"$pid" && ! -e $dir/ended ]] || exit 1
    fi
    exec 3>&1 > >(tee -a "$dir/transcript.txt")
    writer=$!
    finish_recording() {
        local status=$?
        exec 1>&3 3>&-
        wait "$writer" || exit 1
        if [[ $status == 0 ]]; then
            if [[ $action == stop ]]; then
                touch "$dir/ended"
            else
                printf '%s\n' "$cutoff" > "$dir/cursor.new"
                mv "$dir/cursor.new" "$dir/cursor"
            fi
        fi
        exit "$status"
    }
    trap finish_recording EXIT
fi

# Exclude old announcements and all UI metadata, including focus labels.
read_speech() {
    [[ $cutoff =~ ^[0-9]+\.[0-9]{3}$ ]] || exit 1
    android logcat -d --pid="$pid" -v epoch -T "$start" -e "'Speaking fragment|onFragmentRangeStarted'" |
        awk -v from="$start" -v until="$cutoff" '$1 >= from && $1 < until' |
        sed -nE 's/^.* V talkback: SpeechControllerImpl: Speaking fragment text="(.*)", utteranceId=talkback_[0-9]+, .*/speech: \1/p; /onFragmentRangeStarted/s/^([0-9.]+) .*/word: \1/p'
}

for action in "$@"; do
    if [[ -n ${SESSION:-} && -f $dir/cursor ]]; then
        start=$(cat "$dir/cursor")
        [[ $start =~ ^[0-9]+\.[0-9]{3}$ ]] || exit 1
        if [[ -n ${COMMENT:-} ]]; then printf 'Participant: %s\n' "$COMMENT"; fi
        cutoff=$(android date +%s.%3N)
        late=$(read_speech | sed -n 's/^speech: /  /p')
        if [[ -n $late ]]; then
            echo '[additional speech since previous observation]'
            echo "$late"
            if [[ $action != listen && $action != stop ]]; then
                printf '%s [withheld %s: review new speech first]\n' "$cutoff" "$action"
                exit 0
            fi
        fi
        start=$cutoff
    else
        start=$(android date +%s.%3N)
    fi
    [[ $start =~ ^[0-9]+\.[0-9]{3}$ ]] || exit 1
    if [[ -n ${SESSION:-} ]]; then
        printf '%s ' "$start"
        if [[ $action == stop ]]; then
            echo '[stop]'
            exit 0
        fi
    fi
    case "$action" in
        launch)
            component=$(android cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$ANDROID_APP_PACKAGE" | tail -1)
            [[ $component == "$ANDROID_APP_PACKAGE/"* && $component =~ ^[a-zA-Z0-9._/]+$ ]] || exit 1
            result=$(android am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n "$component" 2>&1)
            grep -q '^Status: ok' <<<"$result" || { echo 'Launcher failed' >&2; exit 1; } ;;
        reverse) android input keycombination -t 100 59 61 ;;
        tab|enter|space|back) android input keyevent "KEYCODE_${action^^}" ;;
        left|right|up|down) android input keyevent "KEYCODE_DPAD_${action^^}" ;;
        listen) ;;
        *) echo "Unsupported action" >&2; exit 2 ;;
    esac
    echo "[$action]"
    # Allow for delayed speech and polite live regions. Bound each observation.
    last='' quiet=0
    for ((i=0; i<60; i++)); do
        sleep .3
        cutoff=$(android date +%s.%3N)
        now=$(read_speech)
        if [[ $now == "$last" ]]; then
            quiet=$((quiet+1))
        else
            quiet=0
            last=$now
        fi
        if (( quiet >= 5 && i >= 6 )); then break; fi
    done
    [[ $(android pidof com.google.android.marvin.talkback) == "$pid" ]] || exit 1
    if [[ $now == *'speech: '* ]]; then
        sed -n 's/^speech: /  /p' <<<"$now"
    else
        echo '  (no fresh speech captured)'
    fi
    if (( i == 60 )); then echo '  (observation timed out)'; fi
done
