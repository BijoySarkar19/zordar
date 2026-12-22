import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/rules/geometry.dart';
import 'package:zordar/rules/teams.dart';
import 'package:zordar/rules/tuning.dart';

import 'helpers.dart';

void main() {
  test('the app carries the same numbers as docs/game_rules.json', () {
    final docs = File('../docs/game_rules.json').readAsStringSync();
    expect(rules.json, jsonDecode(docs));
  });

  test('the damage table matches the product requirements', () {
    // Read from the PRD itself, so the two cannot drift apart.
    final prd = File('../docs/PRD.md').readAsStringSync();
    const names = {
      Gun.rifle: 'Rifle',
      Gun.smg: 'SMG',
      Gun.shotgun: 'Shotgun, close range',
      Gun.sniper: 'Sniper',
    };
    for (final g in Gun.values) {
      final row =
          '| ${names[g]} | ${rules.damageFor(g, HitArea.head)} '
          '| ${rules.damageFor(g, HitArea.body)} '
          '| ${rules.damageFor(g, HitArea.limb)} |';
      expect(prd, contains(row));
    }
  });

  test('healing adds the set amount and stops at full health', () {
    expect(rules.healed(10), 40);
    expect(rules.healed(85), 100);
    expect(rules.healed(100), 100);
  });

  test('grenade damage depends on distance', () {
    expect(rules.blastDamage(0), 80);
    expect(rules.blastDamage(1.5), 80);
    expect(rules.blastDamage(1.51), 50);
    expect(rules.blastDamage(4), 50);
    expect(rules.blastDamage(4.01), 0);
  });

  test('an uncertain position gets the lower grenade damage', () {
    expect(rules.blastDamage(1, uncertainty: 3), 50);
    expect(rules.blastDamage(1, uncertainty: 1), 80);
  });

  test('every gun has tuning for every arena', () {
    for (final g in Gun.values) {
      expect(gunTuning[g]!.range.keys, containsAll(Arena.values));
    }
  });

  group('teams', () {
    List<String> ids(int n) => [for (var i = 0; i < n; i++) 'p$i'];

    test('solo puts everyone on their own', () {
      final t = Teams.assign(rules, GameMode.solo, ids(12));
      expect(t.values.toSet().length, 12);
      expect(Teams.problem(rules, GameMode.solo, t), isNull);
    });

    test('duo makes up to six pairs', () {
      final t = Teams.assign(rules, GameMode.duo, ids(12));
      expect(t.values.toSet().length, 6);
      expect(Teams.problem(rules, GameMode.duo, t), isNull);
    });

    test('squad makes two squads, then three', () {
      for (final (players, teams) in [(4, 2), (8, 2), (9, 3), (12, 3)]) {
        final t = Teams.assign(rules, GameMode.squad, ids(players));
        expect(t.values.toSet().length, teams, reason: '$players players');
        expect(Teams.problem(rules, GameMode.squad, t), isNull);
      }
    });

    test('the order is random', () {
      final seen = {
        for (var i = 0; i < 40; i++)
          Teams.assign(
            rules,
            GameMode.duo,
            ids(4),
            Random(i),
          ).entries.where((e) => e.value == 0).map((e) => e.key).toSet().join(),
      };
      expect(seen.length, greaterThan(3));
    });

    test('one more player fits without moving the others', () {
      expect(Teams.place(rules, GameMode.duo, [0, 0, 1]), 1);
      expect(Teams.place(rules, GameMode.duo, [0, 0, 1, 1]), 2);
      expect(Teams.place(rules, GameMode.duo, [0, 0, 2, 2]), 1);
      expect(Teams.place(rules, GameMode.squad, [0, 0, 0, 0, 1]), 1);
      expect(Teams.place(rules, GameMode.solo, [0, 2]), 1);
      for (final mode in GameMode.values) {
        final taken = <int>[];
        while (taken.length < Teams.capacity(rules, mode)) {
          taken.add(Teams.place(rules, mode, taken));
        }
        expect(
          Teams.problem(rules, mode, {
            for (var i = 0; i < taken.length; i++) 'p$i': taken[i],
          }),
          isNull,
        );
      }
    });

    test('says why a match cannot start', () {
      final two = Teams.assign(rules, GameMode.duo, ids(2));
      expect(
        Teams.problem(rules, GameMode.duo, two),
        'Waiting for 2 more players',
      );
      expect(
        Teams.problem(rules, GameMode.duo, {'a': 0, 'b': 0, 'c': 0, 'd': 1}),
        'A team has too many players',
      );
      expect(
        Teams.problem(rules, GameMode.squad, {'a': 0, 'b': 0, 'c': 0, 'd': 0}),
        'Everyone is on one team',
      );
    });
  });

  group('geometry', () {
    test('bearings follow the compass', () {
      const o = Spot(0, 0);
      expect(o.bearingTo(const Spot(0, 5)), closeTo(0, .01));
      expect(o.bearingTo(const Spot(5, 0)), closeTo(90, .01));
      expect(o.bearingTo(const Spot(-5, 0)), closeTo(270, .01));
      expect(o.moved(90, 3).x, closeTo(3, .01));
    });

    test('turns take the short way round', () {
      expect(turn(350, 10), 20);
      expect(turn(10, 350), -20);
    });

    test('tilting the phone further down throws less far', () {
      expect(throwDistance(45), closeTo(1.4, .01));
      expect(throwDistance(20), closeTo(3.85, .01));
      expect(throwDistance(90), closeTo(0, .01));
      expect(throwDistance(0), 10);
    });
  });
}
