import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../match/match_controller.dart';
import '../ui/theme.dart';

/// A cartoon splash of blood on the head this player just hit. It stays on the
/// head while the head or the phone moves.
class HeadSplash extends StatefulWidget {
  const HeadSplash(this.c, {super.key, required this.calm, required this.rich});
  final MatchController c;

  /// Without movement, for people who asked for less of it.
  final bool calm;

  /// False draws fewer drops, for weak phones.
  final bool rich;

  @override
  State<HeadSplash> createState() => _HeadSplashState();
}

class _HeadSplashState extends State<HeadSplash>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );
  final _since = Stopwatch();
  final _head = _Head();
  int _seed = 0;

  @override
  void initState() {
    super.initState();
    widget.c.marks.addListener(_hit);
  }

  void _hit() {
    if (!widget.c.lastMarkHead) return;
    // Fast guns must not make it flicker: at most three a second.
    if (_since.isRunning && _since.elapsedMilliseconds < 340) return;
    _since
      ..reset()
      ..start();
    _seed++;
    _head
      ..at = Offset.zero
      ..radius = null;
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    widget.c.marks.removeListener(_hit);
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, _) => _t.isCompleted
            ? const SizedBox.expand()
            : CustomPaint(
                size: Size.infinite,
                painter: _SplashPainter(
                  _t.value,
                  _seed,
                  _head,
                  widget.c,
                  calm: widget.calm,
                  drops: widget.rich ? 30 : 12,
                ),
              ),
      ),
    ),
  );
}

/// Where the head was last seen, from the middle of the screen.
class _Head {
  Offset at = Offset.zero;
  double? radius;
}

class _SplashPainter extends CustomPainter {
  _SplashPainter(
    this.t,
    this.seed,
    this.head,
    this.c, {
    required this.calm,
    required this.drops,
  });
  final double t;
  final int seed, drops;
  final _Head head;
  final MatchController c;
  final bool calm;

  static const _light = Color(0xFFE3202F), _dark = Color(0xFF8E0B18);

  @override
  void paint(Canvas canvas, Size size) {
    final seen = c.headNear(head.at, size.width);
    if (seen != null) {
      head
        ..at = seen.at
        ..radius = seen.radius;
    }
    // Far away, a splash the size of the head would be too small to notice.
    final r = (head.radius ?? 0).clamp(size.height * .05, size.height * .2);
    final out = calm ? 1.0 : Curves.easeOutCubic.transform(math.min(1, t * 2));
    final fade = t < .5 ? 1.0 : 1 - Curves.easeIn.transform((t - .5) * 2);
    final random = math.Random(seed);
    canvas
      ..save()
      ..translate(size.width / 2 + head.at.dx, size.height / 2 + head.at.dy);

    final light = Paint()..color = _light.withValues(alpha: .92 * fade);
    final dark = Paint()..color = _dark.withValues(alpha: .9 * fade);
    canvas
      ..drawPath(_blot(random, r * (.4 + .3 * out)), dark)
      ..drawPath(_blot(random, r * (.3 + .22 * out)), light);

    // Drops fly out, stretch along their way, and fall.
    for (var i = 0; i < drops; i++) {
      final angle = 2 * math.pi * (i + random.nextDouble() * .8) / drops;
      final far = r * (.8 + random.nextDouble() * 1.5);
      // Many small drops and a few big ones.
      final big = random.nextDouble();
      final wide = r * (.025 + big * big * .07);
      final fall = calm ? 0.0 : r * 1.5 * t * t;
      final at = Offset.fromDirection(angle, far * out) + Offset(0, fall);
      final long = wide * (1 + 2.2 * (1 - out));
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(angle)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: long * 2,
            height: wide * 2,
          ),
          i.isEven ? light : dark,
        )
        ..restore();
    }
    canvas.restore();
  }

  /// A round shape with uneven fingers.
  static Path _blot(math.Random random, double r) {
    const points = 14;
    final edge = [
      for (var i = 0; i < points; i++)
        Offset.fromDirection(
          2 * math.pi * i / points,
          r * (i.isEven ? .95 + random.nextDouble() * .5 : .55),
        ),
    ];
    Offset between(int i) => (edge[i % points] + edge[(i + 1) % points]) / 2;
    final p = Path()..moveTo(between(0).dx, between(0).dy);
    for (var i = 1; i <= points; i++) {
      final via = edge[i % points], to = between(i);
      p.quadraticBezierTo(via.dx, via.dy, to.dx, to.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(_SplashPainter old) => old.t != t || old.seed != seed;
}

/// What a player sees while out of the match. It has to be clear without
/// reading: the screen turns green, the player's figure falls, its ghost
/// floats up, and a ring fills until the player is back.
class DeathScene extends StatefulWidget {
  const DeathScene({
    super.key,
    required this.left,
    required this.all,
    required this.calm,
    required this.fell,
  });

  /// Milliseconds until the player is back, read for each picture.
  final int Function() left;
  final int all;
  final bool calm;

  /// False for a player who only stepped out, who was not eliminated.
  final bool fell;

  static const green = Color(0xFF3DFF8B);

  @override
  State<DeathScene> createState() => _DeathSceneState();
}

class _DeathSceneState extends State<DeathScene>
    with SingleTickerProviderStateMixin {
  // One long run: a controller that repeats would jump at each turn.
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    if (!widget.calm) _t.forward();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _DeathPainter(
          _t,
          left: widget.left,
          all: widget.all,
          calm: widget.calm,
          fell: widget.fell,
          // Redraws the ring when nothing else moves.
          now: widget.left(),
        ),
      ),
    ),
  );
}

