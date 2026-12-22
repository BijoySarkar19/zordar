import 'dart:math' as math;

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
  final List<double> outfit;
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
    var bestSize = 0.0;
    for (final p in f.people) {
      final body = _Body(p, f.aspect);
      final part = body.partAt(x * f.aspect, y);
      if (part == null || body.size <= bestSize) continue;
      bestSize = body.size;
      best = Target(p, part, distanceTo(p, f.aspect));
    }
    return best;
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

  double? distanceTo(Person p, double aspect) {
    final length = _Body(p, aspect).torso;
    if (length == null || length < .005) return null;
    // Heights in the picture grow as the tangent of the angle.
    return _torso / (length * 2 * math.tan(rad(down / 2)));
  }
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

  late final double? torso = _shoulders == null || _hips == null
      ? null
      : _far(_shoulders, _hips);

  /// Scale for how thick arms and legs are. Close up, the hips may be out of
  /// the picture, so the shoulders are used instead.
  late final double size =
      torso ??
      switch ((_j(Joint.leftShoulder), _j(Joint.rightShoulder))) {
        (final a?, final b?) => _far(a, b) * 1.3,
        _ => 0,
      };

  BodyPart? partAt(double x, double y) {
    if (size <= 0) return null;
    if (_onHead(x, y)) return BodyPart.head;
    if (_onTorso(x, y)) return BodyPart.body;
    for (final (part, joints, width) in _limbs) {
      for (var i = 0; i + 1 < joints.length; i++) {
        final a = _j(joints[i]), b = _j(joints[i + 1]);
        if (a != null && b != null && _near(x, y, a, b) < size * width) {
          return part;
        }
      }
    }
    return null;
  }

  static const _limbs = [
    (
      BodyPart.leftArm,
      [Joint.leftShoulder, Joint.leftElbow, Joint.leftWrist],
      .14,
    ),
    (
      BodyPart.rightArm,
      [Joint.rightShoulder, Joint.rightElbow, Joint.rightWrist],
      .14,
    ),
    (BodyPart.leftLeg, [Joint.leftHip, Joint.leftKnee, Joint.leftAnkle], .19),
    (
      BodyPart.rightLeg,
      [Joint.rightHip, Joint.rightKnee, Joint.rightAnkle],
      .19,
    ),
  ];

  bool _onHead(double x, double y) {
    final ears = _mid(_j(Joint.leftEar), _j(Joint.rightEar));
    final c = ears ?? _j(Joint.nose);
    return c != null && _far(c, (x, y)) < size * .28;
  }

  bool _onTorso(double x, double y) {
    final top = _shoulders;
    if (top == null) return false;
    final bottom = _hips ?? (top.$1, top.$2 + size);
    var half = size * .24;
    final l = _j(Joint.leftShoulder), r = _j(Joint.rightShoulder);
    // Side on, the shoulders line up, but a body is never that thin.
    if (l != null && r != null) half = math.max(half, _far(l, r) * .55);
    return _near(x, y, top, bottom) < half &&
        y > top.$2 - size * .12 &&
        y < bottom.$2 + size * .15;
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
