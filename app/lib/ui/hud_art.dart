import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/tuning.dart';
import 'hud_layout.dart';
import 'theme.dart';

enum DotShape { circle, diamond, triangle, square, hexagon, star }

class HudDot {
  const HudDot(this.place, this.colour, this.shape, {this.out = false});

  /// Metres from the middle of the arena.
  final Offset place;
  final Color colour;
  final DotShape shape;
  final bool out;
}

/// One line of the list of eliminations.
class KillLine {
  const KillLine(
    this.by,
    this.gun,
    this.to, {
    this.byUs = false,
    this.toUs = false,
  });

  /// Empty when a player's own grenade did it.
  final String by;
  final String gun, to;

  /// Whether they are in this player's team.
  final bool byUs, toUs;

  static const height = 21.0;
}

/// Everything the match screen shows. The button editor uses a sample.
class HudData {
  const HudData({
    this.dots = const [],
    this.me = Offset.zero,
    this.radius = 12,
    this.noteName,
    this.noteGun = '',
    this.noteDamage = 0,
    this.noteMine = false,
    this.time = '10:00',
    this.mine = 0,
    this.best = 0,
    this.goal,
    this.kills = const [],
    this.fresh = 0,
    this.out = false,
    this.sharing = false,
    this.recording = false,
    this.canRecord = true,
    this.steppedOut = false,
    this.health = 100,
    this.fullHealth = 100,
    this.hurt = const {},
    this.heals = 2,
    this.healing,
    this.guns = const (Gun.rifle, Gun.smg),
    this.ammo = const (24, 30),
    this.grenades = 1,
    this.aimingGrenade = false,
    this.zoomed = false,
    this.reloading = false,
    this.canAct = true,
  });

  /// Everything that changes how [i] looks, so the rest is not drawn again.
  String seen(HudItem i) => switch (i) {
    HudItem.map =>
      '$me $radius ${[for (final d in dots) '${d.place} ${d.colour} ${d.out}']}',
    HudItem.message => '$noteName $noteGun $noteDamage $noteMine',
    HudItem.score => '$time $mine $best $goal',
    // The list only ever grows.
    HudItem.kills => '${kills.length} $fresh',
    HudItem.camera => '$sharing',
    HudItem.record => '$recording $canRecord',
    HudItem.stepOut => '$steppedOut',
    HudItem.face => '',
    HudItem.body => '$health $hurt',
    HudItem.heal => '$heals $healing',
    HudItem.gunInHand => '${guns.$1} ${ammo.$1}',
    HudItem.gunOnShoulder => '${guns.$2}',
    HudItem.grenade => '$grenades $aimingGrenade',
    HudItem.aim => '$zoomed',
    HudItem.reload => '$reloading',
    HudItem.fire => '$canAct $aimingGrenade',
  };

  /// Whether [i] is of no use now, so the screen stays clear.
  bool hides(HudItem i) =>
      out && HudPainter.controls.contains(i) ||
      switch (i) {
        HudItem.heal => healing == null && (heals == 0 || health >= fullHealth),
        HudItem.reload => !reloading && ammo.$1 >= gunTuning[guns.$1]!.magazine,
        HudItem.grenade => !aimingGrenade && grenades == 0,
        _ => false,
      };

  static const sample = HudData(
    dots: [
      HudDot(Offset(-8, 6), Z.team, DotShape.circle),
      HudDot(Offset(9, -3), Z.team, DotShape.circle),
      HudDot(Offset(-6, -7), Z.team, DotShape.circle),
    ],
    noteName: 'Rohan',
    noteGun: 'rifle',
    noteDamage: 20,
    time: '09:42',
    mine: 18,
    best: 14,
    goal: 30,
    kills: [
      KillLine('Rohan', 'rifle', 'Meera', byUs: true),
      KillLine('Dev', 'sniper', 'Asha', toUs: true),
      KillLine('Asha', 'smg', 'Kabir', byUs: true),
      KillLine('Tara', 'grenade', 'Dev', byUs: true),
      KillLine('Asha', 'shotgun', 'Meera', byUs: true),
    ],
    fresh: 3,
    health: 60,
    hurt: {BodyPart.body: 40, BodyPart.leftArm: 10},
    sharing: true,
  );

  final List<HudDot> dots;
  final Offset me;
  final double radius;
  final String? noteName;
  final String noteGun;
  final int noteDamage;
  final bool noteMine;
  final String time;
  final int mine, best;

  /// The score that ends the match, or null.
  final int? goal;

  /// Newest last.
  final List<KillLine> kills;

  /// How many of them are so new that they still show.
  final int fresh;

