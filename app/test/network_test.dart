import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/match/host_session.dart';
import 'package:zordar/match/match_engine.dart';
import 'package:zordar/match/player_session.dart';
import 'package:zordar/net/host_server.dart';
import 'package:zordar/net/join_code.dart';
import 'package:zordar/net/protocol.dart';
import 'package:zordar/net/secure_link.dart';
import 'package:zordar/net/typed_code.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/rules/teams.dart';

import 'helpers.dart';

Future<void> until(bool Function() done, {String? reason}) async {
  final w = Stopwatch()..start();
  while (!done()) {
    if (w.elapsedMilliseconds > 8000) fail('Timed out: ${reason ?? ''}');
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

/// A match in memory, with a clock the test moves by hand.
class Sim {
  Sim(this.settings) {
    host = HostSession(rules, settings, clock: () => time);
  }
  final MatchSettings settings;
  late final HostSession host;
  final players = <PlayerSession>[];
  int time = 1000;

  Future<void> pump() async {
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<PlayerSession> join(String name) async {
    final (a, b) = LocalLink.pair();
    host.connect(a);
    final p = PlayerSession(b, rules, clock: () => time)
      ..hello(name: name, colour: 0, kit: const [Gun.rifle, Gun.shotgun]);
    players.add(p);
    await pump();
    return p;
  }

  Future<void> pass(int ms) async {
    for (var t = 0; t < ms; t += 50) {
      time += 50;
      host.tick();
    }
    await pump();
  }

  Future<void> close() async {
    for (final p in players) {
      p.dispose();
    }
    await host.close();
  }
}

void main() {
  group('messages from other phones', () {
    test('are checked, and extra fields are dropped', () {
      expect(checkFromPlayer({'t': 'reload', 'x': 1}), {'t': 'reload'});
      expect(checkFromPlayer({'t': 'hit', 'damage': 100}), isNull);
      expect(checkFromPlayer({'t': 'nonsense'}), isNull);
      expect(checkFromPlayer('text'), isNull);
      expect(
        checkFromPlayer({'t': 'grenadeThrow', 'bearing': 0, 'distance': 900}),
        isNull,
      );
      expect(
        checkFromPlayer({
          't': 'shot',
          'part': 'tail',
          'at': 1,
          'outfit': null,
          'bearing': null,
          'distance': null,
        }),
        isNull,
      );
      expect(checkFromPlayer({'t': 'ping', 'c': double.nan}), isNull);
    });

    test('nicknames are tidied', () {
      expect(cleanName('  A\u202E\nsha  K '), 'Asha K');
      expect(cleanName('\u0000'), 'Player');
      expect(cleanName('x' * 40).length, 14);
    });
  });

  group('the join code', () {
    test('survives a round trip', () {
      final code = JoinCode(
        addresses: const ['192.168.43.1'],
        port: 4100,
        key: JoinCode.newKey(),
      );
      final back = JoinCode.parse(code.encode())!;
      expect(back.key, code.key);
      expect([back.addresses, back.port], [code.addresses, 4100]);
    });

    test('cannot point to the internet', () {
      const key = 'AAAAAAAAAAAAAAAAAAAAAA';
      expect(JoinCode.parse('ZORDAR:1:8.8.8.8:80:$key'), isNull);
      expect(JoinCode.parse('ZORDAR:1:example.com:80:$key'), isNull);
      expect(JoinCode.parse('https://example.com'), isNull);
      expect(JoinCode.parse('ZORDAR:1:10.0.0.2:80:$key'), isNotNull);
    });
  });

  group('the code to type', () {
    test('survives a round trip, however it is typed', () async {
      for (var i = 0; i < 200; i++) {
        final secret = TypedCode.newSecret();
        final c = TypedCode.of(
          '192.168.43.$i',
          TypedCode.firstPort + i % 16,
          secret,
        )!;
        expect(
          c.text,
          matches(r'^[0-9A-HJKMNP-TV-Z]{4}(-[0-9A-HJKMNP-TV-Z]{4}){2}$'),
        );
        final messy = c.text
            .toLowerCase()
            .replaceAll('-', ' ')
            .replaceAll('0', 'o');
        final back = TypedCode.read(messy)!;
        expect([back.host, back.port, back.secret], [c.host, c.port, secret]);
      }
    });

    test('notices a wrong letter and swapped letters', () {
      final text = TypedCode.of(
        '10.0.5.7',
        TypedCode.firstPort + 3,
        123456789012,
      )!.text;
      final s = text.replaceAll('-', '');
      var missed = 0, tried = 0;
      for (var i = 0; i < 12; i++) {
        for (final l in 'ABCDEFGHJKMNPQRSTVWXYZ0123456789'.split('')) {
          if (l == s[i]) continue;
          tried++;
          if (TypedCode.read(s.replaceRange(i, i + 1, l)) != null) missed++;
        }
      }
      expect(missed / tried, lessThan(.12));
      expect(TypedCode.read('ABCD'), isNull);
      expect(TypedCode.read(''), isNull);
    });

    test("finds the host on the guest's own network only", () async {
      final c = TypedCode.of('192.168.43.1', TypedCode.firstPort, 42)!;
      expect((await c.open(['192.168.43.77']))!.addresses, ['192.168.43.1']);
      expect(await c.open([]), isNull);
      expect(await c.open(['8.8.8.8']), isNull);
      final hall = TypedCode.of('10.20.19.200', TypedCode.firstPort, 42)!;
      expect((await hall.open(['10.20.17.3']))!.addresses, ['10.20.19.200']);
    });
  });

  group('over real sockets', () {
    late HostSession session;
    late HostServer server;

    setUp(() async {
      session = HostSession(rules, const MatchSettings())..run();
      server = await HostServer.start(session);
    });
    tearDown(() => server.stop());

    Future<PlayerSession> join(String name, {Uint8List? key}) async {
      final link = await connectToHost(
        JoinCode(
          addresses: const ['127.0.0.1'],
          port: server.port,
          key: key ?? server.key,
        ),
      );
      final p = PlayerSession(link, rules)
        ..hello(name: name, colour: 1, kit: const [Gun.sniper, Gun.smg]);
      addTearDown(p.dispose);
      return p;
    }

    test('two players join, and a hit arrives on the other phone', () async {
      final a = await join('Asha'), b = await join('Dev');
      await until(() => a.players.length == 2 && b.players.length == 2);
      a.sendOutfit(outfit(0, 1));
      b.sendOutfit(outfit(4, 5));
      await until(() => a.players.every((p) => p.scanned));
      expect(session.start(), isNull);
      await until(() => a.phase == PlayerPhase.playing && a.canFire);
      final hit = b.events.firstWhere((m) => m['t'] == 'hit');
      expect(a.fire(part: BodyPart.head, outfit: outfit(4, 5)), isTrue);
      expect((await hit)['damage'], 70);
      await until(() => a.canFire);
      a.fire(part: BodyPart.head, outfit: outfit(4, 5));
      await until(() => b.state == LifeState.eliminated);
      await until(() => a.teamScores[a.myTeam] == 1);
    });

    test('a typed code joins the match', () async {
      final text = TypedCode.read(
        (await server.code())?.typed ?? 'the test computer has no network',
      );
      if (text == null) return markTestSkipped('No network on this computer');
      final link = await connectToHost(
        JoinCode(
          addresses: const ['127.0.0.1'],
          port: text.port,
          key: (await text.open(['127.0.0.9']))!.key,
        ),
      );
      final p = PlayerSession(link, rules)
        ..hello(name: 'Tara', colour: 1, kit: const [Gun.sniper, Gun.smg]);
      addTearDown(p.dispose);
      await until(() => p.phase == PlayerPhase.lobby);
      expect(session.seats, hasLength(1));
    });

    test('every match has its own code, and players keep up', () async {
      final a = await join('Asha'), old = server.key;
      final keys = <Object?>[];
      a.events.listen((m) {
        if (m['t'] == 'code') keys.add(m['key']);
      });
      await until(() => a.phase == PlayerPhase.lobby);
      session.phase = HostPhase.results;
      await server.renew();
      session.again();
      await until(() => keys.isNotEmpty);
      expect(server.key, isNot(old));
      final code = JoinCode(
        addresses: const ['127.0.0.1'],
        port: server.port,
        key: old,
      ).withKey(keys.single! as String);
      expect(code.key, server.key);

      final late = await join('Eve', key: old);
      await until(() => late.lost);
      expect(session.seats, hasLength(1), reason: 'the old code is dead');
      final b = await join('Dev', key: code.key);
      await until(() => b.phase == PlayerPhase.lobby);
      expect(a.lost, isFalse);
    });

    test('the wrong key gets nowhere', () async {
      final p = await join('Eve', key: JoinCode.newKey());
      await until(() => p.lost);
      expect(session.seats, isEmpty);
    });

    test('random bytes do not disturb the host', () async {
      final r = Random(1);
      for (var i = 0; i < 5; i++) {
        final s = await Socket.connect('127.0.0.1', server.port);
        s.add(List.generate(500, (_) => r.nextInt(256)));
        unawaited(s.done.then((_) {}, onError: (_) {}));
      }
      final p = await join('Asha');
      await until(() => p.phase == PlayerPhase.lobby);
      expect(session.seats, hasLength(1));
    });

    test('the traffic cannot be read', () async {
      final received = <int>[];
      final fake = await ServerSocket.bind('127.0.0.1', 0);
      fake.listen((s) {
        s.add(List.filled(16, 7));
        s.listen(received.addAll, onError: (_) {});
      });
      final link = await connectToHost(
        JoinCode(
          addresses: const ['127.0.0.1'],
          port: fake.port,
          key: server.key,
        ),
      );
      link.send({'t': 'hello', 'name': 'SECRETNAME'});
      await until(() => received.length > 40);
      expect(String.fromCharCodes(received), isNot(contains('SECRETNAME')));
      await link.close();
      await fake.close();
    });
  });

  test('teams are random until the host arranges them', () async {
    final s = Sim(const MatchSettings(mode: GameMode.duo));
    for (var i = 0; i < 6; i++) {
      await s.join('P$i');
    }
    Map<String, int> teams() => {
      for (final x in s.host.seats.values) x.id: x.team,
    };
    expect(s.host.problem, isNull);

    // A guest cannot move anyone, whatever their phone sends.
    expect(checkFromPlayer({'t': 'team', 'team': 2}), isNull);

    // Every team is full, so moving does nothing and swapping works.
    final before = teams();
    final a = before.keys.first;
    final b = before.keys.firstWhere((k) => before[k] != before[a]);
    s.host.moveToTeam(a, before[b]!);
    expect(teams(), before);
    s.host.swapPlayers(a, b);
    await s.pump();
    final after = teams();
    expect([after[a], after[b]], [before[b], before[a]]);
    for (final p in s.players) {
      expect({for (final x in p.players) x.id: x.team}, after);
    }

    // From now on nobody is moved when others come and go.
    await s.join('Late');
    expect(teams()..remove('p6'), after);
    expect(teams()['p6'], 3);
    await s.players.last.leave();
    await s.pump();
    expect(teams(), after);

    s.host.shuffleTeams();
    final mixed = teams();
    expect(mixed, isNot(after));
    expect(s.host.start(), isNull);
    s.host
      ..shuffleTeams()
      ..swapPlayers(a, b)
      ..moveToTeam(a, 5);
    expect(teams(), mixed, reason: 'not once the match has begun');
    await s.close();
  });

  test('another version of the app is refused with a reason', () async {
    final host = HostSession(rules, const MatchSettings());
    final (a, b) = LocalLink.pair();
    host.connect(a);
    b.send({
      't': 'hello',
      'version': protocolVersion + 1,
      'name': 'Old',
      'colour': 0,
      'guns': ['rifle', 'smg'],
      'token': null,
    });
    expect(await b.messages.first, {'t': 'refuse', 'why': 'version'});
    await host.close();
  });

  test('a player who drops out can come back to the same place', () async {
    final s = Sim(const MatchSettings());
    final a = await s.join('Asha'), b = await s.join('Dev');
    s.host.start();
    await s.pass(4000);
    expect(b.phase, PlayerPhase.playing);
    final id = b.id;
    await s.host.seats[id]!.link!.close();
    await s.pump();
    expect(b.lost, isTrue);
    expect(s.host.engine!.fighters[id]!.connected, isFalse);
    await s.pass(5000);
    final (x, y) = LocalLink.pair();
    s.host.connect(x);
    b.resume(y);
    await s.pump();
    expect(b.id, id);
    expect(b.lost, isFalse);
    expect(s.host.engine!.fighters[id]!.connected, isTrue);
    expect(a.phase, PlayerPhase.playing);
    await s.close();
  });

  test('if the host leaves, the last scores are shown', () async {
    final s = Sim(const MatchSettings());
    await s.join('Asha');
    final b = await s.join('Dev');
    s.host.start();
    await s.pass(4000);
    await s.host.close();
    await s.pump();
    expect(b.lost, isTrue);
    b.giveUp();
    expect(b.phase, PlayerPhase.results);
    expect(b.result!.why, 'hostLeft');
    expect(b.result!.rows, hasLength(2));
    await s.close();
  });

  test('a host that falls silent is noticed, and shots stop', () async {
    final s = Sim(const MatchSettings());
    await s.join('Asha');
    final b = await s.join('Dev');
    s.host.start();
    await s.pass(4000);
    b.checkHost();
    expect(b.lost, isFalse);
    // The connection stays open, but nothing comes any more.
    for (var i = 0; i < 5; i++) {
      s.time += 700;
      b.checkHost();
    }
    expect(b.lost, isTrue);
    expect(b.endsIn, rules.connectionLost);
    expect(b.canFire, isFalse);
    s.time += 4000;
    expect(b.endsIn, rules.connectionLost - 4000);
    await s.close();
  });

  test('a phone that was asleep does not blame the host', () async {
    final s = Sim(const MatchSettings());
    await s.join('Asha');
    final b = await s.join('Dev');
    s.host.start();
    await s.pass(4000);
    s.time += 60000;
    b.checkHost();
    expect(b.lost, isFalse);
    await s.close();
  });

  test('a shot at nobody is answered on a guest too', () async {
    final s = Sim(const MatchSettings());
    await s.join('Asha');
    final b = await s.join('Dev');
    s.host.start();
    await s.pass(8000);
    final heard = <Object?>[];
    b.events.listen((m) => heard.add(m['why']));
    expect(b.fire(), isTrue);
    await s.pump();
    expect(heard, contains('nobody'));
    await s.close();
  });

  test('a face reaches only the attacker, and only if both share', () async {
    final s = Sim(const MatchSettings());
    final a = await s.join('A'), b = await s.join('B'), c = await s.join('C');
    for (final (i, p) in [a, b, c].indexed) {
      p.sendOutfit(outfit(i, i + 4));
    }
    s.host.start();
    await s.pass(4000);
    final faces = <String>[];
    for (final p in [a, c]) {
      p.events.listen((m) {
        if (m['t'] == 'face') faces.add(p.id!);
      });
    }
    b.sharing(true);
    a.fire(part: BodyPart.body, outfit: outfit(1, 5));
    await s.pump();
    b.sendFace(a.id!, 'x');
    await s.pump();
    expect(faces, isEmpty, reason: 'the attacker is not sharing');
    a.sharing(true);
    c.sharing(true);
    await s.pump();
    b
      ..sendFace(a.id!, 'x')
      ..sendFace(c.id!, 'x');
    await s.pump();
    expect(faces, [a.id]);
    await s.close();
  });

  for (final mode in GameMode.values) {
    test('12 simulated players finish a ${mode.label} match', () async {
      final r = Random(mode.index);
      final s = Sim(MatchSettings(mode: mode, minutes: 5, showOpponents: true));
      for (var i = 0; i < 12; i++) {
        final p = await s.join('Player $i');
        p.sendOutfit(outfit(i, (i * 5 + 2) % 12));
      }
      expect(s.host.seats, hasLength(12));
      expect(s.host.problem, isNull);
      expect(s.host.start(), isNull);
      await s.pass(3600);
      expect(s.players.every((p) => p.phase == PlayerPhase.playing), isTrue);

      var guard = 0;
      while (s.players.first.phase == PlayerPhase.playing) {
        if (++guard > 5000) fail('The match never ended');
        for (final p in s.players) {
          p.position(
            x: r.nextDouble() * 10,
            y: r.nextDouble() * 10,
            accuracy: 1,
            heading: r.nextDouble() * 360,
          );
          final foe = r.nextInt(12);
          switch (r.nextInt(12)) {
            case 0:
              p.reload();
            case 1:
              p.swap();
            case 2:
              p.heal();
            case 3:
              p.aimGrenade();
            case 4:
              p.throwGrenade(r.nextDouble() * 360, 3);
            case 5:
              p.pickup(outfit: outfit(foe, (foe * 5 + 2) % 12), distance: 1);
            case 6 when r.nextInt(10) == 0:
              p.stepOut();
            case 7:
              p.stepIn();
            default:
              p.fire(
                part: BodyPart.values[r.nextInt(6)],
                outfit: outfit(foe, (foe * 5 + 2) % 12),
                distance: 2,
              );
          }
        }
        await s.pass(300);
        for (final f in s.host.engine!.fighters.values) {
          expect(f.health, inInclusiveRange(0, rules.health));
          expect(f.heals, inInclusiveRange(0, rules.maxHeals));
          expect(f.grenades, inInclusiveRange(0, rules.maxGrenades));
          expect(f.hits, lessThanOrEqualTo(f.shots));
          expect(f.guns.toSet(), hasLength(2));
        }
      }
      // Every phone shows the same result.
      final first = s.players.first.result!;
      expect(first.why, 'time');
      expect(first.rows, hasLength(12));
      expect(first.rows.fold(0, (n, p) => n + p.kills), greaterThan(0));
      expect(first.teams.length, Teams.count(rules, mode, 12));
      for (final p in s.players) {
        expect(p.result!.teams, first.teams);
        expect(p.result!.winner, first.winner);
      }
      await s.close();
    });
  }
}
