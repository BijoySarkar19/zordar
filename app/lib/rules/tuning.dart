import 'game_rules.dart';

/// Values that game_rules.json does not settle. They are starting points, to
/// be changed after playtests, and are explained in docs/DECISIONS.md.
class GunTuning {
  const GunTuning({
    required this.magazine,
    required this.shotGap,
    required this.reload,
    required this.range,
    this.holds = false,
    this.load,
  });

  final int magazine;

  /// Keeps firing while the button is held. Other guns fire once for each
  /// press, and then need their time before the next shot.
  final bool holds;

  /// The sound of getting the next shot ready, and when it starts, in
  /// milliseconds after the last one.
  final ({String sound, int after})? load;

  /// Shortest time between two shots, and the reload time, in milliseconds.
  final int shotGap, reload;

  /// Damage is zero beyond this distance, in metres.
  final Map<Arena, double> range;
}

const gunTuning = {
  Gun.rifle: GunTuning(
    holds: true,
    magazine: 24,
    shotGap: 200,
    reload: 1800,
    range: {Arena.room: 10, Arena.house: 15, Arena.outdoors: 30},
  ),
  Gun.smg: GunTuning(
    holds: true,
    magazine: 30,
    shotGap: 140,
    reload: 1600,
    range: {Arena.room: 8, Arena.house: 10, Arena.outdoors: 15},
  ),
  Gun.shotgun: GunTuning(
    magazine: 6,
    // Long enough to pump the next shell in.
    shotGap: 1000,
    load: (sound: 'pump', after: 380),
    reload: 2200,
    range: {Arena.room: 4, Arena.house: 4, Arena.outdoors: 6},
  ),
  Gun.sniper: GunTuning(
    magazine: 5,
    // Long enough to work the bolt.
    shotGap: 1700,
    load: (sound: 'bolt', after: 620),
    reload: 2600,
    range: {Arena.room: 12, Arena.house: 20, Arena.outdoors: 45},
  ),
};

abstract final class Tuning {
  /// How far away an eliminated player's items can be picked up, in metres.
  static const pickupRange = 2.5;

  /// A phone that says nothing for this long has lost its connection. Phones
  /// answer each other every 0.7 seconds.
  static const silence = 3000;

  /// Two shots fired at almost the same moment both count, even if the first
  /// one eliminated the other attacker.
  static const tradeWindow = 300;

  /// Network delay can bunch shots together, so the host allows a little slack.
  static const shotGapSlack = 60;

  /// How late a shot may arrive, in ms, and still count from when it was fired.
  static const lateShot = 400;

  static const warnRadius = 8.0;
  static const arenaRadius = {
    Arena.room: 4.0,
    Arena.house: 12.0,
    Arena.outdoors: 40.0,
  };
}
