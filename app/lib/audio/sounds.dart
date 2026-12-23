import 'dart:math';

import '../vision/native.dart';

/// Every sound in the game. Small random changes in pitch stop repeated
/// sounds, such as shots, from feeling mechanical.
class Sounds {
  Sounds(this._phone, this._volume);
  final Phone _phone;

  /// From 0 to 100, read each time so the slider works at once.
  final int Function() _volume;
  final _random = Random();

  static const _varied = {
    'rifle', 'smg', 'shotgun', 'sniper', //
    'hit_head', 'hit_body', 'hit_limb', 'hurt', 'reload', 'blast', 'tap',
    'pump', 'bolt',
  };

  void play(String id, {double volume = 1, double rate = 1}) {
    final v = _volume() / 100 * volume;
    if (v <= 0) return;
    final change = _varied.contains(id) ? .96 + _random.nextDouble() * .08 : 1;
    // A perceived halving of loudness is far less than half the signal.
    _phone.sound(id, pow(v, 1.6).toDouble(), rate * change).ignore();
  }

  void tap() => play('tap');
}