class _DeathPainter extends CustomPainter {
  _DeathPainter(
    this.t, {
    required this.left,
    required this.all,
    required this.calm,
    required this.fell,
    required this.now,
  }) : super(repaint: t);
  final Animation<double> t;
  final int Function() left;
  final int all, now;
  final bool calm, fell;

  static double _part(double s, double from, double to) =>
      ((s - from) / (to - from)).clamp(0, 1).toDouble();

  @override
  void paint(Canvas canvas, Size size) {
    // Seconds since it began. Calm starts at the end of the fall.
    final s = calm ? 3.0 : t.value * 60;
    final ms = left();
    // It clears again just before the player is back.
    final end = fell ? _part(ms / 1000, 0, .35) : 1.0;
    final area = Offset.zero & size;
    if (fell) {
      // See-through in the middle, so the player still sees where to walk.
      final a = _part(s, 0, .35) * end;
      canvas.drawRect(
        area,
        Paint()
          ..shader = RadialGradient(
            radius: .95,
            colors: [
              const Color(0xFF0B7A3B).withValues(alpha: .2 * a),
              const Color(0xFF0B7A3B).withValues(alpha: .38 * a),
              const Color(0xFF03401D).withValues(alpha: .78 * a),
            ],
            stops: const [0, .5, 1],
          ).createShader(area),
      );
    }

    // One unit is one hundredth of the height.
    final u = size.height / 100;
    canvas
      ..save()
      ..translate(size.width / 2, size.height * .5)
      ..scale(u);
    _ring(canvas, ms);
    if (fell) {
      _ground(canvas, s);
      _body(canvas, s);
      _ghost(canvas, s);
    }
    canvas.restore();
  }