  /// Out of the match for now, so the controls are hidden.
  final bool out;
  final bool sharing, recording, canRecord, steppedOut;
  final int health, fullHealth;
  final Map<BodyPart, int> hurt;
  final int heals;

  /// How much of a heal is done, from 0 to 1, or null.
  final double? healing;
  final (Gun, Gun) guns;
  final (int, int) ammo;
  final int grenades;
  final bool aimingGrenade, zoomed, reloading, canAct;
}

/// Draws one item of the match screen at its design size.
class HudPainter extends CustomPainter {
  HudPainter(this.item, this.data, {this.heading, this.spin, this.charge})
    : super(repaint: Listenable.merge([heading, spin]));
  final HudItem item;
  final HudData data;
  final ValueNotifier<double>? heading;

  /// Turns while reloading, and runs while a slow gun gets ready or after an
  /// elimination.
  final Animation<double>? spin;

  /// How ready the gun is, from 0 to 1.
  final double Function()? charge;

  /// Only of use to somebody who is playing.
  static const controls = {
    HudItem.message,
    HudItem.body,
    HudItem.heal,
    HudItem.gunInHand,
    HudItem.gunOnShoulder,
    HudItem.grenade,
    HudItem.aim,
    HudItem.reload,
    HudItem.fire,
  };

