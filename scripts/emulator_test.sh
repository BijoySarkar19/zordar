#!/usr/bin/env bash
# Runs the phone tests on a running emulator: first in the release app, which is
# what players get, then in the debug app, which gives clearer messages. Keeps
# the logs, and writes failures as notes on the GitHub check.
set -u
mkdir -p emulator
apks=app/build/app/outputs/flutter-apk
id=io.github.bijoysarkar19.zordar

tell() {
  while read -r line; do echo "::$1 title=$2::${line:0:400}"; done
}

adb install -r -g "$apks/app-release.apk"
adb logcat -c
adb shell am start -W -n "$id/.MainActivity"
release=1
for _ in $(seq 1 120); do
  adb logcat -d > emulator/release-log.txt
  if grep -qE "FATAL EXCEPTION|Fatal signal" emulator/release-log.txt; then break; fi
  if grep -qE "flutter *:.*Some tests failed" emulator/release-log.txt; then break; fi
  if grep -qE "flutter *:.*All tests passed" emulator/release-log.txt; then release=0; break; fi
  sleep 2
done
echo "Release app: $([ $release -eq 0 ] && echo passed || echo failed)"
if [ $release -ne 0 ]; then
  grep -E "FATAL EXCEPTION|AndroidRuntime|Fatal signal|flutter *:.*(\[E\]|Expected|Actual|Exception|\+[0-9]+)" emulator/release-log.txt | tail -60
  grep -E "AndroidRuntime.*(Exception|Error|Caused)|Fatal signal|flutter *:.*(\[E\]|Expected|Actual)" emulator/release-log.txt |
    head -8 | tell error "Release app"
fi
adb uninstall "$id"

adb install -r -g "$apks/app-debug.apk"
adb logcat -c
(cd app && flutter test integration_test/phone_test.dart -d emulator-5554) 2>&1 | tee emulator/tests.txt
debug=${PIPESTATUS[0]}
adb logcat -d > emulator/log.txt
if [ "$debug" -ne 0 ]; then
  grep -E "Expected|Actual|Exception|Error|\[E\]|reason" emulator/tests.txt | head -8 | tell error "Debug app"
  grep -E "FATAL EXCEPTION|AndroidRuntime|E/flutter|ZORDAR" emulator/log.txt | head -4 | tell error "Phone log"
fi
grep -E " ms on this device" emulator/tests.txt | tell notice "Detection on the emulator"
[ $release -eq 0 ] && [ "$debug" -eq 0 ]
