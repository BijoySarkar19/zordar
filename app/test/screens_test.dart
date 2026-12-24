import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/game.dart';
import 'package:zordar/main.dart';
import 'package:zordar/match/host_session.dart';
import 'package:zordar/match/match_controller.dart';
import 'package:zordar/match/match_engine.dart';
import 'package:zordar/match/player_session.dart';
import 'package:zordar/match/target_resolver.dart';
import 'package:zordar/net/host_server.dart';
import 'package:zordar/net/join_code.dart';
import 'package:zordar/net/secure_link.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/screens/editor.dart';
import 'package:zordar/screens/match_effects.dart';
import 'package:zordar/screens/match_flow.dart';
import 'package:zordar/screens/match_screen.dart';
import 'package:zordar/store.dart';
import 'package:zordar/ui/hud_art.dart';
import 'package:zordar/ui/hud_layout.dart';
import 'package:zordar/ui/panel.dart';
import 'package:zordar/vision/aim.dart';
import 'package:zordar/vision/native.dart';

import 'helpers.dart';

class FakePhone extends Phone {
  final _events = StreamController<PhoneEvent>.broadcast(sync: true);
  final List<String> sounds = [];
  final List<CameraPlan> plans = [];
  final List<bool> recordings = [];
  CameraFacts facts = const CameraFacts(both: true, front: true, record: true);
  int stops = 0;

  @override
  Stream<PhoneEvent> get events => _events.stream;
  void say(PhoneEvent e) => _events.add(e);
  @override
  Future<void> sound(String id, double volume, double rate) async =>
      sounds.add(id);
  @override
  Future<CameraFacts> camera(CameraPlan plan) async {
    plans.add(plan);
    return CameraFacts(
      both: facts.both,
      front: facts.front,
      record: facts.record && plan.record,
    );
  }

  @override
  Future<void> cameraStop() async => stops++;
  @override
  Future<void> recordStart({required bool mic}) async => recordings.add(true);
  final List<Uint8List> overlays = [];
  @override
  Future<void> overlay(Uint8List rgba, int width, int height) async =>
      overlays.add(rgba);
}

const sizes = {
  'small': Size(640, 320),
  'phone': Size(844, 390),
  'tablet': Size(1280, 800),
};

/// Any small picture will do for a face.
final _face = File('assets/art/wordmark.png').readAsBytesSync();

late FakePhone phone;
final _shot = GlobalKey();

Game newGame({bool ready = true}) {
  phone = FakePhone();
  final store = Store(rules, null)
    ..ready = ready
    ..name = 'Asha'
    ..colour = 3;
  return Game(
    rules: rules,
    store: store,
    phone: phone,
    info: const PhoneInfo(recording: true, models: ['lite', 'full']),
  );
}

Future<void> open(WidgetTester t, Game game, Size size) async {
  t.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(RepaintBoundary(key: _shot, child: ZordarApp(game)));
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    // Vector pictures load on their own time.
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  await wait(t, 1400);
}

