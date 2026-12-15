#!/usr/bin/env bash
# Jednorázové ověření startu a dotyků v čistém emulátoru bez přihlášení.
set -euo pipefail
test "$GITHUB_REF" = 'refs/heads/codex/hinkredience-kakao-346'
test "$VARIANT" = nahled
test -e /dev/kvm
if ! test -w /dev/kvm; then command -v setfacl >/dev/null || sudo apt-get install -y acl; sudo setfacl -m "u:$(id -un):rw" /dev/kvm; fi
sdk="$ANDROID_HOME"
export PATH="$sdk/emulator:$sdk/platform-tools:$sdk/cmdline-tools/latest/bin:$PATH"
export ANDROID_USER_HOME="$HOME/.android"
export ANDROID_AVD_HOME="$ANDROID_USER_HOME/avd"
mkdir -p "$ANDROID_AVD_HOME"
sys='system-images;android-35;google_apis;x86_64'
sdkmanager --install 'emulator' "$sys" > "$RUNNER_TEMP/emulator-install.log" 2>&1 || {
  tail -c 1500 "$RUNNER_TEMP/emulator-install.log"
  exit 1
}
avd="$ANDROID_AVD_HOME/testhink.avd"
avdmanager create avd --name testhink --path "$avd" --package "$sys" --device pixel_6 --force <<< no
test -s "$avd/config.ini"
printf 'avd.ini.encoding=UTF-8\npath=%s\ntarget=android-35\n' "$avd" > "$ANDROID_AVD_HOME/testhink.ini"
emulator -list-avds | grep -Fx testhink
emulator -avd testhink -no-snapshot -no-boot-anim -no-window -no-audio -no-metrics -gpu swiftshader -memory 2048 -cores 2 -camera-back none -camera-front none > "$RUNNER_TEMP/emulator.log" 2>&1 &
emu=$!
trap 'tail -c 1000 "$RUNNER_TEMP/emulator.log"; kill "$emu" || true' EXIT
for n in {1..100}; do
  kill -0 "$emu"
  if adb devices | grep -q '^emulator-'; then break; fi
  sleep 2
done
timeout 90 adb wait-for-device
timeout 200 bash -c 'until adb shell getprop sys.boot_completed | grep -q 1; do sleep 2; done'
adb shell input keyevent 82
adb shell wm size 1080x2340
adb shell wm density 420
adb shell settings put system screen_off_timeout 1800000
adb shell settings put secure show_ime_with_hard_keyboard 0
adb shell wm dismiss-keyguard
abis=$(adb shell getprop ro.product.cpu.abilist)
echo "$abis"
apk="$RUNNER_TEMP/armcheck/HINKredience-nahled.apk"
if [[ -f "$apk" && "$abis" == *arm64-v8a* ]]; then
  echo "c78b9ccd6fefa4ff9576e979c9613e67124f9298a985fce4030a5d2984e6ec13  $apk" | sha256sum -c -
  echo "Zkouška balíčku telefonu 2017"
else
flutter pub get
python3 tool/review/prepare.py
mkdir -p "$HOME/.gradle/init.d"
cat > "$HOME/.gradle/init.d/hink-review.gradle" <<'GRADLE'
beforeSettings { settings ->
    settings.pluginManagement.repositories {
        mavenCentral()
        google()
        gradlePluginPortal()
    }
}
GRADLE
build_for_check(){
  flutter build apk --release --target-platform android-x64 --split-per-abi --build-number="$GITHUB_RUN_NUMBER"
}
if ! build_for_check; then
  sleep 25
  # Záložní veřejné zrcadlo Maven Central provozované Googlem.
  sed -i '/mavenCentral()/i\        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }' "$HOME/.gradle/init.d/hink-review.gradle"
  build_for_check
fi
  apk=build/app/outputs/flutter-apk/app-x86_64-release.apk
fi
adb install "$apk"
mkdir -p build/device
app=cz.hink.hinkredience.kakao5
start_app() {
  adb shell am start -W -n "$app/cz.hink.hinkredience.MainActivity"
  sleep 15
}
shot() {
  sleep 3
  adb exec-out screencap -p > "build/device/$1.png"
  adb shell pidof "$app"
  adb shell dumpsys window | grep -F 'mCurrentFocus' | grep -F "$app"
}
start_app
shot start
adb shell am force-stop "$app"
start_app
shot restart
# Otevřít doporučené jídlo, postup a první krok.
adb shell input tap 425 1060
shot recipe
for n in 1 2 3; do
  adb shell uiautomator dump /sdcard/recipe.xml || true
  if adb exec-out cat /sdcard/recipe.xml > build/device/recipe.xml && grep -q Postup build/device/recipe.xml; then break; fi
  sleep 1
done
python3 - <<'PY'
import re, subprocess, xml.etree.ElementTree as ET
for n in ET.parse("build/device/recipe.xml").iter("node"):
    if "Postup" in n.get("content-desc", "") or "Postup" in n.get("text", ""):
        x,y,u,v = map(int,re.findall(r'\d+',n.get("bounds")))
        subprocess.run(["adb","shell","input","tap",str((x+u)//2),str((y+v)//2)],check=True)
        break
else:
    raise SystemExit('Záložka Postup nebyla dostupná.')
PY
shot procedure
adb shell input swipe 465 1780 465 700 650
shot scrolled
adb shell input tap 465 760
shot checked