  /// Weak phones get a plain shadow, which is much cheaper to draw.
  static bool soft = true;
  static Paint get _shadow => soft
      ? (Paint()
          ..color = const Color(0xB304061C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2))
      : (Paint()..color = const Color(0x6604061C));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / item.width, size.height / item.height);
    switch (item) {
      case HudItem.map:
        _map(canvas);
      case HudItem.kills:
        _kills(canvas);
      case HudItem.message:
        _message(canvas);
      case HudItem.score:
        _score(canvas);
      case HudItem.camera:
        _camera(canvas);
      case HudItem.record:
        _record(canvas);
      case HudItem.stepOut:
        _text(
          canvas,
          data.steppedOut ? 'Step in' : 'Step out',
          const Offset(46, 17),
          17,
          align: 0,
        );
      case HudItem.face:
        // The match screen shows real faces. This is for the editor.
        _face(canvas);
      case HudItem.body:
        _body(canvas);
      case HudItem.heal:
        _heal(canvas);
      case HudItem.gunInHand:
        _gun(canvas, data.guns.$1, ammo: data.ammo.$1);
      case HudItem.gunOnShoulder:
        _gun(canvas, data.guns.$2);
        // Tapping this gun takes it in the hand.
        _stroke(
          canvas,
          Path()
            ..moveTo(107, 15)
            ..lineTo(124, 15)
            ..lineTo(119, 10)
            ..moveTo(125, 25)
            ..lineTo(108, 25)
            ..lineTo(113, 30),
          2.6,
          colour: Colors.white70,
        );
      case HudItem.grenade:
        _grenade(canvas);
      case HudItem.aim:
        _ring(
          canvas,
          const Offset(32, 32),
          29,
          colour: data.zoomed ? Z.amber : Colors.white,
        );
        _cross(canvas, const Offset(32, 32), .42, Colors.white, 6);
      case HudItem.reload:
        _reload(canvas);
      case HudItem.fire:
        _fire(canvas);
    }
  }

  // Tools

  void _stroke(Canvas c, Path p, double width, {Color colour = Colors.white}) {
    Paint pen(Paint base) => base
      ..style = PaintingStyle.stroke
      ..strokeWidth = base.maskFilter == null && base.color.a < .5
          ? width + 2
          : width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c
      ..drawPath(p, pen(_shadow))
      ..drawPath(p, pen(Paint()..color = colour));
  }

  void _fill(Canvas c, Path p, Color colour) => c
    ..drawPath(p, _shadow)
    ..drawPath(p, Paint()..color = colour);

  void _ring(
    Canvas c,
    Offset at,
    double r, {
    Color colour = Colors.white,
    double width = 2.5,
  }) {
    c.drawCircle(at, r, Paint()..color = const Color(0x0DFFFFFF));
    _stroke(
      c,
      Path()..addOval(Rect.fromCircle(center: at, radius: r)),
      width,
      colour: colour,
    );
  }

  /// [align] is -1 for text that starts at [at], 0 for centred, 1 for text
  /// that ends there.
  double _text(
    Canvas c,
    String text,
    Offset at,
    double size, {
    Color colour = Colors.white,
    bool display = false,
    int align = -1,
    double max = double.infinity,
  }) {
    final style = display
        ? ZText.display(size, color: colour)
        : ZText.body(size, color: colour, weight: 500, height: 1.1);
    final p = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(
          shadows: const [Shadow(color: Color(0xCC04061C), blurRadius: 4)],
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: max);
    final dx = switch (align) {
      0 => p.width / 2,
      1 => p.width,
      _ => 0.0,
    };
    p.paint(c, at - Offset(dx, p.height / 2));
    final w = p.width;
    p.dispose();
    return w;
  }

  void _cross(Canvas c, Offset at, double s, Color colour, double width) {
    _stroke(
      c,
      Path()
        ..addOval(Rect.fromCircle(center: at, radius: 20 * s))
        ..moveTo(at.dx, at.dy - 38 * s)
        ..lineTo(at.dx, at.dy - 22 * s)
        ..moveTo(at.dx, at.dy + 22 * s)
        ..lineTo(at.dx, at.dy + 38 * s)
        ..moveTo(at.dx - 38 * s, at.dy)
        ..lineTo(at.dx - 22 * s, at.dy)
        ..moveTo(at.dx + 22 * s, at.dy)
        ..lineTo(at.dx + 38 * s, at.dy),
      width * s,
      colour: colour,
    );
  }

  // Items

  void _map(Canvas c) {
    const frame = Rect.fromLTWH(2, 2, 158, 104);
    final dashed = Path();
    for (final m
        in (Path()..addRRect(
              RRect.fromRectAndRadius(frame, const Radius.circular(12)),
            ))
            .computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 13) {
        dashed.addPath(
          m.extractPath(d, math.min(d + 7, m.length)),
          Offset.zero,
        );
      }
    }
    _stroke(c, dashed, 2.5);
    final k = frame.height / 2 / data.radius * .84;
    Offset place(Offset metres) {
      final p = frame.center + Offset(metres.dx, -metres.dy) * k;
      return Offset(
        p.dx.clamp(frame.left + 10, frame.right - 10),
        p.dy.clamp(frame.top + 10, frame.bottom - 10),
      );
    }

    for (final d in data.dots) {
      final at = place(d.place);
      if (d.out) {
        _stroke(
          c,
          Path()
            ..moveTo(at.dx - 5, at.dy - 5)
            ..lineTo(at.dx + 5, at.dy + 5)
            ..moveTo(at.dx + 5, at.dy - 5)
            ..lineTo(at.dx - 5, at.dy + 5),
          3,
          colour: const Color(0xFF9AA5DD),
        );
      } else {
        _fill(c, dotPath(d.shape, at, 7), d.colour);
      }
    }
    final me = place(data.me);
    c
      ..drawCircle(me, 16, Paint()..color = const Color(0x2EFFFFFF))
      ..save()
      ..translate(me.dx, me.dy)
      ..rotate(rad(heading?.value ?? 0))
      ..scale(.62);
    _fill(
      c,
      Path()
        ..moveTo(0, -20)
        ..lineTo(14, 14)
        ..lineTo(0, 7)
        ..lineTo(-14, 14)
        ..close(),
      Colors.white,
    );
    c.restore();
  }

  void _message(Canvas c) {
    final name = data.noteName;
    if (name == null) return;
    final w = _text(c, name, const Offset(6, 17), 16, max: 62);
    c
      ..save()
      ..translate(6 + w + 6, data.noteGun == 'grenade' ? 17 : 5);
    if (data.noteGun == 'grenade') {
      c
        ..translate(14, 0)
        ..scale(.42);
      _grenadeShape(c);
    } else {
      c.scale(.4);
      _gunShape(c, Gun.values.byName(data.noteGun));
    }
    c.restore();
    final damage = 6 + w + 6 + (data.noteGun == 'grenade' ? 32 : 68);
    _text(
      c,
      '${data.noteDamage}',
      Offset(damage, 17),
      16,
      display: true,
      colour: data.noteMine ? Z.amber : Z.hit,
    );
  }

  /// How many there are, and the new ones below it for a moment. All of them
  /// open with a tap.
  void _kills(Canvas c) {
    final all = data.kills;
    if (all.isEmpty) return;
    _skullAt(c, const Offset(15, KillLine.height / 2), .85, Colors.white);
    _text(
      c,
      '${all.length}',
      const Offset(28, KillLine.height / 2),
      15,
      display: true,
    );
    for (var i = 0; i < math.min(data.fresh, 3); i++) {
      // The skull of the newest line jumps out, so it is seen from the side
      // of the eye.
      final t = i == 0 ? (spin?.value ?? 1) : 1.0;
      paintKill(
        c,
        all[all.length - 1 - i],
        KillLine.height * (i + 1.6),
        jump: 1 - Curves.easeOut.transform(t),
      );
    }
  }

  void _skullAt(Canvas c, Offset at, double scale, Color colour) {
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    Skull.paint(c, won: false, colour: colour, shadow: _shadow);
    c.restore();
  }

  /// Name, gun, skull, name, on a line [y] down.
  void paintKill(Canvas c, KillLine k, double y, {double jump = 0}) {
    Color side(bool us) => us ? Z.team : const Color(0xFFFF8A90);
    var x = 6.0;
    if (k.by.isNotEmpty) {
      x += _text(c, k.by, Offset(x, y), 14.5, max: 62, colour: side(k.byUs));
      x += 7;
    }
    c.save();
    if (k.gun == 'grenade') {
      c
        ..translate(x + 8, y - 1)
        ..scale(.4);
      _grenadeShape(c);
      x += 21;
    } else {
      c
        ..translate(x, y - 8)
        ..scale(.27);
      final gun = Gun.values.byName(k.gun);
      _gunShape(c, gun);
      x += gunPath(gun).getBounds().right * .27 + 7;
    }
    c.restore();
    _skullAt(c, Offset(x + 6, y), .76 + .6 * jump, side(k.toUs));
    x += 17;
    _text(c, k.to, Offset(x, y), 14.5, max: 62, colour: side(k.toUs));
  }

  /// Our score and the best other one in coloured boxes, with the time
  /// between them. The camera still shows through a little.
  void _score(Canvas c) {
    void side(double left, int n, Color colour) {
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 4, 56, 42),
        const Radius.circular(11),
      );
      c
        ..drawRRect(box.shift(const Offset(0, 1.5)), _shadow)
        ..drawRRect(box, Paint()..color = colour);
      _text(
        c,
        '$n',
        Offset(left + 28, 25),
        n > 99 ? 17 : 22,
        display: true,
        align: 0,
      );
    }

    side(4, data.mine, const Color(0xFF1484D6));
    side(180, data.best, const Color(0xFFE0323E));
    final goal = data.goal;
    _text(
      c,
      data.time,
      Offset(120, goal == null ? 25 : 18),
      20,
      display: true,
      align: 0,
      max: 112,
    );
    if (goal != null) {
      _text(c, 'First to $goal', const Offset(120, 39), 13.5, align: 0);
    }
  }

  void _camera(Canvas c) {
    _stroke(
      c,
      Path()
        ..moveTo(8, 13)
        ..lineTo(15, 13)
        ..lineTo(19, 7)
        ..lineTo(29, 7)
        ..lineTo(33, 13)
        ..lineTo(40, 13)
        ..lineTo(40, 33)
        ..lineTo(8, 33)
        ..close()
        ..addOval(Rect.fromCircle(center: const Offset(24, 22), radius: 6)),
      2.5,
      colour: data.sharing ? Z.heal : Colors.white,
    );
    if (!data.sharing) {
      _stroke(
        c,
        Path()
          ..moveTo(9, 38)
          ..lineTo(39, 5),
        2.5,
      );
    }
  }

  void _record(Canvas c) {
    const at = Offset(20, 20);
    _stroke(
      c,
      Path()..addOval(Rect.fromCircle(center: at, radius: 16)),
      2.5,
      colour: data.canRecord ? Colors.white : Colors.white54,
    );
    final p = Path();
    if (data.recording) {
      p.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: at, width: 14, height: 14),
          const Radius.circular(3),
        ),
      );
    } else {
      p.addOval(Rect.fromCircle(center: at, radius: 9));
    }
    _fill(c, p, data.canRecord ? Z.hit : const Color(0x88FF4B55));
  }

  void _face(Canvas c) {
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(2, 2, 104, 78),
      const Radius.circular(12),
    );
    c
      ..save()
      ..clipRRect(box)
      ..drawRRect(box, Paint()..color = const Color(0x8C2A3BB0))
      ..translate(54, 38)
      ..scale(.8);
    const skin = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFC98055), Color(0xFF87452A)],
    );
    final head = Rect.fromCenter(center: Offset.zero, width: 54, height: 62);
    c
      ..drawPath(
        Path()
          ..moveTo(-44, 62)
          ..quadraticBezierTo(-42, 34, 0, 32)
          ..quadraticBezierTo(42, 34, 44, 62)
          ..close(),
        Paint()..color = Z.pale,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-9, 20, 18, 20),
          const Radius.circular(8),
        ),
        Paint()..color = const Color(0xFF87452A),
      )
      ..drawOval(head, Paint()..shader = skin.createShader(head))
      ..drawPath(
        Path()
          ..moveTo(-28, -2)
          ..quadraticBezierTo(-32, -38, 0, -38)
          ..quadraticBezierTo(30, -36, 28, -2)
          ..quadraticBezierTo(22, -20, 6, -22)
          ..quadraticBezierTo(-14, -22, -28, -2)
          ..close(),
        Paint()..color = const Color(0xFF1A1330),
      );
    final dark = Paint()..color = const Color(0xFF1A0E0A);
    c
      ..drawCircle(const Offset(-11, -3), 4, dark)
      ..drawCircle(const Offset(11, -3), 4, dark)
      ..drawPath(
        Path()
          ..moveTo(-9, 11)
          ..quadraticBezierTo(0, 20, 9, 11),
        dark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
    _stroke(c, Path()..addRRect(box), 2.5);
  }

  /// White for no damage, yellow for light and red for heavy.
  Color _wound(BodyPart p) {
    final n = data.hurt[p] ?? 0;
    return n <= 0
        ? Z.pale
        : n < 25
        ? Z.amber
        : Z.hit;
  }

  void _body(Canvas c) {
    c
      ..save()
      ..translate(7, 7)
      ..scale(.62);
    _fill(
      c,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(50, 19), radius: 17)),
      _wound(BodyPart.head),
    );
    _fill(
      c,
      Path()
        ..moveTo(32, 42)
        ..lineTo(68, 42)
        ..quadraticBezierTo(76, 42, 75, 52)
        ..lineTo(70, 100)
        ..lineTo(30, 100)
        ..lineTo(25, 52)
        ..quadraticBezierTo(24, 42, 32, 42)
        ..close(),
      _wound(BodyPart.body),
    );
    void limb(BodyPart p, Offset a, Offset b, double w) => _stroke(
      c,
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy),
      w,
      colour: _wound(p),
    );
    limb(BodyPart.leftArm, const Offset(20, 44), const Offset(8, 94), 14);
    limb(BodyPart.rightArm, const Offset(80, 44), const Offset(92, 94), 14);
    limb(BodyPart.leftLeg, const Offset(40, 108), const Offset(36, 166), 17);
    limb(BodyPart.rightLeg, const Offset(60, 108), const Offset(64, 166), 17);
    c.restore();
    _text(
      c,
      '${data.health}',
      const Offset(74, 62),
      22,
      display: true,
      colour: data.health <= data.fullHealth / 4 ? Z.hit : Colors.white,
    );
  }

  void _count(Canvas c, int n, Offset at) => _text(
    c,
    '$n',
    at,
    15,
    display: true,
    align: 0,
    colour: n == 0 ? Colors.white54 : Colors.white,
  );

  void _progress(Canvas c, Offset at, double r, double done, Color colour) {
    _stroke(
      c,
      Path()..addArc(
        Rect.fromCircle(center: at, radius: r),
        -math.pi / 2,
        2 * math.pi * done.clamp(0, .9999),
      ),
      4,
      colour: colour,
    );
  }

  void _heal(Canvas c) {
    const at = Offset(29, 35);
    final none = data.heals == 0 && data.healing == null;
    _ring(c, at, 25);
    _stroke(
      c,
      Path()
        ..moveTo(29, 23)
        ..lineTo(29, 47)
        ..moveTo(17, 35)
        ..lineTo(41, 35),
      7,
      colour: none ? Colors.white38 : Z.heal,
    );
    if (data.healing != null) _progress(c, at, 25, data.healing!, Z.heal);
    _count(c, data.heals, const Offset(61, 13));
  }

  /// Only the gun in the hand has [ammo]. The other one is a plain outline.
  void _gun(Canvas c, Gun g, {int? ammo}) {
    final held = ammo != null;
    c
      ..save()
      ..translate(held ? 4 : 6, 5)
      ..scale(.62);
    _gunShape(c, g, colour: held ? Colors.white : Colors.white70);
    c.restore();
    if (!held) return;
    _text(
      c,
      '$ammo',
      const Offset(107, 22),
      20,
      display: true,
      colour: ammo == 0 ? Z.hit : Z.amber,
    );
  }

  static Path gunPath(Gun g) {
    final p = Path();
    void poly(List<double> v) {
      p.addPolygon([
        for (var i = 0; i < v.length; i += 2) Offset(v[i], v[i + 1]),
      ], true);
    }

    switch (g) {
      case Gun.rifle:
        poly(const [
          0, 14, 22, 14, 30, 6, 96, 6, 96, 2, 118, 2, 118, 8, 150, 8, 150, //
          16, 118, 16, 118, 22, 92, 22, 88, 30, 72, 30, 64, 52, 50, 52, 55,
          30, 38, 30, 22, 38, 0, 38,
        ]);
        poly(const [78, 30, 92, 30, 100, 50, 84, 50]);
      case Gun.smg:
        poly(const [
          10, 10, 84, 10, 84, 14, 112, 14, 112, 22, 84, 22, 84, 28, 64, 28, //
          58, 50, 44, 50, 48, 28, 10, 28,
        ]);
        poly(const [66, 28, 78, 28, 78, 56, 66, 56]);
        poly(const [0, 10, 8, 10, 8, 34, 0, 34]);
      case Gun.shotgun:
        poly(const [
          0, 16, 20, 16, 30, 10, 60, 10, 60, 6, 148, 6, 148, 13, 60, 13, 60, //
          17, 148, 17, 148, 24, 70, 24, 56, 26, 44, 34, 34, 34, 20, 42, 0, 42,
        ]);
      case Gun.sniper:
        poly(const [
          0, 20, 24, 20, 34, 16, 86, 16, 86, 18, 150, 18, 150, 23, 88, 23, //
          82, 28, 58, 28, 52, 46, 42, 46, 45, 28, 34, 28, 22, 38, 0, 38,
        ]);
        poly(const [54, 12, 58, 12, 58, 16, 54, 16]);
        poly(const [74, 12, 78, 12, 78, 16, 74, 16]);
    }
    return p;
  }

  void _gunShape(Canvas c, Gun g, {Color colour = Colors.white}) {
    _fill(c, gunPath(g), colour);
    final warm = Z.amber.withValues(alpha: colour.a);
    Path pill(double x, double y, double w, double h, double r) => Path()
      ..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      );
    if (g == Gun.shotgun) _fill(c, pill(78, 25, 42, 9, 3), warm);
    if (g == Gun.sniper) {
      _fill(c, pill(44, 4, 44, 8, 4), warm);
      _stroke(
        c,
        Path()
          ..moveTo(112, 24)
          ..lineTo(106, 42)
          ..moveTo(116, 24)
          ..lineTo(122, 42),
        3,
        colour: colour,
      );
    }
  }

  void _grenadeShape(Canvas c, {Color colour = Colors.white}) {
    _fill(
      c,
      Path()
        ..addRect(const Rect.fromLTRB(-6, -15, 8, -8))
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-13, -7, 26, 29),
            const Radius.circular(12),
          ),
        ),
      colour,
    );
    _stroke(
      c,
      Path()
        ..moveTo(6, -14)
        ..quadraticBezierTo(19, -13, 18, 2),
      4,
      colour: colour,
    );
    _stroke(
      c,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(-13, -14), radius: 5.5)),
      3,
      colour: colour,
    );
  }

  void _grenade(Canvas c) {
    const at = Offset(34, 35);
    final aiming = data.aimingGrenade;
    _ring(
      c,
      at,
      29,
      colour: aiming ? Z.hit : Colors.white,
      width: aiming ? 3.5 : 2.5,
    );
    if (aiming) {
      _stroke(
        c,
        Path()
          ..moveTo(25, 26)
          ..lineTo(43, 44)
          ..moveTo(43, 26)
          ..lineTo(25, 44),
        4,
        colour: Z.hit,
      );
    } else {
      c
        ..save()
        ..translate(34, 34)
        ..scale(.8);
      _grenadeShape(
        c,
        colour: data.grenades == 0 ? Colors.white38 : Colors.white,
      );
      c.restore();
    }
    _count(c, data.grenades, const Offset(73, 11));
  }

  void _reload(Canvas c) {
    const at = Offset(32, 32);
    _ring(c, at, 29, colour: data.reloading ? Z.amber : Colors.white);
    c
      ..save()
      ..translate(32, 32)
      ..rotate(data.reloading ? (spin?.value ?? 0) * 2 * math.pi : 0)
      ..translate(-32, -32);
    _stroke(
      c,
      Path()
        ..moveTo(42, 23)
        ..arcToPoint(
          const Offset(45, 35),
          radius: const Radius.circular(13),
          largeArc: true,
          clockwise: false,
        )
        ..moveTo(43, 14)
        ..lineTo(43, 24)
        ..lineTo(33, 24),
      3.5,
    );
    c.restore();
  }

  void _fire(Canvas c) {
    const at = Offset(62, 62);
    final ready = data.aimingGrenade ? 1.0 : charge?.call() ?? 1.0;
    final waits = data.canAct && ready < 1;
    final colour = data.canAct && !waits ? Z.amber : Colors.white54;
    _ring(c, at, 58, colour: colour, width: 4);
    if (waits) _progress(c, at, 58, ready, Z.amber);
    c
      ..save()
      ..translate(62, 62)
      ..rotate(math.pi / 4)
      ..scale(.95);
    if (data.aimingGrenade) {
      c
        ..rotate(-math.pi / 4)
        ..scale(1.5);
      _grenadeShape(c);
    } else {
      final f = data.canAct ? Colors.white : Colors.white54;
      _fill(
        c,
        Path()
          ..moveTo(-10, -8)
          ..cubicTo(-10, -24, -4, -33, 0, -37)
          ..cubicTo(4, -33, 10, -24, 10, -8)
          ..close(),
        f,
      );
      Path bar(double x, double y, double w, double h, double r) => Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
        );
      _fill(c, bar(-10, -4, 20, 28, 2), f);
      _fill(c, bar(-12, 28, 24, 7, 3), f);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(HudPainter old) =>
      old.item != item ||
      old.heading != heading ||
      old.data.seen(item) != data.seen(item);

  static Path dotPath(DotShape shape, Offset at, double r) {
    Path ring(int points, {double turn = 0, double? inner}) {
      final n = inner == null ? points : points * 2;
      return Path()..addPolygon([
        for (var i = 0; i < n; i++)
          at +
              Offset.fromDirection(
                -math.pi / 2 + turn + 2 * math.pi * i / n,
                inner != null && i.isOdd ? inner : r * 1.15,
              ),
      ], true);
    }

    return switch (shape) {
      DotShape.circle =>
        Path()..addOval(Rect.fromCircle(center: at, radius: r)),
      DotShape.diamond => ring(4),
      DotShape.triangle => ring(3),
      DotShape.square => ring(4, turn: math.pi / 4),
      DotShape.hexagon => ring(6),
      DotShape.star => ring(5, inner: r * .55),
    };
  }
}

