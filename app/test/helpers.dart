import 'dart:io';

import 'package:zordar/match/match_engine.dart';
import 'package:zordar/match/target_resolver.dart';
import 'package:zordar/rules/game_rules.dart';

final rules = GameRules.parse(
  File('assets/game_rules.json').readAsStringSync(),
);

/// Clothes with one colour on top and one on the legs.
List<double> outfit(int top, int legs) => [
  for (var i = 0; i < Outfit.bins; i++) i == top ? 1.0 : 0.0,
  for (var i = 0; i < Outfit.bins; i++) i == legs ? 1.0 : 0.0,
  for (var i = 0; i < Outfit.shapes; i++) 0.0,
];

/// The same clothes on a body with these shoulders, hips and legs, compared
/// with the trunk.
List<double> dressed(List<double> clothes, List<double> shape) => [
  ...clothes.take(Outfit.colours),
  for (final v in shape) v / Outfit.mostShape,
];

List<Json> to(List<Out> out, String id) => [
  for (final o in out)
    if (o.to == id || o.to == null) o.msg,
];

extension Find on Iterable<Json> {
  Iterable<Json> of(String type) => where((m) => m['t'] == type);
}
