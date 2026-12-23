import 'dart:math' as math;

import '../match/target_resolver.dart';
import '../rules/game_rules.dart';
import '../rules/geometry.dart';

/// Points on a body, in the order the detector gives them.
abstract final class Joint {
  static const nose = 0;
  static const leftEar = 3, rightEar = 4;
  static const leftShoulder = 5, rightShoulder = 6;
  static const leftElbow = 7, rightElbow = 8;
  static const leftWrist = 9, rightWrist = 10;
  static const leftHip = 11, rightHip = 12;
  static const leftKnee = 13, rightKnee = 14;
  static const leftAnkle = 15, rightAnkle = 16;
  static const count = 17;
}

/// One person in the picture. Places go from 0 to 1 across and down.
class Person {
  const Person(this.points, this.outfit);

  /// x, y and score for each joint.
  final List<double> points;

  /// See [Outfit].
  final List<double> outfit;

  Person moved(double right, double down) => Person([
    for (var i = 0; i + 2 < points.length; i += 3) ...[
      points[i] + right,
      points[i + 1] + down,
      points[i + 2],
    ],
  ], outfit);
}

/// Everyone in one picture, and where the phone pointed when it was taken.
class Frame {
  const Frame({
    required this.people,
    this.yaw,
    this.pitch,
    this.aspect = 4 / 3,
  });
  final List<Person> people;
  final double? yaw, pitch;
  final double aspect;
}

class Target {
  const Target(this.person, this.part, this.distance);
  final Person person;
  final BodyPart part;

  /// Metres away, judged from how big they look. Null if that is not possible.
  final double? distance;
}

/// Works out what the crosshair is on.
class Aim {
  const Aim({this.across = 66, this.down = 52});

  /// How many degrees the camera sees.
  final double across, down;

  static const _seen = .35;

  /// Shoulders to hips on an adult, in metres.
  static const _torso = .5;

  /// How far beside a body still counts: a share of the body's size, for a
  /// detector that is never exact, and a share of the picture, for the hand.
  static const _nearBody = .07, _nearPicture = .008;

  /// Where the centre of the screen is now, in a picture taken a moment ago,
  /// from how far the phone has turned since.
  (double, double) crosshair(Frame f, double? yaw, double? pitch) {
    if (f.yaw == null || f.pitch == null || yaw == null || pitch == null) {
      return (.5, .5);
    }
    final right = turn(f.yaw!, yaw), up = pitch - f.pitch!;
    if (right.abs() > across / 2 || up.abs() > down / 2) return (-1, -1);
    return (
      .5 + math.tan(rad(right)) / (2 * math.tan(rad(across / 2))),
      .5 - math.tan(rad(up)) / (2 * math.tan(rad(down / 2))),
    );
  }

  /// The person in the crosshair, or null for a miss. If two overlap, the one
  /// who looks bigger is in front.
  Target? at(Frame f, {double? yaw, double? pitch}) {
    final (x, y) = crosshair(f, yaw, pitch);
    if (x < 0) return null;
    Target? best;
    var bestSize = 0.0, bestInside = false;
    for (final p in f.people) {
      final body = _Body(p, f.aspect);
      final (part, off) = body.nearest(x * f.aspect, y);
      if (part == null || off > body.size * _nearBody + _nearPicture) continue;
      // Really on somebody counts before nearly on somebody else.
      final inside = off <= 0;
      if (bestInside && !inside) continue;
      if (inside == bestInside && body.size <= bestSize) continue;
      bestSize = body.size;
      bestInside = inside;
      best = Target(p, part, distanceTo(p, f.aspect));
    }
    return best;
  }

  /// How many degrees the crosshair is from the nearest person, for the test
  /// log. Null when nobody is in the picture.
  double? offBy(Frame f, {double? yaw, double? pitch}) {
    final (x, y) = crosshair(f, yaw, pitch);
    if (x < 0) return null;
    double? best;
    for (final p in f.people) {
      final (part, off) = _Body(p, f.aspect).nearest(x * f.aspect, y);
      if (part != null && off < (best ?? 1e9)) best = off;
    }
    return best == null ? null : math.max(0, best) * down;
  }