/// The two signs for an elimination. They differ in shape and not only in
/// colour, so nobody mixes them up: an angry skull over crossed guns for the
/// player who did it, and a cracked one with crossed-out eyes for the one who
/// is out.
abstract final class Skull {
  static final _bone = Path()
    ..moveTo(-8, -1)
    ..cubicTo(-8.8, -7.5, -4.6, -10, 0, -10)
    ..cubicTo(4.6, -10, 8.8, -7.5, 8, -1)
    ..cubicTo(8, 1.6, 6.8, 3.2, 5, 4)
    ..lineTo(5, 5)
    ..lineTo(-5, 5)
    ..lineTo(-5, 4)
    ..cubicTo(-6.8, 3.2, -8, 1.6, -8, -1)
    ..close();
  static final _jaw = Path()
    ..moveTo(-4.8, 5.4)
    ..lineTo(4.8, 5.4)
    ..lineTo(4.2, 8.6)
    ..quadraticBezierTo(4, 9.8, 2.8, 9.8)
    ..lineTo(-2.8, 9.8)
    ..quadraticBezierTo(-4, 9.8, -4.2, 8.6)
    ..close();
  static final _nose = Path()
    ..addPolygon(const [
      Offset(0, 1.4),
      Offset(1.1, 3.4),
      Offset(-1.1, 3.4),
    ], true);

