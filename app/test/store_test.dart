import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/store.dart';
import 'package:zordar/ui/hud_layout.dart';

import 'helpers.dart';

void main() {
  late Directory folder;
  late File file;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('zordar');
    file = File('${folder.path}/saved.json');
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('face sharing, volume firing and voice are off at first', () {
    final s = Store(rules, null);
    expect([s.faceSharing, s.volumeFires, s.micInVideos], everyElement(false));
    expect(s.settings.showOpponents, isFalse);
    expect(s.settings.scoreLimit, isNull);
    expect(s.settings.minutes, 10);
  });

  test('everything comes back after a restart', () async {
    final a = Store(rules, file)
      ..name = 'Asha'
      ..ready = true
      ..kit = [Gun.sniper, Gun.shotgun]
      ..layout = 2;
    a.layouts[2].set(
      rules,
      HudItem.fire,
      const HudPlace(20, 30, size: 140, transparency: 50),
    );
    await a.save();
    final b = Store(rules, file);
    await b.load();
    expect(b.toJson(), a.toJson());
  });

  test('a match secret is never used twice on one phone', () async {
    final a = Store(rules, file);
    expect(a.newMatchSecret(() => 7), 7);
    await a.save();
    final b = Store(rules, file);
    await b.load();
    final picks = [7, 7, 9].iterator;
    expect(b.newMatchSecret(() => (picks..moveNext()).current), 9);
    await b.save();
  });

  test('saves that overlap wait for each other', () async {
    final a = Store(rules, file);
    await Future.wait([
      for (var i = 0; i < 30; i++) (a..name = 'Asha $i').save(),
    ]);
    final b = Store(rules, file);
    await b.load();
    expect(b.name, 'Asha 29');
    expect(File('${file.path}.new').existsSync(), isFalse);
  });

  test('a damaged file does not stop the game', () async {
    file.writeAsStringSync('{"name": "Ash');
    final s = Store(rules, file);
    await s.load();
    expect(s.name, '');
  });

  test('tapping guns always leaves two different ones', () {
    final s = Store(rules, null)..pickGun(Gun.sniper);
    expect(s.kit, [Gun.sniper, Gun.rifle]);
    s.pickGun(Gun.sniper);
    expect(s.kit, [Gun.rifle, Gun.sniper]);
  });

  group('the button layout', () {
    test('has 16 items, and none overlap at the start', () {
      expect(HudItem.values, hasLength(16));
      final l = HudLayout.fresh();
      for (final (w, h) in [(780.0, 360.0), (915.0, 412.0), (1280.0, 800.0)]) {
        for (final i in HudItem.values) {
          expect(l.overlap(i, w, h), isNull, reason: '${i.label} at $w x $h');
        }
      }
    });

    test('an old layout moves on, but not what the player moved', () {
      final old = HudLayout.fresh().toJson()
        ..remove('kills')
        ..['swap'] = [51.25, 88.81, 100, 25]
        ..['message'] = [8.59, 27.46, 120, 40]
        ..['aim'] = [100 - 82.66, 67.8, 100, 25]
        ..['reload'] = [30.0, 40.0, 100, 25];
      final l = HudLayout.fromJson(old, rules);
      expect(l[HudItem.message].y, HudItem.message.y);
      expect(l[HudItem.message].size, 120);
      expect(l[HudItem.aim].x, closeTo(100 - HudItem.aim.x, .001));
      expect(l[HudItem.reload].x, 30);
      expect(l[HudItem.kills].x, HudItem.kills.x);
    });

    test('nothing can leave the screen', () {
      final l = HudLayout.fresh()
        ..set(rules, HudItem.fire, const HudPlace(500, -90, size: 900));
      final b = l.box(HudItem.fire, 800, 360);
      expect(b.left + b.width, lessThanOrEqualTo(800));
      expect(b.top, greaterThanOrEqualTo(0));
      expect(l[HudItem.fire].size, 160);
    });

    test('step out stays visible, even with use for all', () {
      final l = HudLayout.fresh()
        ..set(rules, HudItem.fire, const HudPlace(50, 50, transparency: 95))
        ..useForAll(rules, HudItem.fire);
      expect(l[HudItem.map].transparency, 95);
      expect(l[HudItem.stepOut].transparency, 60);
    });

    test('mirroring twice changes nothing', () {
      final l = HudLayout.fresh()..mirror();
      expect(l[HudItem.fire].x, closeTo(100 - HudItem.fire.x, .001));
      l.mirror();
      expect(l[HudItem.fire].x, closeTo(HudItem.fire.x, .001));
    });

    test('touching items are named', () {
      final l = HudLayout.fresh()
        ..set(rules, HudItem.reload, const HudPlace(91, 81));
      expect(l.overlap(HudItem.reload, 900, 400), HudItem.fire);
    });
  });
}