  /// The person nearest the centre, for scanning outfits and pickups.
  Person? nearest(Frame f) {
    Person? best;
    var bestOff = .35;
    for (final p in f.people) {
      final c = _Body(p, f.aspect).middle;
      if (c == null) continue;
      final off = (c.$1 / f.aspect - .5).abs();
      if (off < bestOff) {
        bestOff = off;
        best = p;
      }
    }
    return best;
  }

  /// The middle of somebody, in shares of the picture, and their size in
  /// picture heights.
  ((double, double), double) place(Person p, double aspect) {
    final body = _Body(p, aspect), c = body.middle;
    if (c == null) return ((0, 0), 0);
    return ((c.$1 / aspect, c.$2), body.size);
  }

  /// The middle of somebody's head in shares of the picture, and half its
  /// height in picture heights.
  ({double x, double y, double radius})? head(Person p, double aspect) {
    final body = _Body(p, aspect), c = body.head;
    if (c == null || body.size <= 0) return null;
    return (x: c.$1 / aspect, y: c.$2, radius: body.size * .28);
  }

  double? distanceTo(Person p, double aspect) {
    final length = _Body(p, aspect).size;
    if (length < .005) return null;
    // Heights in the picture grow as the tangent of the angle.
    return _torso / (length * 2 * math.tan(rad(down / 2)));
  }
}

/// The shape numbers for [Outfit], from the points on a body.
List<double> bodyShape(List<double> points, double aspect) {
  final b = _Body(Person(points, const []), aspect);
  final ls = b._j(Joint.leftShoulder), rs = b._j(Joint.rightShoulder);
  final lh = b._j(Joint.leftHip), rh = b._j(Joint.rightHip);
  const none = [0.0, 0.0, 0.0];
  if (ls == null || rs == null || lh == null || rh == null) return none;
  double far((double, double) p, (double, double) q) =>
      math.sqrt(math.pow(p.$1 - q.$1, 2) + math.pow(p.$2 - q.$2, 2));
  final trunk = far(_Body._mid(ls, rs)!, _Body._mid(lh, rh)!);
  if (trunk < .02) return none;
  var legs = 0.0;
  for (final (hip, knee, ankle) in [
    (lh, b._j(Joint.leftKnee), b._j(Joint.leftAnkle)),
    (rh, b._j(Joint.rightKnee), b._j(Joint.rightAnkle)),
  ]) {
    if (knee == null || ankle == null) continue;
    legs = math.max(legs, far(hip, knee) + far(knee, ankle));
  }
  return [
    for (final v in [far(ls, rs), far(lh, rh), legs])
      (v / trunk / Outfit.mostShape).clamp(0, 1).toDouble(),
  ];
}

/// Uses picture heights as the unit in both directions.
class _Body {
  _Body(this.p, this.aspect);
  final Person p;
  final double aspect;

  (double, double)? _j(int i) => p.points[i * 3 + 2] < Aim._seen
      ? null
      : (p.points[i * 3] * aspect, p.points[i * 3 + 1]);

  static (double, double)? _mid((double, double)? a, (double, double)? b) =>
      a == null || b == null ? a ?? b : ((a.$1 + b.$1) / 2, (a.$2 + b.$2) / 2);

