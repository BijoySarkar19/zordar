import 'dart:math' as math;

import 'aim.dart';

class _Seen {
  _Seen(this.person, this.middle, this.size, this.at, this.vx, this.vy);
  final Person person;

  /// In picture shares, like the points.
  final (double, double) middle;
  final double size;

  /// When the camera really saw them, in milliseconds.
  final int at;

  /// Picture shares a millisecond.
  final double vx, vy;
}

/// Keeps people in place between pictures. A picture is already some time old
/// when it has been searched, so somebody walking is no longer where it shows
/// them. The detector also loses people for a picture now and then.
class Follower {
  /// Somebody missing from the newest picture is kept this long.
  static const _keep = 300;

  /// Never guess further ahead than this.
  static const _ahead = 250;

  List<_Seen> _seen = [];
  Frame? _last;
  int _at = 0;

  void clear() {
    _seen = [];
    _last = null;
  }

  /// [at] is when the picture was taken, on the same clock as in [now].
  void add(Frame f, int at, Aim aim) {
    final old = _last;
    // How the picture moved because the phone turned.
    var right = 0.0, down = 0.0;
    var turnedAway = false;
    if (old != null) {
      final (x, y) = aim.crosshair(old, f.yaw, f.pitch);
      turnedAway = x < 0;
      right = .5 - x;
      down = .5 - y;
    }
    final before = turnedAway ? <_Seen>[] : [..._seen];
    final gap = at - _at;
    final next = <_Seen>[];
    for (final p in f.people) {
      final (middle, size) = aim.place(p, f.aspect);
      if (size <= 0) continue;
      _Seen? same;
      var nearest = size * 1.2;
      for (final o in before) {
        final off = _far(
          (o.middle.$1 + right, o.middle.$2 + down),
          middle,
          f.aspect,
        );
        final ratio = o.size / size;
        if (off < nearest && ratio > .5 && ratio < 2) {
          nearest = off;
          same = o;
        }
      }
      var vx = 0.0, vy = 0.0;
      if (same != null) {
        before.remove(same);
        final time = at - same.at;
        if (time > 0 && time < 600 && gap > 0) {
          // Half new and half old, because joints shake a little.
          vx = same.vx * .5 + (middle.$1 - same.middle.$1 - right) / time * .5;
          vy = same.vy * .5 + (middle.$2 - same.middle.$2 - down) / time * .5;
        }
      }
      next.add(_Seen(p, middle, size, at, vx, vy));
    }
    for (final o in before) {
      if (at - o.at > _keep) continue;
      final middle = (o.middle.$1 + right, o.middle.$2 + down);
      next.add(
        _Seen(o.person.moved(right, down), middle, o.size, o.at, o.vx, o.vy),
      );
    }
    _seen = next;
    _last = f;
    _at = at;
  }

  /// Where everyone should be by now, or null if the last picture is too old.
  Frame? now(int time) {
    final f = _last;
    if (f == null || time - _at > 500) return null;
    return Frame(
      yaw: f.yaw,
      pitch: f.pitch,
      aspect: f.aspect,
      people: [
        for (final s in _seen)
          if (time - s.at <= _keep || s.at == _at) _moved(s, time, f.aspect),
      ],
    );
  }

  static Person _moved(_Seen s, int time, double aspect) {
    final ahead = (time - s.at).clamp(0, _ahead);
    var x = s.vx * ahead, y = s.vy * ahead;
    // A wrong guess must not throw the body far from where it was seen.
    final far = _far((x, y), (0, 0), aspect), most = s.size * .4;
    if (far > most) {
      x *= most / far;
      y *= most / far;
    }
    return s.person.moved(x, y);
  }

  static double _far((double, double) a, (double, double) b, double aspect) =>
      math.sqrt(math.pow((a.$1 - b.$1) * aspect, 2) + math.pow(a.$2 - b.$2, 2));
}