/// The Home screen never stops moving, so pumpAndSettle cannot be used.
Future<void> wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Lets the host's real timers run, then draws.
Future<void> live(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 50) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Saves a picture when SHOTS names a folder. Used to look at the design.
Future<void> shoot(WidgetTester t, String name) async {
  final folder = Platform.environment['SHOTS'];
  if (folder == null) return;
  await t.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 80));
  });
  await t.pump();
  await t.runAsync(() async {
    final b =
        _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$folder/$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    for (final f in ['Unbounded', 'Archivo']) {
      final bytes = File('assets/fonts/$f.ttf').readAsBytesSync();
      await (FontLoader(f)..addFont(
            Future.value(ByteData.sublistView(Uint8List.fromList(bytes))),
          ))
          .load();
    }
  });

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('every menu fits a $name screen', (t) async {
      await open(t, newGame(), size);
      await shoot(t, '$name-home');
      Future<void> visit(String title, String file) async {
        await t.tap(find.text(title).first);
        await wait(t, 1300);
        await shoot(t, '$name-$file');
        if (find.bySemanticsLabel('Back').evaluate().isEmpty) {
          await t.tap(find.text('Save'));
          await wait(t, 700);
        } else {
          await t.tap(find.bySemanticsLabel('Back').last);
        }
        await wait(t, 700);
        expect(find.text('Start a match').hitTestable(), findsOneWidget);
      }

      await visit('Host', 'host');
      await visit('Join', 'join');
      await visit('Change', 'kit');
      await visit('Buttons', 'editor');
      await visit('Practice', 'practice');
      await visit('Videos', 'videos');
      await visit('Scores', 'scores');
      await visit('Safety', 'safety');
      await visit('Help', 'help');
      await visit('Asha', 'profile');
      await t.tap(find.bySemanticsLabel('Settings'));
      await wait(t, 1300);
      await shoot(t, '$name-settings');
    });
  }

  testWidgets('first launch asks each thing once, then opens Home', (t) async {
    final game = newGame(ready: false);
    await open(t, game, sizes['phone']!);
    await shoot(t, 'first-1');
    await t.enterText(find.byType(TextField), 'Rohan');
    Future<void> tap(String text) async {
      await t.ensureVisible(find.text(text).last);
      await t.tap(find.text(text).last);
      await wait(t, 1000);
    }

    await tap('Next');
    await shoot(t, 'first-2');
    await tap('Allow the camera');
    await tap('Keep it off');
    await tap('OK');
    await tap('Skip');
    await shoot(t, 'first-6');
    await tap('Skip');
    expect(game.store.ready, isTrue);
    expect(game.store.name, 'Rohan');
    expect(game.store.faceSharing, isFalse);
    expect(find.text('Start a match'), findsOneWidget);
  });

  testWidgets('practice counts hits and keeps the best', (t) async {
    final game = newGame();
    await open(t, game, sizes['phone']!);
    await t.tap(find.text('Practice'));
    await wait(t, 900);
    await t.tap(find.text('Start'));
    await wait(t, 400);
    for (var i = 0; i < 5; i++) {
      await t.tap(find.bySemanticsLabel('Target'));
      await wait(t, 300);
    }
    await shoot(t, 'practice-on');
    await wait(t, 14500);
    expect(game.store.practiceBest, 5);
    expect(find.text('Play again'), findsOneWidget);
    await shoot(t, 'practice-done');
  });

  testWidgets('the editor moves, resizes and saves', (t) async {
    final game = newGame();
    await open(t, game, sizes['phone']!);
    await t.tap(find.text('Buttons'));
    await wait(t, 700);
    final before = game.store.hud[HudItem.reload].x;
    await t.drag(
      find.descendant(
        of: find.byType(EditorScreen),
        matching: find.bySemanticsLabel('Reload'),
      ),
      const Offset(-150, -40),
    );
    await wait(t, 400);
    expect(find.text('Reload'), findsOneWidget);
    expect(game.store.hud[HudItem.reload].x, before, reason: 'not saved yet');
    await shoot(t, 'editor-moved');
    await t.tap(find.text('Save'));
    await wait(t, 1200);
    expect(game.store.hud[HudItem.reload].x, lessThan(before - 10));
    expect(find.byType(EditorScreen), findsNothing);
  });

  testWidgets('a match runs from lobby to results', (t) async {
    final game = newGame();
    game.store.settings = game.store.settings.copy(
      mode: GameMode.solo,
      minutes: 5,
      showOpponents: true,
    );
    await open(t, game, sizes['phone']!);
    late MatchController c;
    late PlayerSession rohan;
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      final (a, b) = LocalLink.pair();
      c.host!.connect(a);
      rohan = PlayerSession(b, rules)
        ..hello(name: 'Rohan', colour: 0, kit: const [Gun.sniper, Gun.shotgun]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await shoot(t, 'match-lobby');
    expect(find.text('Rohan'), findsOneWidget);
    await t.tap(find.text('Start match'));
    await live(t, 900);
    await shoot(t, 'match-countdown');
    expect(phone.plans, isNotEmpty);
    expect(phone.plans.last.front, FrontCamera.off);
    await live(t, 7200);
    expect(c.session.phase, PlayerPhase.playing);
    expect(c.session.state, LifeState.alive);
    expect(find.bySemanticsLabel('Fire'), findsOneWidget);

    // Someone stands in the crosshair.
    phone
      ..say(const AimMoved(0, 0, 90))
      ..say(
        PeopleSeen(Frame(people: [_standing()], yaw: 0, pitch: 0), light: 1),
      );
    await t.pump();
    expect(c.locked.value, BodyPart.body);
    await t.tap(find.bySemanticsLabel('Fire'));
    await live(t, 150);
    expect(phone.sounds, contains('rifle'));
    expect(c.session.ammo.first, 23);
    expect(rohan.health, 80, reason: 'the host gave body damage');
    expect(game.log.shots.single.damage, 20);
    await shoot(t, 'match-hit');

    rohan.fire(part: BodyPart.body);
    await live(t, 200);
    expect(c.session.health, 50);
    await shoot(t, 'match-hurt');

    await t.tap(find.bySemanticsLabel(RegExp('^Grenade')));
    phone.say(const AimMoved(0, -24, 90));
    await live(t, 300);
    expect(c.session.state, LifeState.aimingGrenade);
    await shoot(t, 'match-grenade');
    await t.tap(find.bySemanticsLabel('Cancel the grenade'));
    await live(t, 200);
    expect(c.session.grenades, 1);

    await t.tap(find.bySemanticsLabel('Turn the front camera on'));
    await live(t, 200);
    expect(phone.plans.last.front, FrontCamera.both);
    await t.tap(find.bySemanticsLabel('Turn the front camera off'));
    await live(t, 200);
    expect(phone.plans.last.front, FrontCamera.off);
    expect(c.showFaceBox, isFalse);

    await t.tap(find.bySemanticsLabel('Turn the front camera on'));
    await live(t, 200);
    phone.say(FaceSeen(_face));
    await t.tap(find.bySemanticsLabel('Record'));
    await live(t, 600);
    expect(phone.recordings, [true]);
    expect(phone.plans.last.front, FrontCamera.both);
    expect(phone.plans.last.record, isTrue);
    expect(find.text('You are recording'), findsOneWidget);
    expect(phone.overlays, isNotEmpty);
    rohan.recording(true);
    await live(t, 200);
    expect(find.text('You and Rohan are recording'), findsOneWidget);
    await shoot(t, 'match-recording');
    rohan.recording(false);
    await t.tap(find.bySemanticsLabel('Stop recording'));
    await live(t, 200);
    expect(find.textContaining('recording'), findsNothing);

    await t.tap(find.bySemanticsLabel('Step out'));
    await live(t, 300);
    await shoot(t, 'match-out');
    await t.tap(find.text('End for everyone'));
    await live(t, 900);
    await shoot(t, 'match-results');
    expect(find.text('Draw'), findsOneWidget);
    expect(find.byType(MatchScreen), findsNothing);
    expect(game.store.matches, hasLength(1));
    await t.tap(find.text('Play again'));
    await live(t, 700);
    expect(c.session.phase, PlayerPhase.lobby);

    nav.pop();
    await live(t, 900);
    await t.runAsync(() async => rohan.dispose());
    await wait(t, 3000);
  });

  testWidgets('a headshot splashes, and being out is clear without words', (
    t,
  ) async {
    final game = newGame();
    game.store.settings = game.store.settings.copy(
      mode: GameMode.solo,
      scoreLimit: () => 30,
    );
    await open(t, game, sizes['phone']!);
    late MatchController c;
    late PlayerSession rohan;
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      final (a, b) = LocalLink.pair();
      c.host!.connect(a);
      rohan = PlayerSession(b, rules)
        ..hello(name: 'Rohan', colour: 0, kit: const [Gun.sniper, Gun.shotgun]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await t.tap(find.text('Start match'));
    await live(t, 8100);
    expect(c.session.state, LifeState.alive);

    // Rohan's face is in the crosshair.
    void look() => phone
      ..say(const AimMoved(0, 0, 90))
      ..say(
        PeopleSeen(
          Frame(people: [_standing().moved(0, .3)], yaw: 0, pitch: 0),
          light: 1,
        ),
      );
    look();
    expect(c.locked.value, BodyPart.head);
    final head = c.headNear(Offset.zero, 844)!;
    expect(head.at.distance, lessThan(1));
    expect(head.radius, greaterThan(10));
    await t.tap(find.bySemanticsLabel('Fire'));
    await live(t, 200);
    expect(rohan.health, 60);
    expect(phone.sounds, contains('hit_head'));
    await shoot(t, 'match-headshot');

    // The button is held: the rifle goes on until Rohan is out.
    look();
    final hold = await t.startGesture(
      t.getCenter(find.bySemanticsLabel('Fire')),
    );
    await live(t, 500);
    await hold.up();
    expect(rohan.state, LifeState.eliminated);
    // A skull tells it to the winner, for a moment, with the name.
    final skull = find.bySemanticsLabel('You eliminated Rohan');
    expect(skull, findsOneWidget);
    await shoot(t, 'match-kill');
    expect(c.session.kills.single.gun, 'rifle');
    expect(rohan.kills.single.by.name, 'Asha');
    await live(t, 1700);
    expect(skull, findsNothing);
    await live(t, 3700);
    while (rohan.state != LifeState.alive) {
      await live(t, 100);
    }

    // Now Rohan wins one, while this player's finger is on the button.
    phone.say(const PeopleSeen(Frame(people: [], yaw: 0, pitch: 0), light: 1));
    rohan.fire(part: BodyPart.head);
    await live(t, 1800);
    final held = await t.startGesture(
      t.getCenter(find.bySemanticsLabel('Fire')),
    );
    rohan.fire(part: BodyPart.head);
    await live(t, 300);
    expect(c.session.state, LifeState.eliminated);
    expect(find.byType(DeathScene), findsOneWidget);
    expect(find.bySemanticsLabel('Fire'), findsNothing);
    expect(find.bySemanticsLabel('Step out'), findsOneWidget);
    await shoot(t, 'match-death-1');
    await held.up();
    await live(t, 400);
    await shoot(t, 'match-death-2');
    await live(t, 1500);
    await shoot(t, 'match-death-3');

    final list = find.bySemanticsLabel('Show all 2 eliminations');
    await t.tap(list);
    await live(t, 100);
    expect(find.text('2 so far'), findsOneWidget);
    await t.tap(find.text('2 so far'));
    await live(t, 100);
    expect(list, findsOneWidget);

    // A long match: only the number stays, and a tap opens all of them.
    final (me, other) = (c.session.kills[0].by, c.session.kills[0].to);
    c.session.kills = [
      for (var i = 0; i < 30; i++)
        Kill(
          i.isEven ? me : other,
          i.isEven ? other : me,
          const ['rifle', 'smg', 'shotgun', 'sniper', 'grenade'][i % 5],
        ),
    ];
    await live(t, 3500);
    expect(c.session.state, LifeState.protected);
    expect(find.byType(DeathScene), findsNothing);
    final shots = c.session.ammo.first;
    await live(t, 3300);
    expect(c.session.state, LifeState.alive);
    expect(c.session.ammo.first, shots, reason: 'the old press is over');
    await shoot(t, 'match-list-short');
    await t.tap(find.bySemanticsLabel('Show all 30 eliminations'));
    await live(t, 200);
    await shoot(t, 'match-list-all');
    await t.drag(find.text('30 so far'), const Offset(0, -5));
    nav.pop();
    await live(t, 900);
    await t.runAsync(() async => rohan.dispose());
    await wait(t, 3000);
  });

  test('a button that is of no use now is not in the way', () {
    const full = HudData();
    expect(full.hides(HudItem.heal), isTrue);
    expect(full.hides(HudItem.reload), isTrue);
    expect(full.hides(HudItem.grenade), isFalse);
    expect(full.hides(HudItem.stepOut), isFalse);
    const hurt = HudData(health: 60, ammo: (23, 30), grenades: 0);
    expect(hurt.hides(HudItem.heal), isFalse);
    expect(hurt.hides(HudItem.reload), isFalse);
    expect(hurt.hides(HudItem.grenade), isTrue);
    expect(const HudData(health: 60, heals: 0).hides(HudItem.heal), isTrue);
    expect(const HudData(healing: .5, heals: 0).hides(HudItem.heal), isFalse);
    const out = HudData(out: true, health: 0);
    expect(out.hides(HudItem.fire), isTrue);
    expect(out.hides(HudItem.stepOut), isFalse);
  });

  testWidgets('holding fire reloads an empty magazine and goes on', (t) async {
    final game = newGame();
    game.store.kit = [Gun.rifle, Gun.shotgun];
    game.store.settings = game.store.settings.copy(mode: GameMode.solo);
    await open(t, game, sizes['phone']!);
    late MatchController c;
    late PlayerSession rohan;
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      final (a, b) = LocalLink.pair();
      c.host!.connect(a);
      rohan = PlayerSession(b, rules)
        ..hello(name: 'Rohan', colour: 0, kit: const [Gun.sniper, Gun.shotgun]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await t.tap(find.text('Start match'));
    await live(t, 8100);
    expect(c.session.state, LifeState.alive);
    int reloads() => phone.sounds.where((s) => s == 'reload').length;
    int shots() => c.host!.engine!.fighters[c.session.id]!.shots;

    final fire = find.bySemanticsLabel('Fire');
    final held = await t.startGesture(t.getCenter(fire));
    for (var i = 0; i < 100 && !c.session.reloading; i++) {
      await live(t, 100);
    }
    expect(c.session.reloading, isTrue, reason: 'nobody pressed Reload');
    expect(shots(), 24);
    expect(reloads(), 1);
    await live(t, 2900);
    expect(shots(), greaterThan(25), reason: 'the button is still held');
    expect(reloads(), 1);
    await held.up();
    await live(t, 200);
    final after = shots();
    await live(t, 500);
    expect(shots(), after);

    // By hand, with bullets left.
    expect(c.session.ammo.first, inExclusiveRange(0, 24));
    await t.tap(find.bySemanticsLabel('Reload').first);
    await live(t, 2200);
    expect(c.session.ammo.first, 24);
    expect(reloads(), 2);

    // A shotgun fires once however long it is held, and is then pumped.
    await t.tap(find.bySemanticsLabel('Swap guns'));
    await live(t, 300);
    expect(c.session.gun, Gun.shotgun);
    final before = shots();
    final press = await t.startGesture(t.getCenter(fire));
    await live(t, 600);
    expect(phone.sounds, contains('pump'));
    await press.up();
    await t.tap(fire);
    await live(t, 100);
    expect(shots(), before + 1, reason: 'not pumped yet');
    await live(t, 500);
    await t.tap(fire);
    await live(t, 150);
    expect(shots(), before + 2);
    nav.pop();
    await live(t, 900);
    await t.runAsync(() async => rohan.dispose());
    await wait(t, 3000);
  });

  testWidgets('a guest who loses the host sees a countdown, then the scores', (
    t,
  ) async {
    final game = newGame();
    await open(t, game, sizes['phone']!);
    late HostServer server;
    late MatchController c;
    final host = HostSession(
      rules,
      const MatchSettings(mode: GameMode.solo, minutes: 5),
    )..run();
    await t.runAsync(() async {
      server = await HostServer.start(host);
      final (a, b) = LocalLink.pair();
      host.connect(a);
      PlayerSession(
        b,
        rules,
      ).hello(name: 'Rohan', colour: 0, kit: const [Gun.rifle, Gun.smg]);
      c = await MatchController.asGuest(
        game,
        JoinCode(addresses: ['127.0.0.1'], port: server.port, key: server.key),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    expect(host.start(), isNull);
    await live(t, 4500);
    expect(c.session.phase, PlayerPhase.playing);
    expect(c.endsIn, isNull);
    await t.runAsync(() => server.stop());
    await live(t, 1500);
    expect(find.text('Host lost'), findsOneWidget);
    expect(c.endsIn, inInclusiveRange(7, 10));
    expect(find.text('${c.endsIn}'), findsOneWidget);
    await shoot(t, 'match-host-lost');
    await live(t, 6000);
    expect(c.session.phase, PlayerPhase.playing);
    await live(t, 4500);
    expect(c.session.phase, PlayerPhase.results);
    expect(c.session.result!.why, 'hostLeft');
    nav.pop();
    await wait(t, 3000);
  });

  testWidgets('a guest sees the teams but cannot change them', (t) async {
    final game = newGame();
    await open(t, game, sizes['small phone'] ?? sizes['phone']!);
    late HostServer server;
    late MatchController c;
    final host = HostSession(rules, const MatchSettings(mode: GameMode.duo))
      ..run();
    await t.runAsync(() async {
      server = await HostServer.start(host);
      for (final n in ['Rohan', 'Meera', 'Kabir']) {
        final (a, b) = LocalLink.pair();
        host.connect(a);
        PlayerSession(
          b,
          rules,
        ).hello(name: n, colour: 0, kit: const [Gun.rifle, Gun.smg]);
      }
      c = await MatchController.asGuest(
        game,
        JoinCode(addresses: ['127.0.0.1'], port: server.port, key: server.key),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await shoot(t, 'lobby-guest');
    expect(find.textContaining('Only the host can change'), findsOneWidget);
    expect(find.text('Shuffle'), findsNothing);
    List<int> teams() => [for (final s in host.seats.values) s.team];
    final before = teams();
    for (final what in ['Team 1', 'Team 2', 'Meera']) {
      await t.ensureVisible(find.text(what));
      await t.tap(find.text(what), warnIfMissed: false);
      await live(t, 100);
    }
    expect(teams(), before);
    await t.runAsync(() => server.stop());
    nav.pop();
    await wait(t, 3000);
  });

  testWidgets('Back asks before it closes the game', (t) async {
    await open(t, newGame(), sizes['small']!);
    final asked = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        asked.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await t.binding.handlePopRoute();
    await wait(t, 600);
    expect(find.text('Quit ZORDAR?'), findsOneWidget);
    await shoot(t, 'quit');
    await t.tap(find.text('Cancel'));
    await wait(t, 600);
    expect(find.text('Quit ZORDAR?'), findsNothing);
    expect(asked, isNot(contains('SystemNavigator.pop')));

    await t.binding.handlePopRoute();
    await wait(t, 600);
    await t.binding.handlePopRoute();
    await wait(t, 600);
    expect(find.text('Quit ZORDAR?'), findsNothing, reason: 'Back cancels');

    // An open panel closes without a question.
    await t.tap(find.text('Safety'));
    await wait(t, 900);
    await t.binding.handlePopRoute();
    await wait(t, 700);
    expect(find.text('Quit ZORDAR?'), findsNothing);

    await t.binding.handlePopRoute();
    await wait(t, 600);
    await t.tap(find.text('Quit'));
    await wait(t, 600);
    expect(asked, contains('SystemNavigator.pop'));
  });

  testWidgets('Back asks before it leaves a lobby or a match', (t) async {
    final game = newGame();
    game.store.settings = game.store.settings.copy(mode: GameMode.solo);
    await open(t, game, sizes['small']!);
    late MatchController c;
    late PlayerSession rohan;
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      final (a, b) = LocalLink.pair();
      c.host!.connect(a);
      rohan = PlayerSession(b, rules)
        ..hello(name: 'Rohan', colour: 0, kit: const [Gun.sniper, Gun.shotgun]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    c.code = JoinCode(
      addresses: const ['192.168.43.1'],
      port: 28600,
      key: JoinCode.newKey(),
      typed: 'K7PX-3MQD-9T2A',
    );
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    expect(find.text('K7PX-3MQD-9T2A'), findsOneWidget);
    await shoot(t, 'lobby-code');
    await t.tap(find.bySemanticsLabel('Back').last);
    await live(t, 600);
    expect(find.text('Leave the lobby?'), findsOneWidget);
    await shoot(t, 'lobby-leave');

    // The match starts while the question is open.
    expect(c.host!.start(), isNull);
    await live(t, 700);
    expect(find.text('Leave the lobby?'), findsNothing);
    expect(find.byType(MatchScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await live(t, 600);
    expect(find.text('Quit this match?'), findsOneWidget);
    await shoot(t, 'match-quit');
    await t.tap(find.text('Cancel'));
    await live(t, 400);
    expect(find.byType(MatchScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await live(t, 600);
    await t.tap(find.text('Quit'));
    await live(t, 900);
    expect(find.byType(MatchScreen), findsNothing);
    expect(find.text('Start a match'), findsOneWidget);
    await t.runAsync(() async => rohan.dispose());
    await wait(t, 3000);
  });

  testWidgets('a code can be typed instead of scanned', (t) async {
    await open(t, newGame(), sizes['small']!);
    await t.tap(find.text('Join'));
    await wait(t, 900);
    await t.tap(find.text('Type the code instead'));
    await wait(t, 500);
    await t.enterText(find.byType(TextField), 'k7px3mqd9t2');
    await wait(t, 300);
    expect(find.text('K7PX-3MQD-9T2'), findsOneWidget);
    await shoot(t, 'join-typing');
    await t.ensureVisible(find.text('Join').last);
    await t.tap(find.text('Join').last);
    await wait(t, 300);
    expect(find.text('The code has 12 letters and numbers.'), findsOneWidget);
  });

  testWidgets('a detector that cannot start says so', (t) async {
    final game = newGame();
    await open(t, game, sizes['phone']!);
    late MatchController c;
    await t.runAsync(() async => c = await MatchController.asHost(game));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await t.tap(find.text('Scan outfit'));
    await live(t, 700);
    phone.say(const CameraBroke());
    await live(t, 200);
    expect(find.text(CameraBroke.text), findsOneWidget);
    await t.tap(find.text('Not now'));
    await live(t, 600);
    nav.pop();
    await live(t, 700);
    await wait(t, 3000);
  });

  testWidgets('scanning with the front camera, or not at all', (t) async {
    final game = newGame();
    game.store.settings = game.store.settings.copy(mode: GameMode.solo);
    await open(t, game, sizes['phone']!);
    late MatchController c;
    late PlayerSession guest;
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      final (a, b) = LocalLink.pair();
      c.host!.connect(a);
      guest = PlayerSession(b, rules)
        ..hello(name: 'Rohan', colour: 1, kit: const [Gun.rifle, Gun.smg]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 900);
    await t.tap(find.text('Scan outfit'));
    await live(t, 700);
    expect(phone.plans.last.front, FrontCamera.off);
    await shoot(t, 'scan-back');
    await t.ensureVisible(find.text('Use the front camera'));
    await t.tap(find.text('Use the front camera'));
    await live(t, 300);
    expect(phone.plans.last.front, FrontCamera.scan);
    await shoot(t, 'scan-front');
    // Somebody whose clothes are hidden does not count.
    final bare = Person(_standing().points, List.filled(Outfit.length, 0));
    for (var i = 0; i < 15; i++) {
      phone.say(PeopleSeen(Frame(people: [bare])));
    }
    await live(t, 100);
    expect(find.text('Got it'), findsNothing);
    for (var i = 0; i < 12; i++) {
      phone.say(PeopleSeen(Frame(people: [_standing()])));
    }
    await live(t, 200);
    expect(find.text('Got it'), findsOneWidget);
    await live(t, 1600);
    expect(find.text('Outfit scanned'), findsOneWidget);
    expect(phone.stops, greaterThan(0));

    // The other player did not scan, and the match still starts.
    expect(c.session.players.map((p) => p.scanned), [true, false]);
    final code = c.code?.encode();
    await t.tap(find.text('Start match'));
    await live(t, 4200);
    expect(c.session.phase, PlayerPhase.playing);
    c.host!.endMatch();
    await live(t, 1500);
    await t.runAsync(c.playAgain);
    await live(t, 900);
    expect(c.session.phase, PlayerPhase.lobby);
    if (code != null) expect(c.code!.encode(), isNot(code));
    guest.dispose();
    nav.popUntil((r) => r.isFirst);
    await live(t, 700);
    await wait(t, 3000);
  });

  testWidgets('only the host moves players between squads', (t) async {
    final game = newGame();
    await open(t, game, sizes['phone']!);
    late MatchController c;
    final others = <PlayerSession>[];
    await t.runAsync(() async {
      c = await MatchController.asHost(game);
      for (final n in ['Rohan', 'Meera', 'Kabir', 'Tara', 'Dev', 'Priya']) {
        final (a, b) = LocalLink.pair();
        c.host!.connect(a);
        others.add(
          PlayerSession(b, rules)..hello(
            name: n,
            colour: others.length % 5,
            kit: const [Gun.rifle, Gun.smg],
          ),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    unawaited(nav.push(FadeRoute<void>((_) => MatchFlow(c))));
    await live(t, 1000);
    await shoot(t, 'lobby-squad');
    int team(String name) =>
        c.session.players.firstWhere((p) => p.name == name).team;
    final from = team('Meera');
    await t.ensureVisible(find.text('Meera'));
    await t.tap(find.text('Meera'));
    await live(t, 300);
    expect(find.textContaining('Moving Meera'), findsOneWidget);
    await t.ensureVisible(find.text('Team 3'));
    await live(t, 100);
    await shoot(t, 'lobby-moving');
    await t.tap(find.text('Team 3'));
    await live(t, 300);
    expect(team('Meera'), 2);

    // Tapping two players in different teams swaps them.
    final other = c.session.players.firstWhere((p) => p.team == from);
    await t.ensureVisible(find.text('Meera'));
    await t.tap(find.text('Meera'));
    await live(t, 200);
    await t.ensureVisible(find.text(other.name));
    await t.tap(find.text(other.name));
    await live(t, 300);
    expect([team('Meera'), team(other.name)], [from, 2]);
    expect(find.textContaining('Tap a player to move'), findsOneWidget);

    await t.ensureVisible(find.text('Shuffle'));
    await t.tap(find.text('Shuffle'));
    await live(t, 300);
    expect(c.session.players.map((p) => p.team).toSet(), {0, 1});
    expect(c.host!.phase, HostPhase.lobby);
    nav.pop();
    await live(t, 700);
    await t.runAsync(() async {
      for (final o in others) {
        o.dispose();
      }
    });
    await wait(t, 3000);
  });
}

/// A person who fills the middle of the picture.
Person _standing() {
  final p = List<double>.filled(Joint.count * 3, 0);
  void at(int j, double x, double y) {
    p[j * 3] = x;
    p[j * 3 + 1] = y;
    p[j * 3 + 2] = .9;
  }

  at(Joint.nose, .5, .2);
  at(Joint.leftShoulder, .56, .35);
  at(Joint.rightShoulder, .44, .35);
  at(Joint.leftHip, .54, .62);
  at(Joint.rightHip, .46, .62);
  return Person(p, outfit(3, 7));
}