  /// Eyes that slope down to the middle.
  static final _angry = Path()
    ..addPolygon(const [
      Offset(-6.6, -4.4),
      Offset(-.9, -1.5),
      Offset(-1.8, 1.1),
      Offset(-5.4, .9),
    ], true)
    ..addPolygon(const [
      Offset(6.6, -4.4),
      Offset(.9, -1.5),
      Offset(1.8, 1.1),
      Offset(5.4, .9),
    ], true);
  static final _crossed = Path()
    ..moveTo(-5.5, -3.7)
    ..lineTo(-1.7, .1)
    ..moveTo(-1.7, -3.7)
    ..lineTo(-5.5, .1)
    ..moveTo(5.5, -3.7)
    ..lineTo(1.7, .1)
    ..moveTo(1.7, -3.7)
    ..lineTo(5.5, .1);
  static final _crack = Path()
    ..moveTo(1.6, -9.9)
    ..lineTo(.4, -8)
    ..lineTo(2.2, -7)
    ..lineTo(1, -5);

  static Path _teeth(bool won) {
    final p = Path();
    for (final x in won ? const [-2.4, 0.0, 2.4] : const [-1.6, 1.6]) {
      p
        ..moveTo(x, 6.4)
        ..lineTo(x, 9);
    }
    return p;
  }

