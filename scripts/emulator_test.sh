#!/usr/bin/env bash
# Runs the phone tests on a running emulator, and keeps pictures and logs.
# Failures are also written as notes on the GitHub check.
set -u
mkdir -p emulator
apk=app/build/app/outputs/flutter-apk/app-debug.apk
id=io.github.bijoysarkar19.zordar
adb install -r -g "$apk"
adb logcat -c
(cd app && flutter test integration_test/phone_test.dart -d emulator-5554) 2>&1 | tee emulator/tests.txt
result=${PIPESTATUS[0]}
adb logcat -d > emulator/log.txt
grep -E "FATAL EXCEPTION|AndroidRuntime|E/flutter|ZORDAR" emulator/log.txt | head -40 > emulator/errors.txt
if [ "$result" -ne 0 ]; then
  grep -E "Expected|Actual|Exception|Error|\[E\]|reason" emulator/tests.txt | head -8 | while read -r line; do
    echo "::error title=Emulator test::${line:0:400}"
  done
  head -4 emulator/errors.txt | while read -r line; do
    echo "::error title=Phone log::${line:0:400}"
  done
fi
grep -E " ms on this device" emulator/tests.txt | while read -r line; do
  echo "::notice title=Detection on the emulator::$line"
done
exit "$result"
