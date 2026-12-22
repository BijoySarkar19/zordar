import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../game.dart';
import '../rules/game_rules.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'editor.dart';
import 'host.dart';
import 'info.dart';
import 'join.dart';
import 'kit.dart';
import 'practice.dart';
import 'profile.dart';
import 'settings.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final behind = ModalRoute.of(context)!.secondaryAnimation!;
    final calm = Game.of(context).calm;
    return ColoredBox(
      color: Z.night,
      child: AnimatedBuilder(
        animation: behind,
        child: const RepaintBoundary(child: _Home()),
        builder: (_, child) {
          final t = Curves.easeOutCubic.transform(behind.value);
          return ExcludeSemantics(
            excluding: t > .5,
            child: Transform.scale(
              scale: calm ? 1 : 1 - .07 * t,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28 * t),
                    child: child,
                  ),
                  if (t > 0)
                    IgnorePointer(
                      child: ColoredBox(
                        color: Z.night.withValues(alpha: .6 * t),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), store = game.store;
    final space = Space.of(context);
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final wide = space.pick(18.0, 22.0, 40.0);
    final tall = space.pick(8.0, 12.0, 26.0);
    final right = math.max(space.pick(250.0, 270.0, 300.0), size.width * .36);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.24, .1),
          radius: 1.25,
          colors: [Z.glow, Z.royal, Z.deep, Z.night],
          stops: [0, .38, .7, 1],
        ),
      ),
      child: Stack(
        children: [
          if (game.quality.rich) const Positioned.fill(child: _Streaks()),
          Padding(
            padding: EdgeInsets.fromLTRB(
              math.max(wide, safe.left),
              tall,
              math.max(wide, safe.right),
              0,
            ),
            child: Column(
              children: [
                Reveal(child: _Top(store.name, store.colour)),
                SizedBox(height: space.pick(4, 8, 20)),
                Expanded(
                  child: Row(
                    children: [
                      Reveal(
                        wait: 300,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: tall),
                          child: const _Nav(),
                        ),
                      ),
                      const Expanded(child: HeroPlayer()),
                      SizedBox(
                        width: right,
                        child: Center(
                          child: SingleChildScrollView(
                            clipBehavior: Clip.none,
                            child: Padding(
                              padding: EdgeInsets.only(bottom: tall),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _actions(context, space),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(BuildContext context, Space space) => [
    const Reveal(wait: 110, child: ModePicker()),
    SizedBox(height: space.pick(6, 9, 20)),
    Reveal(
      wait: 180,
      child: _Big(
        title: 'Host',
        note: 'Start a match',
        icon: Ico.host,
        hot: true,
        onTap: () => context.panel<void>(const HostPanel()),
      ),
    ),
    SizedBox(height: space.pick(6, 9, 16)),
    Reveal(
      wait: 230,
      child: _Big(
        title: 'Join',
        note: 'By code',
        icon: Ico.join,
        onTap: () => context.screen<void>(const JoinScreen()),
      ),
    ),
    SizedBox(height: space.pick(6, 9, 20)),
    const Reveal(wait: 280, child: _Kit()),
  ];
}

class _Top extends StatelessWidget {
  const _Top(this.name, this.colour);
  final String name;
  final int colour;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Press(
              label: 'Your profile',
              onTap: () => context.panel<void>(const ProfilePanel()),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Avatar(name, colour),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      name.isEmpty ? 'Player' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.body(16, weight: 600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Image.asset(
          'assets/art/wordmark.png',
          height: 28,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'ZORDAR',
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: Press(
              label: 'Settings',
              onTap: () => context.panel<void>(const SettingsPanel()),
              child: const SquareIcon(Ico.settings),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Nav extends StatelessWidget {
  const _Nav();

  @override
  Widget build(BuildContext context) {
    final space = Space.of(context);
    final items = <(String, Ico, VoidCallback)>[
      (
        'Buttons',
        Ico.buttons,
        () => context.screen<void>(const EditorScreen()),
      ),
      (
        'Practice',
        Ico.practice,
        () => context.panel<void>(const PracticePanel()),
      ),
      ('Videos', Ico.videos, () => context.panel<void>(const VideosPanel())),
      ('Scores', Ico.scores, () => context.panel<void>(const ScoresPanel())),
      ('Safety', Ico.safety, () => context.panel<void>(const SafetyPanel())),
      ('Help', Ico.help, () => context.panel<void>(const HelpPanel())),
    ];
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (name, icon, open) in items)
          Expanded(
            child: Press(
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ZIcon(icon, size: space.pick(23, 26, 32)),
                    const SizedBox(width: 12),
                    Text(name, style: ZText.body(space.pick(14, 15, 18))),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The player in the middle, who breathes, with a lock that closes in.
class HeroPlayer extends StatelessWidget {
  const HeroPlayer({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Reveal(
      pop: true,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: AspectRatio(
          aspectRatio: 500 / 528,
          child: Looping(
            period: const Duration(milliseconds: 4500),
            child: RepaintBoundary(
              child: SvgPicture.asset('assets/art/hero.svg', fit: BoxFit.fill),
            ),
            builder: (_, t, child) {
              final b = (1 - math.cos(t * 2 * math.pi)) / 2;
              return Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..translate(0.0, -5 * b)
                      ..scale(1 + .012 * b),
                    child: child,
                  ),
                  CustomPaint(painter: _Lock(b)),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Lock extends CustomPainter {
  _Lock(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // The art's own space is 500 by 528, starting at -230, -350.
    canvas
      ..scale(size.width / 500, size.height / 528)
      ..translate(230 + 20, 350 - 222 - 5 * t)
      ..scale(1.07 - .07 * t);
    final p = Paint()
      ..color = Z.amber.withValues(alpha: .65 + .35 * t)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const w = 118.0, h = 101.0, c = 36.0;
    for (final x in const [-1, 1]) {
      canvas.drawPath(
        Path()
          ..moveTo(x * w, c - h)
          ..lineTo(x * w, -h)
          ..lineTo(x * (w - c), -h),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_Lock old) => old.t != t;
}

/// Two streaks of warm light that cross the background now and then.
class _Streaks extends StatelessWidget {
  const _Streaks();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Looping(
      period: const Duration(seconds: 7),
      still: .9,
      builder: (_, t, _) => CustomPaint(painter: _StreakPainter(t)),
    ),
  );
}

class _StreakPainter extends CustomPainter {
  _StreakPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final long = size.longestSide;
    for (final (y, late) in const [(.62, 0.0), (.92, .49)]) {
      final k = (t + 1 - late) % 1 / .26;
      if (k >= 1) continue;
      final seen = math.min(1, math.min(k / .15, (1 - k) / .23)) * .9;
      final w = long * .34;
      canvas
        ..save()
        ..translate(0, size.height * y)
        ..rotate(-24 * math.pi / 180)
        ..translate(long * (-.6 + 2.1 * k), 0);
      final r = Rect.fromLTWH(0, 0, w, 3);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(3)),
          Paint()
            ..shader = LinearGradient(
              colors: [
                Z.ember.withValues(alpha: 0),
                Z.ember.withValues(alpha: seen.toDouble()),
                Z.amber.withValues(alpha: seen.toDouble()),
              ],
              stops: const [0, .6, 1],
            ).createShader(r),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_StreakPainter old) => old.t != t;
}

/// Solo, Duo or Squad, with a white pill that slides between them.
class ModePicker extends StatelessWidget {
  const ModePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Game.of(context).store;
    final mode = store.settings.mode;
    final tall = Space.of(context).pick(46.0, 52.0, 70.0);
    return Container(
      height: tall + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Z.night.withValues(alpha: .85),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Duration(milliseconds: Game.of(context).calm ? 0 : 400),
            curve: Z.spring,
            alignment: Alignment(mode.index - 1.0, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final m in GameMode.values)
                Expanded(
                  child: Press(
                    selected: m == mode,
                    onTap: () => store.change(
                      () => store.settings = store.settings.copy(mode: m),
                    ),
                    child: _ModeText(m, on: m == mode),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModeText extends StatelessWidget {
  const _ModeText(this.mode, {required this.on});
  final GameMode mode;
  final bool on;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: ZText.display(15, color: on ? Z.night : Colors.white),
            child: Text(mode.label),
          ),
          const SizedBox(height: 1),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: ZText.body(
              13,
              height: 1.2,
              color: on ? const Color(0xFF3A4690) : Z.soft,
            ),
            child: Text(mode.note),
          ),
        ],
      ),
    ),
  );
}

class _Big extends StatelessWidget {
  const _Big({
    required this.title,
    required this.note,
    required this.icon,
    required this.onTap,
    this.hot = false,
  });
  final String title, note;
  final Ico icon;
  final VoidCallback onTap;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final space = Space.of(context);
    final colour = hot ? Z.ink : Z.night;
    final body = Container(
      height: space.pick(50, 60, 92),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          ZIcon(icon, size: 30, color: colour, weight: 2.4),
          const SizedBox(width: 14),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ZText.display(space.pick(17, 18, 23), color: colour),
                  ),
                  Text(note, style: ZText.body(14, color: colour, height: 1.3)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Press(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: hot ? null : Colors.white,
          gradient: hot ? Z.hot : null,
          borderRadius: BorderRadius.circular(22),
          boxShadow: hot
              ? const [
                  BoxShadow(
                    color: Color(0x55FF3B4A),
                    blurRadius: 30,
                    offset: Offset(0, 12),
                  ),
                ]
              : null,
        ),
        child: hot ? _Shine(child: body) : body,
      ),
    );
  }
}

/// A band of light that sweeps across the main button.
class _Shine extends StatelessWidget {
  const _Shine({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Looping(
    period: const Duration(seconds: 5),
    child: child,
    builder: (_, t, child) {
      final k = ((t - .55) / .25).clamp(0.0, 1.0);
      final x = -1.1 + 2.2 * Curves.easeInOut.transform(k);
      return Stack(
        children: [
          child!,
          if (k > 0 && k < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: FractionalTranslation(
                  translation: Offset(x, 0),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1, -.3),
                        end: Alignment(1, .3),
                        colors: [
                          Color(0x00FFFFFF),
                          Color(0x8CFFFFFF),
                          Color(0x00FFFFFF),
                        ],
                        stops: [.35, .5, .65],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Kit extends StatelessWidget {
  const _Kit();

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), kit = game.store.kit;
    final space = Space.of(context);
    const line = BorderSide(color: Color(0x2BFFFFFF), width: 2);
    Widget gun(Gun g) => Expanded(
      flex: 14,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: GunArt(g, key: ValueKey(g), height: 26),
      ),
    );
    return Press(
      label:
          'Change your guns. Now ${kit[0].label} and ${kit[1].label}, '
          '${game.rules.startGrenades} grenade and ${game.rules.startHeals} heals',
      onTap: () => context.panel<void>(const KitPanel()),
      child: Container(
        height: space.pick(46, 54, 84),
        decoration: const BoxDecoration(
          border: Border(top: line, bottom: line),
        ),
        child: Row(
          children: [
            gun(kit[0]),
            const SizedBox(width: 12),
            gun(kit[1]),
            const SizedBox(width: 14),
            const GrenadeArt(size: 27),
            const SizedBox(width: 3),
            Text('${game.rules.startGrenades}', style: ZText.display(15)),
            const SizedBox(width: 12),
            const ZIcon(Ico.cross, size: 26, color: Z.heal, weight: 5),
            const SizedBox(width: 3),
            Text('${game.rules.startHeals}', style: ZText.display(15)),
            const SizedBox(width: 14),
            Text(
              'Change',
              style: ZText.body(15.5, weight: 600, color: Z.amber),
            ),
          ],
        ),
      ),
    );
  }
}
