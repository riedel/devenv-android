set -euo pipefail

uname -sm
printf 'Android SDK: %s\nGradle home: %s\n' "$ANDROID_HOME" "$GRADLE_USER_HOME"
java -version
adb version
aapt version
test -r "$ANDROID_HOME/platforms/android-36/android.jar"
test -x "$ANDROID_HOME/build-tools/36.0.0/aapt2"
