import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Project rules that live in platform files, where a mistake is easy to miss.
void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  test('Android is locked to landscape, either way up', () {
    expect(manifest, contains('android:screenOrientation="sensorLandscape"'));
    // Android 16 ignores the lock on tablets unless the app is a game.
    expect(manifest, contains('android:appCategory="game"'));
  });

  test('iPhone and iPad never turn upright', () {
    expect(plist, isNot(contains('UIInterfaceOrientationPortrait')));
    expect(plist, contains('UIInterfaceOrientationLandscapeLeft'));
    expect(plist, contains('UIInterfaceOrientationLandscapeRight'));
  });

  test('Saved data is never backed up to the internet', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('@xml/no_backup'));
  });
}