  static double _far((double, double) a, (double, double) b) =>
      math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));

  late final (double, double)? _shoulders = _mid(
    _j(Joint.leftShoulder),
    _j(Joint.rightShoulder),
  );
  late final (double, double)? _hips = _mid(
    _j(Joint.leftHip),
    _j(Joint.rightHip),
  );
  late final (double, double)? middle = _mid(_shoulders, _hips);

  late final (double, double)? head =
      _mid(_j(Joint.leftEar), _j(Joint.rightEar)) ?? _j(Joint.nose);

  /// Shoulders to hips, as it would look standing straight. Somebody who bends
  /// over or turns looks shorter one way, so the longest clue is used. An
  /// adult's shoulders and thighs are a little shorter than the trunk.
  late final double size = [
    _apart(_shoulders, _hips),
    _apart(_j(Joint.leftShoulder), _j(Joint.rightShoulder)) * 1.3,
    _apart(_j(Joint.leftHip), _j(Joint.leftKnee)) * 1.1,
    _apart(_j(Joint.rightHip), _j(Joint.rightKnee)) * 1.1,
  ].reduce(math.max);

  static double _apart((double, double)? a, (double, double)? b) =>
      a == null || b == null ? 0 : _far(a, b);

  /// The part at a point, or the closest one, and how far outside it the point
  /// is. Zero or less means it is on the body.
  (BodyPart?, double) nearest(double x, double y) {
    if (size <= 0) return (null, double.infinity);
    final head = _headOff(x, y), trunk = _trunkOff(x, y);
    if (head <= 0) return (BodyPart.head, head);
    BodyPart? part;
    var off = double.infinity;
    void offer(BodyPart p, double d) {
      if (d < off) (part, off) = (p, d);
    }

    for (final (p, joints, width) in _limbs) {
      for (var i = 0; i + 1 < joints.length; i++) {
        final a = _j(joints[i]);
        var b = _j(joints[i + 1]);
        if (a == null || b == null) continue;
        // The wrist is not the end of an arm: there is a hand after it.
        final lower = i == 1, arm = _isArm(p);
        if (arm && lower) {
          b = (b.$1 + (b.$1 - a.$1) * .3, b.$2 + (b.$2 - a.$2) * .3);
        }
        final d = _near(x, y, a, b) - size * width;
        // A forearm that is clearly seen is held in front of the chest.
        if (arm && lower && d <= 0 && _sure(joints[1]) && _sure(joints[2])) {
          return (p, d);
        }
        offer(p, d);
      }
    }
    if (trunk <= 0) return (BodyPart.body, trunk);
    offer(BodyPart.body, trunk);
    // Beside the ear is the head, not the shoulder below it.
    offer(BodyPart.head, head);
    return (part, off);
  }

  static bool _isArm(BodyPart p) =>
      p == BodyPart.leftArm || p == BodyPart.rightArm;

  bool _sure(int joint) => p.points[joint * 3 + 2] > .7;

  static const _limbs = [
    (
      BodyPart.leftArm,
      [Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist],
      .12,
    ),
    (
      BodyPart.rightArm,
      [Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist],
      .12,
    ),
    (BodyPart.leftLeg, [Joint.leftHip, Joint.leftKnee, Joint.leftAnkle], .17),
    (
      BodyPart.rightLeg,
      [Joint.rightHip, Joint.rightKnee, Joint.rightAnkle],
      .17,
    ),
  ];

  double _headOff(double x, double y) {
    final c = head;
    return c == null ? double.infinity : _far(c, (x, y)) - size * .28;
  }

  /// The trunk is as wide as the shoulders at the top and the hips below, and
  /// leans with the player. The neck belongs to it.
  double _trunkOff(double x, double y) {
    final top = _shoulders;
    if (top == null) return double.infinity;
    final bottom = _hips ?? (top.$1, top.$2 + size);
    final long = math.max(_far(top, bottom), size * .2);
    final dx = (bottom.$1 - top.$1) / long, dy = (bottom.$2 - top.$2) / long;
    final along = (x - top.$1) * dx + (y - top.$2) * dy;
    final across = ((x - top.$1) * dy - (y - top.$2) * dx).abs();
    final l = _j(Joint.leftShoulder), r = _j(Joint.rightShoulder);
    // Side on, the joints line up, but a body is never that thin.
    final chest = math.max(size * .22, _apart(l, r) * .5);
    final waist = math.max(
      size * .2,
      _apart(_j(Joint.leftHip), _j(Joint.rightHip)) * .5 + size * .1,
    );
    final t = (along / long).clamp(0.0, 1.0);
    final side = across - (chest + (waist - chest) * t);
    final end = math.max(-along - size * .08, along - long - size * .13);
    final trunk = side <= 0 && end <= 0
        ? math.max(side, end)
        : _far((math.max(side, 0), math.max(end, 0)), (0, 0));
    final head = _mid(_j(Joint.leftEar), _j(Joint.rightEar));
    if (head == null) return trunk;
    return math.min(trunk, _near(x, y, top, head) - size * .12);
  }

  /// Distance from a point to the line between two joints.
  static double _near(
    double x,
    double y,
    (double, double) a,
    (double, double) b,
  ) {
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
    final long = dx * dx + dy * dy;
    final t = long == 0
        ? 0.0
        : (((x - a.$1) * dx + (y - a.$2) * dy) / long).clamp(0.0, 1.0);
    return _far((x, y), (a.$1 + dx * t, a.$2 + dy * t));
  }
}