  void _ring(Canvas c, int ms) {
    const at = Offset(0, 13.5);
    final done = (1 - ms / math.max(1, all)).clamp(0.0, 1.0);
    final box = Rect.fromCircle(center: at, radius: 10);
    Paint pen(Color colour, double w) => Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    c
      ..drawOval(box, pen(const Color(0x8004061C), 2.6))
      ..drawOval(box, pen(const Color(0x40FFFFFF), 1.3))
      ..drawArc(
        box,
        -math.pi / 2,
        2 * math.pi * done,
        false,
        pen(DeathScene.green, 1.7),
      );
    final text = TextPainter(
      text: TextSpan(
        text: '${math.max(0, (ms / 1000).ceil())}',
        style: ZText.display(9.5, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(c, at - Offset(text.width / 2, text.height / 2))
      ..dispose();
  }

  static final _shade = Paint()..color = const Color(0x6604061C);

  void _ground(Canvas c, double s) => c.drawOval(
    Rect.fromCenter(
      center: const Offset(0, -4.5),
      width: 14 + 18 * _part(s, .25, .8),
      height: 3,
    ),
    _shade,
  );

  /// Stands, then falls flat on its back, and bounces a little.
  void _body(Canvas c, double s) {
    final fall = Curves.bounceOut.transform(_part(s, .15, 1));
    c
      ..save()
      ..translate(11 * fall, -5.5 - 1.6 * fall)
      ..rotate(-math.pi / 2 * fall);
    final paint = Paint()
      ..color = Color.lerp(Z.pale, const Color(0xFF93A5A0), fall)!;
    final limb = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    c
      ..drawLine(const Offset(-1.7, -10), const Offset(-2.3, -1), limb)
      ..drawLine(const Offset(1.7, -10), const Offset(2.3, -1), limb)
      ..drawLine(const Offset(-4.4, -18), const Offset(-5.8, -11), limb)
      ..drawLine(const Offset(4.4, -18), const Offset(5.8, -11), limb)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-3.7, -19.5, 3.7, -9.5),
          const Radius.circular(1.8),
        ),
        paint,
      )
      ..drawCircle(const Offset(0, -23.5), 3.2, paint);
    if (fall > .5) _crosses(c, const Offset(0, -23.5), .75, .55);
    c.restore();
  }

  /// Rises out of the body, then floats.
  void _ghost(Canvas c, double s) {
    final up = Curves.easeOutCubic.transform(_part(s, .8, 1.9));
    if (up <= 0) return;
    final sway = calm ? 0.0 : math.sin(s * 2.4) * up;
    c
      ..save()
      ..translate(sway * 1.5, -9 - 15 * up + sway * .9)
      ..rotate(sway * .05)
      ..scale(.55 + .45 * up);
    final wave = calm ? 0.0 : s * 5;
    final p = Path()
      ..moveTo(-7, 6)
      ..lineTo(-7, -3)
      ..arcToPoint(const Offset(7, -3), radius: const Radius.circular(7))
      ..lineTo(7, 6);
    // The hem moves like cloth.
    for (var i = 1; i <= 12; i++) {
      final x = 7 - 14 * i / 12;
      p.lineTo(x, 7 + math.sin(i * math.pi / 2 + wave) * 1.3);
    }
    p.close();
    c
      ..drawPath(p.shift(const Offset(0, .6)), _shade)
      ..drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFEFFFF5).withValues(alpha: .97 * up),
              DeathScene.green.withValues(alpha: .6 * up),
            ],
          ).createShader(const Rect.fromLTRB(-7, -10, 7, 8)),
      );
    _crosses(c, const Offset(0, -3), 2.7, 1.35);
    c
      ..drawOval(
        Rect.fromCenter(center: const Offset(0, 1.8), width: 2.4, height: 3),
        Paint()..color = const Color(0xFF04301A),
      )
      ..restore();
  }

  /// Two crossed-out eyes.
  static void _crosses(Canvas c, Offset at, double apart, double r) {
    final pen = Paint()
      ..color = const Color(0xFF04301A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .62
      ..strokeCap = StrokeCap.round;
    for (final side in const [-1, 1]) {
      final o = at + Offset(side * apart, 0);
      c
        ..drawLine(o + Offset(-r, -r), o + Offset(r, r), pen)
        ..drawLine(o + Offset(r, -r), o + Offset(-r, r), pen);
    }
  }

  @override
  bool shouldRepaint(_DeathPainter old) => old.now != now || old.fell != fell;
}
