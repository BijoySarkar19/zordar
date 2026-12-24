import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../match/match_controller.dart';
import '../ui/hud_art.dart';
import '../ui/hud_layout.dart';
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

/// A gold, angry skull over crossed guns, above the crosshair of the player who
/// eliminated somebody. It pops up, says who it was, and floats away.
class KillMark extends StatefulWidget {
  const KillMark(this.c, {super.key, required this.calm});
  final MatchController c;
  final bool calm;

  @override
  State<KillMark> createState() => _KillMarkState();
}

class _KillMarkState extends State<KillMark>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.c.knocks.addListener(_knock);
  }

  void _knock() => _t.forward(from: 0);

  @override
  void dispose() {
    widget.c.knocks.removeListener(_knock);
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, _) {
        if (_t.isCompleted) return const SizedBox.expand();
        final names = widget.c.knocked.join(', ');
        return Semantics(
          liveRegion: true,
          label: 'You eliminated $names',
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _KillPainter(_t.value, names, calm: widget.calm),
            ),
          ),
        );
      },
    ),
  );
}

class _KillPainter extends CustomPainter {
  _KillPainter(this.t, this.names, {required this.calm});
  final double t;
  final String names;
  final bool calm;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.height / HudItem.designHeight;
    final pop = calm ? 1.0 : (t / .16).clamp(0.0, 1.0);
    final gone = Curves.easeIn.transform(((t - .72) / .28).clamp(0, 1));
    final seen = (calm ? 1.0 : pop) * (1 - gone);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2 - 132 * u)
      ..scale(u);
    if (!calm) canvas.translate(0, -16 * gone);

    // Short rays shoot out as the skull lands.
    final burst = ((t - .1) / .24).clamp(0.0, 1.0);
    if (!calm && burst > 0 && burst < 1) {
      final out = Curves.easeOut.transform(burst);
      final pen = Paint()
        ..color = Z.amber.withValues(alpha: 1 - burst)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      // Not downwards, where the name is.
      for (var i = 0; i <= 8; i++) {
        final d = Offset.fromDirection(-math.pi * (1.1 - 1.2 * i / 8));
        canvas.drawLine(d * (44 + 14 * out), d * (50 + 26 * out), pen);
      }
    }
    canvas
      ..save()
      ..scale(3 * (1 + 1.1 * (1 - Curves.easeOutCubic.transform(pop))));
    Skull.paint(
      canvas,
      won: true,
      colour: Z.amber.withValues(alpha: seen),
      shadow: Paint()
        ..color = const Color(0xFF04061C).withValues(alpha: .6 * seen)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
      open: calm ? 0 : math.max(0, math.sin(t * 22)) * (1 - gone),
    );
    canvas.restore();
    final text = TextPainter(
      text: TextSpan(
        text: names,
        style: ZText.display(15, color: Colors.white.withValues(alpha: seen))
            .copyWith(
              shadows: [
                Shadow(
                  color: const Color(0xFF04061C).withValues(alpha: .9 * seen),
                  blurRadius: 6,
                ),
              ],
            ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 320);
    text
      ..paint(canvas, Offset(-text.width / 2, 43))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_KillPainter old) => old.t != t || old.names != names;
}

/// What a player sees while out of the match. It has to be clear without
/// reading: the screen turns green, a cracked skull with crossed-out
/// eyes lands in the middle, and a ring around it fills until the player is
/// back.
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
      ..translate(size.width / 2, size.height * .46)
      ..scale(u);
    _ring(canvas, ms);
    if (fell) _skull(canvas, s);
    canvas.restore();
  }

  void _ring(Canvas c, int ms) {
    final done = (1 - ms / math.max(1, all)).clamp(0.0, 1.0);
    final box = Rect.fromCircle(center: Offset.zero, radius: 20);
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
    // Below the skull, or in the middle when there is none.
    final text = TextPainter(
      text: TextSpan(
        text: '${math.max(0, (ms / 1000).ceil())}',
        style: ZText.display(fell ? 8 : 14, height: 1),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text
      ..paint(c, Offset(-text.width / 2, (fell ? 27.5 : 0) - text.height / 2))
      ..dispose();
  }

  /// Falls on the screen, bounces, then breathes.
  void _skull(Canvas c, double s) {
    final land = Curves.bounceOut.transform(_part(s, 0, .7));
    final sway = calm ? 0.0 : math.sin(s * 2.2) * _part(s, .7, 1.4);
    final seen = _part(s, 0, .15);
    c
      ..save()
      ..translate(0, -26 * (1 - land) + sway * .5)
      ..rotate(sway * .06)
      ..scale(1.4);
    Skull.paint(
      c,
      won: false,
      colour: Colors.white.withValues(alpha: seen),
      shader: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [const Color(0xFFF4FFF8), const Color(0xFF7DF0AC)],
      ).createShader(const Rect.fromLTRB(-9, -10, 9, 10)),
      shadow: Paint()..color = const Color(0x6604061C),
      hole: const Color(0xFF04301A),
      open: calm ? .2 : _part(s, .35, .6) * (.45 + .35 * math.sin(s * 3)),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_DeathPainter old) => old.now != now || old.fell != fell;
}
