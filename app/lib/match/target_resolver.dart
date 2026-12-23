import 'dart:math' as math;

import '../rules/geometry.dart';

/// A small description of how someone looks in this match: [bins] colours for
/// the top, [bins] for the legs, then [shapes] numbers for the body's shape.
/// The face is never part of it.
abstract final class Outfit {
  static const bins = 12;
  static const colours = bins * 2;

  /// How wide the shoulders and hips are, and how long the legs are, compared
  /// with the trunk. 0 when that was not seen.
  static const shapes = 3;
  static const length = colours + shapes;

  /// The largest shape number, so that each fits between 0 and 1.
  static const mostShape = 4.0;

  /// How far each may differ on one person, as they turn and bend. These are
  /// guesses until they are measured on real phones.
  static const _spread = [.2, .15, .3];

  /// The colours of the top were seen, which a scan needs.
  static bool hasTop(List<double> a) => a.take(bins).any((v) => v > 0);

  /// How alike two bodies are, from 0 to 1. Null with nothing to compare.
  static double? shapeLike(List<double>? a, List<double>? b) {
    if (a == null || b == null) return null;
    if (a.length != length || b.length != length) return null;
    var sum = 0.0, n = 0;
    for (var i = 0; i < shapes; i++) {
      final x = a[colours + i], y = b[colours + i];
      if (x <= 0 || y <= 0) continue;
      final off = (x - y) * mostShape / _spread[i];
      sum += math.exp(-off * off / 2);
      n++;
    }
    return n == 0 ? null : sum / n;
  }

  /// 0 is nothing alike, 1 is the same. Null when there is nothing to compare.
  static double? similarity(List<double>? a, List<double>? b) {
    if (a == null || b == null) return null;
    if (a.length != length || b.length != length) return null;
    final top = _overlap(a, b, 0), legs = _overlap(a, b, bins);
    if (top == null) return legs;
    if (legs == null) return top;
    return top * .65 + legs * .35;
  }

  static double? _overlap(List<double> a, List<double> b, int from) {
    var sumA = 0.0, sumB = 0.0;
    for (var i = from; i < from + bins; i++) {
      sumA += a[i];
      sumB += b[i];
    }
    if (sumA < .01 || sumB < .01) return null;
    var same = 0.0;
    for (var i = from; i < from + bins; i++) {
      same += math.min(a[i] / sumA, b[i] / sumB);
    }
    return same;
  }

  static List<double> average(List<List<double>> samples) => [
    for (var i = 0; i < colours; i++)
      samples.fold(0.0, (s, v) => s + v[i]) / samples.length,
    // A part that was hidden in some pictures is averaged over the others.
    for (var i = colours; i < length; i++)
      if (samples.where((v) => v[i] > 0).toList() case final seen)
        seen.isEmpty ? 0 : seen.fold(0.0, (s, v) => s + v[i]) / seen.length,
  ];
}

class Candidate {
  const Candidate(this.id, {this.outfit, this.spot, this.heading});
  final String id;
  final List<double>? outfit;
  final Spot? spot;
  final double? heading;
}

class Sighting {
  const Sighting({this.outfit, this.from, this.bearing, this.distance});

  /// What the attacker's camera saw.
  final List<double>? outfit;
  final Spot? from;
  final double? bearing;
  final double? distance;
}

class Match {
  const Match(this.id, this.score, this.lead);
  final String id;
  final double score;

  /// How far ahead of the second-best candidate.
  final double lead;
}

/// Works out who was in the crosshair. If the clues do not clearly favour one
/// player, the answer is null and the shot is a miss.
abstract final class TargetResolver {
  static const minScore = .5;
  static const minLead = .06;

  /// With one possible player, only completely different clothes rule them
  /// out. The same clothes can look quite different under another light.
  static const minAloneOutfit = .12;

  static Match? resolve(Sighting seen, Iterable<Candidate> candidates) {
    final scored = [for (final c in candidates) (c, score(seen, c))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    if (scored.isEmpty) return null;
    final (best, top) = scored.first;
    if (scored.length == 1) {
      final alike = Outfit.similarity(seen.outfit, best.outfit);
      if (alike != null && alike < minAloneOutfit) return null;
      return Match(best.id, top, 1);
    }
    final lead = top - scored[1].$2;
    if (top < minScore || lead < minLead) return null;
    return Match(best.id, top, lead);
  }

  static double score(Sighting seen, Candidate c) {
    // A missing clue counts as "don't know", not as "no".
    final outfit = Outfit.similarity(seen.outfit, c.outfit) ?? .5;
    // A small push either way. It helps when colours are close, but only a big
    // difference can decide between the same clothes.
    final shape = Outfit.shapeLike(seen.outfit, c.outfit) ?? .5;
    return outfit * .65 +
        _direction(seen, c) * .25 +
        _facing(seen, c) * .1 +
        (shape - .5) * .1;
  }

  static double _direction(Sighting seen, Candidate c) {
    final from = seen.from, to = c.spot, bearing = seen.bearing;
    if (from == null || to == null || bearing == null) return .5;
    final distance = from.distanceTo(to);
    final error = from.accuracy + to.accuracy;
    // Too close compared with the error: the direction means nothing.
    if (distance <= error) return .5;
    final spread = 12 + deg(math.atan2(error, distance));
    final off = turn(bearing, from.bearingTo(to)) / spread;
    return math.exp(-off * off / 2);
  }

  /// People being shot at are often pointing their own phone back.
  static double _facing(Sighting seen, Candidate c) {
    final bearing = seen.bearing, heading = c.heading;
    if (bearing == null || heading == null) return .5;
    final off = turn(bearing + 180, heading).abs();
    return .5 + .5 * math.max(0, 1 - off / 60) - (off > 120 ? .15 : 0);
  }
}
