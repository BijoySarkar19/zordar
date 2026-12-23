// Runs on an emulator or a real phone, with the real camera, sensors, sounds
// and recorder. It proves that they start and answer, not that aiming is good.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zordar/game.dart';
import 'package:zordar/main.dart';
import 'package:zordar/match/match_controller.dart';
import 'package:zordar/match/player_session.dart';
import 'package:zordar/net/host_server.dart';
import 'package:zordar/net/join_code.dart';
import 'package:zordar/net/typed_code.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/store.dart';
import 'package:zordar/vision/native.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final phone = NativePhone();

  // The usual 30 seconds is too short: a busy emulator needs that long to save a
  // video, and some steps below may wait for a minute.
  const slow = Timeout(Duration(minutes: 2));

  Future<T> next<T extends PhoneEvent>([int seconds = 40]) => phone.events
      .where((e) => e is T)
      .cast<T>()
      .first
      .timeout(Duration(seconds: seconds));

  test('the phone describes itself', () async {
    final info = await phone.info();
    expect(info.memory, greaterThan(500));
    expect(info.folder, isNotEmpty);
    final stats = await phone.stats();
    expect(stats.memory, greaterThan(20));
    expect(await phone.permission('camera'), 'granted');
  }, timeout: slow);

  test('sounds, vibration and sensors answer', () async {
    for (final id in ['rifle', 'blast', 'tap']) {
      await phone.sound(id, 1, 1);
    }
    await phone.vibrate(20);
    await phone.awake(true);
    final moved = next<AimMoved>();
    await phone.sensors(on: true);
    final aim = await moved;
    expect(aim.pitch, inInclusiveRange(-90, 90));
    await phone.sensors(on: false);
  }, timeout: slow);

  test('the camera finds people with both models', () async {
    for (final model in (await phone.info()).models) {
      final seen = next<PeopleSeen>(60);
      final facts = await phone.camera(CameraPlan(model: model, width: 320));
      expect(facts.across, inInclusiveRange(30, 120));
      final e = await seen;
      expect(e.frame.aspect, greaterThan(1), reason: 'the picture is level');
      // ignore: avoid_print
      print('$model: ${e.took} ms on this device');
    }
    expect(await phone.zoom(2), inInclusiveRange(1, 2));
    await phone.cameraStop();
  }, timeout: slow);

  test('the front camera gives a small picture', () async {
    final face = next<FaceSeen>();
    final facts = await phone.camera(
      const CameraPlan(back: BackCamera.none, front: FrontCamera.only),
    );
    expect(facts.front, isTrue);
    expect((await face).jpeg.length, inInclusiveRange(200, 18000));
    await phone.cameraStop();
  }, timeout: slow);

  test('a match can be recorded with its sounds', () async {
    final facts = await phone.camera(
      const CameraPlan(record: true, hd: false, width: 320),
    );
    if (!facts.record) {
      markTestSkipped('This device cannot record while finding people');
      return;
    }
    final saved = phone.events
        .where((e) => e is VideoChanged && e.state != 'saving')
        .cast<VideoChanged>()
        .first
        .timeout(const Duration(seconds: 60));
    await phone.recordStart(mic: false);
    // A slow emulator needs several seconds before its first pictures are ready.
    await Future<void>.delayed(const Duration(seconds: 10));
    await phone.sound('rifle', 1, 1);
    await Future<void>.delayed(const Duration(seconds: 2));
    await phone.recordStop();
    final end = await saved;
    expect(end.state, 'saved', reason: end.why);
    final videos = await phone.videos();
    expect(videos.first.bytes, greaterThan(1000));
    await phone.cameraStop();
  }, timeout: slow);

  test('asking for both cameras and a video always leaves a camera', () async {
    final seen = next<PeopleSeen>(60);
    final facts = await phone.camera(
      const CameraPlan(
        front: FrontCamera.both,
        record: true,
        hd: false,
        width: 320,
        model: 'auto',
        far: true,
      ),
    );
    final e = await seen;
    expect(e.model, 'lite');
    // ignore: avoid_print
    print('both cameras and a video: ${facts.front && facts.record}');
    await phone.cameraStop();
  }, timeout: slow);

  testWidgets('the outfit scan opens from the lobby', (t) async {
    final rules = GameRules.parse(
      await rootBundle.loadString('assets/game_rules.json'),
    );
    final store = Store(rules, null)
      ..ready = true
      ..name = 'Asha';
    final info = await phone.info();
    final game = Game(rules: rules, store: store, phone: phone, info: info);
    await t.pumpWidget(ZordarApp(game));
    await t.pump(const Duration(seconds: 2));
    await t.tap(find.text('Host'));
    await t.pump(const Duration(seconds: 1));
    await t.ensureVisible(find.text('Open lobby'));
    await t.tap(find.text('Open lobby'));
    for (
      var i = 0;
      i < 40 && find.text('Scan outfit').evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 250));
    }
    await t.pump(const Duration(seconds: 1));
    final seen = next<PeopleSeen>(60);
    await t.tap(find.text('Scan outfit'));
    await t.pump(const Duration(seconds: 1));
    // A slow device can deliver the last picture of the test before this one.
    for (
      var i = 0;
      i < 40 && find.text('Scan your outfit').evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('Scan your outfit'), findsOneWidget);
    await seen;
    final front = next<PeopleSeen>(60);
    await t.ensureVisible(find.text('Use the front camera'));
    await t.tap(find.text('Use the front camera'));
    await t.pump(const Duration(seconds: 1));
    await front;
    expect(find.textContaining('did not start'), findsNothing);
    t.state<NavigatorState>(find.byType(Navigator)).popUntil((r) => r.isFirst);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('two players finish a match on this phone', (t) async {
    final rules = GameRules.parse(
      await rootBundle.loadString('assets/game_rules.json'),
    );
    final info = await phone.info();
    final store = Store(rules, null)
      ..ready = true
      ..name = 'Host';
    store.settings = store.settings.copy(mode: GameMode.solo, minutes: 5);
    final game = Game(rules: rules, store: store, phone: phone, info: info);
    await t.pumpWidget(ZordarApp(game));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Start a match'), findsOneWidget);

    final c = await MatchController.asHost(game);
    // Joins the way a second phone does, with the code typed by hand.
    final typed = TypedCode.read((await c.server!.code())!.typed!)!;
    await phone.network(true);
    final code = (await typed.open(await localAddresses()))!;
    final guest = PlayerSession(await connectToHost(code), rules)
      ..hello(name: 'Guest', colour: 1, kit: const [Gun.sniper, Gun.smg]);
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 300 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(done(), isTrue);
    }

    await until(() => c.session.players.length == 2);
    expect(c.host!.start(), isNull);
    await c.enterMatch();
    expect(c.cameraProblem, isNull);
    await until(() => guest.state.name == 'alive' && guest.canFire);
    guest.fire(part: BodyPart.head);
    await until(() => c.session.health < 100 && guest.canFire);
    guest.fire(part: BodyPart.head);
    await until(() => c.session.health == 0);
    c.host!.endMatch();
    await until(() => guest.result != null);
    expect(guest.result!.winner, guest.myTeam);
    guest.dispose();
    c.dispose();
    await t.pump(const Duration(seconds: 1));
  });
}