  /// Around the middle, 20 high. [open] moves the jaw down, from 0 to 1.
  static void paint(
    Canvas c, {
    required bool won,
    required Color colour,
    Paint? shadow,
    Shader? shader,
    Color hole = const Color(0xFF04061C),
    double open = 0,
  }) {
    if (won) _guns(c, colour.a, shadow);
    final down = Offset(0, 2.4 * open);
    final jaw = _jaw.shift(down);
    if (shadow != null) {
      c
        ..drawPath(_bone, shadow)
        ..drawPath(jaw, shadow);
    }
    final bone = Paint()
      ..color = colour
      ..shader = shader;
    final ink = hole.withValues(alpha: hole.a * colour.a);
    Paint pen(double width) => Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c
      ..drawPath(jaw, bone)
      ..drawPath(_bone, bone)
      ..drawPath(_nose, Paint()..color = ink)
      ..drawPath(_teeth(won).shift(down), pen(.8));
    if (won) {
      c.drawPath(_angry, Paint()..color = ink);
    } else {
      c
        ..drawPath(_crossed, pen(1.5))
        ..drawPath(_crack, pen(.7));
    }
  }

  /// Two rifles that cross behind the skull.
  static void _guns(Canvas c, double alpha, Paint? shadow) {
    final gun = HudPainter.gunPath(Gun.rifle);
    for (final side in const [-1.0, 1.0]) {
      c
        ..save()
        ..translate(0, 1)
        ..scale(side, 1)
        ..rotate(-.62)
        ..scale(.235)
        ..translate(-72, -20);
      if (shadow != null) {
        c.drawPath(
          gun,
          Paint()
            ..color = shadow.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6,
        );
      }
      c
        ..drawPath(gun, Paint()..color = Colors.white.withValues(alpha: alpha))
        ..restore();
    }
  }
}

