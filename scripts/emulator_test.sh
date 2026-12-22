#!/usr/bin/env bash
# Runs the phone tests on a running emulator: first in the release app, which is
# what players get, then in the debug app, which gives clearer messages. Keeps
# the logs, and writes failures as notes on the GitHub check.
#
# Sometimes the emulator itself dies. adb then waits for it for ever, so every
# adb command has a time limit. The file emulator/lost tells the workflow to try
# once more on a new emulator. A test that fails is never tried again.
set -u
mkdir -p emulator
rm -f emulator/lost
apks=app/build/app/outputs/flutter-apk
id=io.github.bijoysarkar19.zordar

tell() {
  while read -r line; do echo "::$1 title=$2::${line:0:400}"; done
}

phone() { timeout -k 5 "${limit:-30}" adb "$@"; }

# Keeps the last good log when the emulator no longer answers.
save_log() {
  phone logcat -d > "$1.new" && mv "$1.new" "$1"
}

stop_if_lost() {
  [ "$(phone get-state 2>/dev/null | tr -d '\r')" = device ] && phone shell true && return
  touch emulator/lost
  echo "The emulator stopped answering. The last lines from the app:"
  cat emulator/release-log.txt emulator/log.txt 2>/dev/null | grep -E "flutter *:|FATAL|Fatal signal" | tail -15
  echo "::warning title=Emulator lost::The emulator stopped answering during the $1 app"
  exit 1
}

limit=180 phone install -r -g "$apks/app-release.apk" || stop_if_lost release
phone logcat -c
limit=60 phone shell am start -W -n "$id/.MainActivity"
release=1
for _ in $(seq 1 120); do
  save_log emulator/release-log.txt || stop_if_lost release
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
[ $release -eq 0 ] || stop_if_lost release
phone uninstall "$id"

limit=180 phone install -r -g "$apks/app-debug.apk" || stop_if_lost debug
phone logcat -c
(cd app && timeout -k 10 600 flutter test integration_test/phone_test.dart -d emulator-5554) 2>&1 | tee emulator/tests.txt
debug=${PIPESTATUS[0]}
save_log emulator/log.txt
if [ "$debug" -ne 0 ]; then
  stop_if_lost debug
  grep -E "Expected|Actual|Exception|Error|\[E\]|reason" emulator/tests.txt | head -8 | tell error "Debug app"
  grep -E "FATAL EXCEPTION|AndroidRuntime|E/flutter|ZORDAR" emulator/log.txt | head -4 | tell error "Phone log"
fi
grep -E " ms on this device" emulator/tests.txt | tell notice "Detection on the emulator"
[ $release -eq 0 ] && [ "$debug" -eq 0 ]
