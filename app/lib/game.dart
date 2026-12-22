import 'package:flutter/widgets.dart';

import 'audio/sounds.dart';
import 'match/match_controller.dart';
import 'rules/game_rules.dart';
import 'store.dart';
import 'vision/native.dart';

/// How hard this phone may work.
class Quality {
  const Quality({
    required this.width,
    required this.people,
    required this.gap,
    required this.far,
    required this.recording,
    required this.hd,
    required this.rich,
  });

  static const _low = Quality(
    width: 320,
    people: 3,
    gap: 120,
    far: false,
    recording: false,
    hd: false,
    rich: false,
  );
  static const _medium = Quality(
    width: 640,
    people: 4,
    gap: 80,
    far: true,
    recording: true,
    hd: false,
    rich: true,
  );
  static const _high = Quality(
    width: 640,
    people: 6,
    gap: 50,
    far: true,
    recording: true,
    hd: true,
    rich: true,
  );

  static Quality of(Graphics g, PhoneInfo info) => switch (g) {
    Graphics.low => _low,
    Graphics.medium => _medium,
    Graphics.high => _high,
    // A "2 GB" phone reports a little less than 2048.
    Graphics.automatic when info.memory < 3000 || info.cores < 6 => _low,
    Graphics.automatic when info.memory < 6500 => _medium,
    Graphics.automatic => _high,
  };

  final int width, people, gap;

  /// Looks twice, so that people far away are found too.
  final bool far;
  final bool recording, hd;

  /// Extra decoration, such as streaks of light on Home.
  final bool rich;
}

/// What every screen can use.
class Game {
  Game({
    required this.rules,
    required this.store,
    required this.phone,
    this.info = const PhoneInfo(),
  }) {
    sounds = Sounds(phone, () => store.volume);
  }

  final GameRules rules;
  final Store store;
  final Phone phone;
  final PhoneInfo info;
  late final Sounds sounds;

  /// Kept after a match, so it can be read and shared from the test log.
  final TestLog log = TestLog();

  Quality get quality => Quality.of(store.graphics, info);
  bool get calm => store.calm || info.calm;
  String get model => !info.models.contains('full')
      ? info.models.first
      : store.fullModel
      ? 'full'
      : quality.far
      ? 'auto'
      : info.models.first;

  static Game of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()!.game;
}

class GameScope extends InheritedNotifier<Store> {
  GameScope({super.key, required this.game, required super.child})
    : super(notifier: game.store);
  final Game game;
}
