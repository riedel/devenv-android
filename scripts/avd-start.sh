set -euo pipefail
app_config=${ANDROID_APP_CONFIG:-"$DEVENV_ROOT/config/android-app.env"}
if [[ -r "$app_config" ]]; then
    # shellcheck disable=SC1090
    source "$app_config"
fi

    avd=${ANDROID_AVD_NAME:-android_api35}
port=${ANDROID_AVD_PORT:-5560}
system_image=${ANDROID_AVD_PACKAGE:-system-images;android-35;default;x86_64}
serial=emulator-$port
boot_timeout=180
accel=(-accel on)
window=()

for arg in "$@"; do
    case "$arg" in
        --headless) window=(-no-window) ;;
        --software)
            accel=(-accel off)
            boot_timeout=600
            export ANDROID_I_WANT_MY_TCG=yes
            ;;
        *) printf 'Usage: avd-start [--headless] [--software]\n' >&2; exit 2 ;;
    esac
done

if [[ -z "${DISPLAY:-}" ]]; then
    window=(-no-window)
fi

mkdir -p "$ANDROID_AVD_HOME"
exec 9>"$ANDROID_AVD_HOME/$avd.start.lock"
if ! flock -n 9; then
    printf 'Another avd-start is already running.\n' >&2
    exit 1
fi

unset ADB_SERVER_SOCKET ANDROID_ADB_SERVER_ADDRESS ANDROID_ADB_SERVER_PORT
timeout 20s adb start-server 9>&- >&2
device() {
    timeout 5s adb -s "$serial" "$@"
}
assert_avd() {
    local name
    name=$(device emu avd name | tr -d '\r' | head -n 1)
    [[ "$name" == "$avd" ]]
}

devices=$(timeout 5s adb devices -l)
printf '%s\n' "$devices" >&2
pid=
success=false
cleanup() {
    if [[ -n "$pid" && "$success" == false ]]; then
        kill "$pid" 2>/dev/null || true
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if awk -v serial="$serial" '$1 == serial { found = 1 } END { exit !found }' <<<"$devices"; then
    if ! assert_avd; then
        printf '%s is occupied by a different or unavailable AVD.\n' "$serial" >&2
        exit 1
    fi
else
    emulator_libraries="$ANDROID_HOME/emulator/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    if [[ "${accel[1]}" == on ]]; then
        LD_LIBRARY_PATH="$emulator_libraries" emulator -accel-check >&2
    fi
    if [[ ! -f "$ANDROID_AVD_HOME/$avd.ini" ]]; then
        printf 'no\n' | avdmanager create avd --name "$avd" --package "$system_image" >&2
        sed -i 's/^disk\.dataPartition\.size=.*/disk.dataPartition.size=2G/' \
            "$ANDROID_AVD_HOME/$avd.avd/config.ini"
    fi

    log="$ANDROID_AVD_HOME/$avd.log"
    LD_LIBRARY_PATH="$emulator_libraries" nohup emulator -avd "$avd" -port "$port" -no-snapshot -no-audio \
        -gpu swiftshader -no-metrics -crash-report-mode disabled "${window[@]}" "${accel[@]}" \
        </dev/null >"$log" 2>&1 9>&- &
    pid=$!
    printf 'Emulator log: %s\n' "$log" >&2
fi

deadline=$((SECONDS + boot_timeout))
while (( SECONDS < deadline )); do
    if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
        printf 'Emulator exited before boot completed; see %s.\n' "$log" >&2
        exit 1
    fi
    if assert_avd 2>/dev/null &&
        [[ "$(device shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
        success=true
        printf '%s\n' "$serial"
        exit 0
    fi
    sleep 2
done
printf 'Timed out waiting for %s to boot.\n' "$serial" >&2
exit 1