/// One line of the open list.
class KillPainter extends CustomPainter {
  const KillPainter(this.line, this.unit);
  final KillLine line;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(unit);
    HudPainter(
      HudItem.kills,
      const HudData(),
    ).paintKill(canvas, line, KillLine.height / 2);
  }

  @override
  bool shouldRepaint(KillPainter old) => old.line != line || old.unit != unit;
}

class CrosshairPainter extends CustomPainter {
  const CrosshairPainter({required this.colour, this.kick = 0});
  final Color colour;

  /// Opens up for a moment after a shot, from 0 to 1.
  final double kick;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    draw(canvas, size.height / 92);
  }

  void draw(Canvas canvas, double unit) {
    canvas.scale(unit);
    final r = 22 + 4 * kick, a = 24 + 6 * kick, b = 38 + 6 * kick;
    final p = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r))
      ..moveTo(0, -b)
      ..lineTo(0, -a + 8)
      ..moveTo(0, a - 8)
      ..lineTo(0, b)
      ..moveTo(-b, 0)
      ..lineTo(-a + 8, 0)
      ..moveTo(a - 8, 0)
      ..lineTo(b, 0);
    Paint pen(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawPath(
        p,
        pen(const Color(0xB304061C))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      )
      ..drawPath(p, pen(colour))
      ..drawCircle(Offset.zero, 1.8, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(CrosshairPainter old) =>
      old.colour != colour || old.kick != kick;
}

/// Paints items into a small picture for recordings.
Future<ui.Image> paintHud(
  HudLayout layout,
  HudData data,
  Size size, {
  ui.Image? face,
}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const skipped = {
    HudItem.face,
    HudItem.camera,
    HudItem.record,
    HudItem.stepOut,
  };
  for (final i in HudItem.values.toSet().difference(skipped)) {
    if (data.hides(i)) continue;
    final b = layout.box(i, size.width, size.height);
    canvas
      ..save()
      ..translate(b.left, b.top);
    HudPainter(i, data).paint(canvas, Size(b.width, b.height));
    canvas.restore();
  }
  if (face != null) {
    final b = layout.box(HudItem.face, size.width, size.height);
    final box = Rect.fromLTWH(b.left, b.top, b.width, b.height);
    final edge = RRect.fromRectAndRadius(box, const Radius.circular(14));
    canvas
      ..save()
      ..clipRRect(edge);
    paintImage(
      canvas: canvas,
      rect: box,
      image: face,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
    );
    canvas
      ..restore()
      ..drawRRect(
        edge,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white,
      );
  }
  canvas.translate(size.width / 2, size.height / 2);
  const CrosshairPainter(
    colour: Colors.white,
  ).draw(canvas, size.height / HudItem.designHeight);
  return recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
}
