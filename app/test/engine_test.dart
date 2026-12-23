import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/match/match_engine.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/rules/geometry.dart';
import 'package:zordar/rules/tuning.dart';

import 'helpers.dart';

const kit = [Gun.rifle, Gun.sniper];

MatchEngine duel({MatchSettings settings = const MatchSettings()}) {
  final e = MatchEngine(rules, settings)
    ..add('a', 'Asha', 0, kit, outfit: outfit(0, 1))
    ..add('b', 'Dev', 1, kit, outfit: outfit(4, 5));
  e.start(1000);
  return e;
}

Json shotAt(int top, int legs, {String? part = 'body', num distance = 3}) => {
  't': 'shot',
  'part': part,
  'at': 1 << 39,
  'outfit': outfit(top, legs),
  'bearing': null,
  'distance': distance,
};

void main() {
  test('a body shot takes the damage in the rules, and both are told', () {
    final e = duel();
    final out = e.handle('a', shotAt(4, 5), 2000);
    expect(e.fighters['b']!.health, 80);
    for (final id in ['a', 'b']) {
      final hit = to(out, id).of('hit').single;
      expect([hit['damage'], hit['health']], [20, 80]);
    }
    expect(e.fighters['b']!.hurt[BodyPart.body], 20);
  });

  test('a miss uses a bullet but does no harm', () {
    final e = duel();
    final out = e.handle('a', shotAt(4, 5, part: null), 2000);
    expect(to(out, 'a').of('miss').single['why'], 'nobody');
    expect(e.fighters['a']!.ammo[0], gunTuning[Gun.rifle]!.magazine - 1);
    expect(e.fighters['a']!.shots, 1);
    expect(e.fighters['b']!.health, 100);
  });

  test('damage is nothing beyond the range', () {
    final e = duel();
    final out = e.handle('a', shotAt(4, 5, distance: 99), 2000);
    expect(to(out, 'a').of('miss').single['why'], 'range');
  });

  test('a shot that arrives late does not cost the next one', () {
    final e = duel()..handle('a', {'t': 'swap'}, 1500);
    final gap = gunTuning[Gun.sniper]!.shotGap;
    // Fired one gap apart, but the first was held up on the way.
    e.handle('a', {...shotAt(4, 5, part: 'leftLeg'), 'at': 4000}, 4300);
    e.handle('a', {
      ...shotAt(4, 5, part: 'leftLeg'),
      'at': 4000 + gap,
    }, 4010 + gap);
    expect(e.fighters['a']!.shots, 2);
    expect(e.fighters['b']!.health, 40);
  });

  test('only the rifle and SMG keep firing while held', () {
    expect(
      [
        for (final g in Gun.values)
          if (gunTuning[g]!.holds) g,
      ],
      [Gun.rifle, Gun.smg],
    );
  });

  test('a player who comes back gets the list of eliminations', () {
    final e = duel();
    e.handle('a', shotAt(4, 5, part: 'head'), 2000);
    e.handle('a', shotAt(4, 5, part: 'head'), 3000);
    e.handle('a', shotAt(4, 5, part: 'head'), 4000);
    expect(e.kills, [
      ['a', 'b', 'rifle'],
    ]);
    e.disconnected('b', 4100);
    final back = e.reconnected('b', 5000)!;
    expect(to(back, 'b').of('kills').single['list'], e.kills);
  });

  test('claiming to be late does not let a phone fire faster for long', () {
    final e = duel();
    final gap = gunTuning[Gun.rifle]!.shotGap;
    for (var now = 5000; now < 10000; now += 10) {
      e.handle('a', {...shotAt(4, 5, part: null), 'at': now - 5000}, now);
    }
    final fair = 5000 / (gap - Tuning.shotGapSlack);
    final extra = Tuning.lateShot / (gap - Tuning.shotGapSlack);
    expect(
      e.fighters['a']!.shots,
      lessThanOrEqualTo((fair + extra).ceil() + 1),
    );
  });

  test('nobody can fire faster than the gun allows', () {
    final e = duel();
    e.handle('a', shotAt(4, 5), 2000);
    e.handle('a', shotAt(4, 5), 2050);
    e.handle('a', shotAt(4, 5), 2100);
    expect(e.fighters['b']!.health, 80);
  });

  test('nobody can fire before the start', () {
    final e = duel();
    expect(e.handle('a', shotAt(4, 5), 500), isEmpty);
  });

  test('elimination, a 5 second wait, 3 seconds safe, then alive', () {
    final e = duel();
    final b = e.fighters['b']!;
    e.handle('a', shotAt(4, 5, part: 'head'), 2000);
    e.handle('a', shotAt(4, 5, part: 'head'), 2500);
    expect(b.state, LifeState.alive);
    e.handle('a', shotAt(4, 5, part: 'head'), 3000);
    expect(b.state, LifeState.eliminated);
    expect([b.deaths, e.fighters['a']!.kills], [1, 1]);

    e.tick(7999);
    expect(b.state, LifeState.eliminated);
    e.tick(8000);
    expect(b.state, LifeState.protected);
    expect(b.health, 100);

    final out = e.handle('a', shotAt(4, 5), 9000);
    expect(to(out, 'a').of('miss').single['why'], 'protected');
    expect(b.health, 100);

    e.tick(11000);
    expect(b.state, LifeState.alive);
  });

  test('two shots at the same moment both count', () {
    final e = duel();
    e.fighters['a']!.health = 10;
    e.fighters['b']!.health = 10;
    e.handle('a', shotAt(4, 5)..['at'] = 5000, 5010);
    expect(e.fighters['b']!.state, LifeState.eliminated);
    e.handle('b', shotAt(0, 1)..['at'] = 5005, 5060);
    expect(e.fighters['a']!.state, LifeState.eliminated);
  });

  test('an eliminated player cannot shoot', () {
    final e = duel();
    e.fighters['b']!.health = 10;
    e.handle('a', shotAt(4, 5), 5000);
    e.handle('b', shotAt(0, 1)..['at'] = 5400, 5400);
    expect(e.fighters['a']!.health, 100);
  });

  test('reloading takes time and fills the magazine', () {
    final e = duel();
    final a = e.fighters['a']!;
    e.handle('a', shotAt(4, 5, part: null), 2000);
    e.handle('a', {'t': 'reload'}, 3000);
    e.handle('a', shotAt(4, 5), 3500);
    expect(e.fighters['b']!.health, 100, reason: 'still reloading');
    e.tick(3000 + gunTuning[Gun.rifle]!.reload);
    expect(a.ammo[0], gunTuning[Gun.rifle]!.magazine);
  });

  test('no gun ever runs out, but each magazine needs a reload', () {
    for (final gun in Gun.values) {
      final other = gun == Gun.smg ? Gun.rifle : Gun.smg;
      final e = MatchEngine(rules, const MatchSettings(minutes: 30))
        ..add('a', 'A', 0, [gun, other])
        ..add('b', 'B', 1, const [Gun.rifle, Gun.smg])
        ..start(1000);
      final t = gunTuning[gun]!, me = e.fighters['a']!;
      var now = 1000 + rules.protection + 1000;
      e.tick(now);
      for (var round = 0; round < 20; round++) {
        for (var i = 0; i < t.magazine; i++) {
          e.handle('a', {'t': 'shot', 'at': now, 'part': null}, now);
          now += t.shotGap;
        }
        expect(me.ammo.first, 0);
        expect(me.shots, t.magazine * (round + 1));
        e.handle('a', {'t': 'shot', 'at': now, 'part': null}, now);
        expect(me.shots, t.magazine * (round + 1), reason: 'empty');
        e.handle('a', const {'t': 'reload'}, now);
        e.tick(now += t.reload);
        expect(me.ammo.first, t.magazine);
      }
    }
  });

  test('swapping changes the gun and its damage', () {
    final e = duel();
    e.handle('a', {'t': 'swap'}, 2000);
    e.handle('a', shotAt(4, 5), 2100);
    expect(e.fighters['b']!.health, 50);
  });

  group('healing', () {
    test('takes 3 seconds, adds 30 and uses one heal', () {
      final e = duel();
      final b = e.fighters['b']!..health = 40;
      e.handle('b', {'t': 'heal'}, 2000);
      e.tick(4999);
      expect([b.health, b.heals], [40, 2]);
      e.tick(5000);
      expect([b.health, b.heals], [70, 1]);
    });

    test('cancelling keeps the heal and adds nothing', () {
      final e = duel();
      final b = e.fighters['b']!..health = 40;
      e.handle('b', {'t': 'heal'}, 2000);
      e.handle('b', {'t': 'healCancel'}, 4000);
      e.tick(6000);
      expect([b.health, b.heals], [40, 2]);
    });

    test('no shooting while healing, but opponents can still hit', () {
      final e = duel();
      final b = e.fighters['b']!..health = 40;
      e.handle('b', {'t': 'heal'}, 2000);
      e.handle('b', shotAt(0, 1), 2500);
      expect(e.fighters['a']!.health, 100);
      e.handle('a', shotAt(4, 5), 2600);
      expect(b.health, 20);
      expect(b.state, LifeState.healing);
      e.tick(5000);
      expect(b.health, 50);
    });

    test('is refused at full health', () {
      final e = duel();
      e.handle('b', {'t': 'heal'}, 2000);
      expect(e.fighters['b']!.state, LifeState.alive);
    });
  });

  group('grenades', () {
    Json thrown(num bearing, num distance) => {
      't': 'grenadeThrow',
      'bearing': bearing,
      'distance': distance,
    };

    test('go off 5 seconds after aiming starts, not after the throw', () {
      final e = duel()
        ..setPosition('a', const Spot(0, 0, accuracy: .5), 0)
        ..setPosition('b', const Spot(0, 6, accuracy: .5), 180);
      e.handle('a', {'t': 'grenadeAim'}, 2000);
      final out = e.handle('a', thrown(0, 5), 4000);
      final warn = to(out, 'b').of('grenadeWarn').single;
      expect(warn['at'], 7000);
      expect(warn['bearing'], closeTo(180, .01));
      expect(warn['distance'], closeTo(1, .01));
      e.tick(6999);
      expect(e.fighters['b']!.health, 100);
      e.tick(7000);
      expect(e.fighters['b']!.health, 20);
      expect(e.fighters['a']!.health, 100);
      expect(e.fighters['a']!.grenades, 0);
    });

    test('go off in the hand if not thrown', () {
      final e = duel();
      e.handle('a', {'t': 'grenadeAim'}, 2000);
      e.tick(7000);
      expect(e.fighters['a']!.health, 20);
      expect(e.fighters['a']!.grenades, 0);
    });

    test('cancelling keeps the grenade', () {
      final e = duel();
      e.handle('a', {'t': 'grenadeAim'}, 2000);
      e.handle('a', {'t': 'grenadeCancel'}, 6900);
      e.tick(8000);
      expect(e.fighters['a']!.health, 100);
      expect(e.fighters['a']!.grenades, 1);
    });

    test('hurt the thrower but not a teammate', () {
      final e = MatchEngine(rules, const MatchSettings(mode: GameMode.duo))
        ..add('a', 'A', 0, kit)
        ..add('b', 'B', 0, kit)
        ..add('c', 'C', 1, kit)
        ..add('d', 'D', 1, kit);
      e.start(1000);
      for (final id in ['a', 'b', 'c']) {
        e.setPosition(id, const Spot(0, 0, accuracy: .5), 0);
      }
      e.handle('a', {'t': 'grenadeAim'}, 2000);
      e.handle('a', thrown(0, 1), 3000);
      e.tick(7000);
      expect(e.fighters['a']!.health, 20);
      expect(e.fighters['b']!.health, 100);
      expect(e.fighters['c']!.health, 20);
      expect(e.fighters['d']!.health, 100, reason: 'position is unknown');
    });

    test('blowing yourself up is a death, not a point', () {
      final e = duel();
      e.fighters['a']!.health = 50;
      e.handle('a', {'t': 'grenadeAim'}, 2000);
      e.tick(7000);
      expect(e.fighters['a']!.deaths, 1);
      expect(e.scores(), {0: 0, 1: 0});
    });
  });

  group('pickups', () {
    Json take({num distance = 1}) => {
      't': 'pickup',
      'outfit': outfit(4, 5),
      'bearing': null,
      'distance': distance,
    };

    MatchEngine beaten() {
      final e = duel();
      e.fighters['b']!
        ..kit[0] = Gun.shotgun
        ..guns[0] = Gun.shotgun
        ..health = 10;
      e.handle('a', shotAt(4, 5), 2000);
      return e;
    }

    test('take one gun and the unused items, once', () {
      final e = beaten();
      final a = e.fighters['a']!;
      e.handle('a', take(), 3000);
      expect(a.guns, [Gun.shotgun, Gun.sniper]);
      expect([a.heals, a.grenades], [4, 2]);
      final again = e.handle('a', take(), 3500);
      expect(to(again, 'a').of('pickupFailed').single['why'], 'empty');
    });

    test('stop at the carry limit', () {
      final e = beaten();
      final a = e.fighters['a']!
        ..heals = 3
        ..grenades = 3;
      e.handle('a', take(), 3000);
      expect([a.heals, a.grenades], [4, 3]);
    });

    test('need to be close, and need an eliminated player', () {
      final e = duel();
      expect(
        to(e.handle('a', take(), 2000), 'a').of('pickupFailed').single['why'],
        'unsure',
      );
      expect(
        to(
          beaten().handle('a', take(distance: 5), 3000),
          'a',
        ).of('pickupFailed').single['why'],
        'far',
      );
    });

    test('are lost on elimination', () {
      final e = beaten();
      final a = e.fighters['a']!;
      e.handle('a', take(), 3000);
      a.health = 10;
      e.tick(11000);
      e.handle('b', shotAt(0, 1), 11500);
      expect(a.state, LifeState.eliminated);
      e.tick(16500);
      expect(a.guns, kit);
      expect([a.heals, a.grenades], [2, 1]);
    });
  });

  group('stepping out', () {
    test('is safe, and returns through the respawn wait', () {
      final e = duel();
      final b = e.fighters['b']!;
      e.handle('b', {'t': 'stepOut'}, 2000);
      final out = e.handle('a', shotAt(4, 5), 2500);
      expect(to(out, 'a').of('miss'), hasLength(1));
      e.handle('b', shotAt(0, 1), 2600);
      expect(e.fighters['a']!.health, 100);
      e.handle('b', {'t': 'stepIn'}, 9000);
      expect(b.state, LifeState.eliminated);
      e.tick(14000);
      expect(b.state, LifeState.protected);
      expect(b.deaths, 0);
    });
  });

  group('the map', () {
    MatchEngine four({required bool opponents}) {
      final e = MatchEngine(
        rules,
        MatchSettings(mode: GameMode.duo, showOpponents: opponents),
      );
      for (final (i, id) in ['a', 'b', 'c', 'd'].indexed) {
        e
          ..add(id, id, i ~/ 2, kit)
          ..setPosition(id, Spot(i.toDouble(), 0), 0);
      }
      e.start(1000);
      return e;
    }

    Set<String> seen(MatchEngine e, String id) => {
      for (final d in to(e.maps(), id).of('map').single['dots'] as List)
        (d as Json)['id'] as String,
    };

    test('never sends opponents unless the host turned them on', () {
      expect(seen(four(opponents: false), 'a'), {'b'});
      expect(seen(four(opponents: true), 'a'), {'b', 'c', 'd'});
    });

    test('is empty in solo with opponents off', () {
      final e = duel()
        ..setPosition('a', const Spot(0, 0), 0)
        ..setPosition('b', const Spot(1, 0), 0);
      expect(seen(e, 'a'), isEmpty);
    });
  });

  group('the end', () {
    test('comes when the time is up, and nobody can act after it', () {
      final e = duel(settings: const MatchSettings(minutes: 5));
      e.handle('a', shotAt(4, 5, part: 'head'), 2000);
      e.handle('a', shotAt(4, 5, part: 'head'), 2500);
      e.handle('a', shotAt(4, 5, part: 'head'), 3000);
      final out = e.tick(1000 + 5 * 60000);
      final end = to(out, 'a').of('end').single;
      expect([end['why'], end['winner'], end['best']], ['time', 0, 'a']);
      expect(e.handle('b', shotAt(0, 1), 400000), isEmpty);
    });

    test('comes at the score limit', () {
      final e = duel(settings: const MatchSettings(scoreLimit: 1));
      e.fighters['b']!.health = 1;
      final out = e.handle('a', shotAt(4, 5), 2000);
      expect(to(out, 'b').of('end').single['why'], 'limit');
    });

    test('is a draw when scores are level', () {
      final e = duel();
      expect(to(e.end('host'), 'a').of('end').single['winner'], isNull);
    });

    test('deletes outfits and positions', () {
      final e = duel()..setPosition('a', const Spot(0, 0), 0);
      e.end('host');
      expect(e.fighters['a']!.outfit, isNull);
      expect(e.fighters['a']!.spot, isNull);
    });
  });

  group('a dropped connection', () {
    test('keeps its place for 10 seconds and cannot be hit', () {
      final e = duel()..disconnected('b', 2000);
      e.handle('a', shotAt(4, 5), 2500);
      expect(e.fighters['b']!.health, 100);
      expect(e.alone(3000), 9000);
      expect(e.checkOpponents(11000), isEmpty);
      expect(e.reconnected('b', 11000), isNotNull);
      expect(e.alone(11000), isNull);
      expect(e.fighters['b']!.state, LifeState.eliminated);
    });

    test('is gone after that, which ends a 1v1', () {
      final e = duel()..disconnected('b', 2000);
      expect(e.reconnected('b', 12001), isNull);
      final out = e.checkOpponents(12001);
      expect(to(out, 'a').of('end').single['why'], 'left');
    });
  });
}
