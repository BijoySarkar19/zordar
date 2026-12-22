import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../game.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class PracticePanel extends StatelessWidget {
  const PracticePanel({super.key});

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Practice',
    scroll: false,
    child: PracticeRange(onSkip: () => Navigator.of(context).pop()),
  );
}

class _Shot {
  _Shot(this.place);
  final Offset place;
}

class PracticeRange extends StatefulWidget {
  const PracticeRange({super.key, required this.onSkip, this.done = 'Skip'});
  final VoidCallback onSkip;
  final String done;

  @override
  State<PracticeRange> createState() => _PracticeRangeState();
}

class _PracticeRangeState extends State<PracticeRange> {
  final _random = Random();
  Timer? _timer;
  int _left = 0, _hits = 0;
  bool _finished = false, _best = false;
  Offset _target = const Offset(.5, .5);
  final List<_Shot> _gone = [];

  static const _seconds = 15;
  bool get _on => _left > 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _move() {
    final old = _target;
    // Far enough that every target needs a new aim.
    do {
      _target = Offset(
        .12 + _random.nextDouble() * .76,
        .16 + _random.nextDouble() * .66,
      );
    } while ((_target - old).distance < .22);
  }

  void _start() {
    Game.of(context).sounds.play('start');
    setState(() {
      _left = _seconds;
      _hits = 0;
      _finished = false;
      _gone.clear();
      _move();
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _left--);
      if (_left > 0) return;
      t.cancel();
      _end();
    });
  }

  void _end() {
    final store = Game.of(context).store;
    _finished = true;
    _best = _hits > store.practiceBest;
    if (_best) store.change(() => store.practiceBest = _hits);
    Game.of(context).sounds.play(_best ? 'win' : 'draw', volume: .7);
  }

  void _hit() {
    if (!_on) return;
    Game.of(context).sounds.play('hit_body');
    final shot = _Shot(_target);
    setState(() {
      _hits++;
      _gone.add(shot);
      _move();
    });
    Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _gone.remove(shot));
    });
  }

  @override
  Widget build(BuildContext context) {
    final best = Game.of(context).store.practiceBest;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 21,
            child: Reveal(
              order: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF26379E),
                        Color(0xFF16206B),
                        Color(0xFF0B1145),
                        Color(0xFF0B1145),
                      ],
                      stops: [0, .7, .7, 1],
                    ),
                  ),
                  child: LayoutBuilder(builder: _field),
                ),
              ),
            ),
          ),
          SizedBox(width: Space.of(context).pick(18, 26, 40)),
          Expanded(
            flex: 10,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Reveal(
                    order: 2,
                    child: Words(
                      'Tap the targets as fast as you can. You have 15 '
                      'seconds, and you can skip this at any time.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Reveal(
                    order: 3,
                    child: GoButton(
                      _on
                          ? '$_left ${_left == 1 ? 'second' : 'seconds'}'
                          : _finished
                          ? 'Play again'
                          : 'Start',
                      onTap: _on ? null : _start,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Reveal(
                    order: 4,
                    child: GoButton(
                      _finished ? 'Done' : widget.done,
                      quiet: true,
                      onTap: widget.onSkip,
                    ),
                  ),
                  if (best > 0 && !_finished) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Your best is $best',
                      textAlign: TextAlign.center,
                      style: ZText.body(15, color: Z.soft),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(BuildContext context, BoxConstraints box) {
    const big = 74.0;
    Widget at(Offset p, Widget child, {Key? key, double size = big}) =>
        Positioned(
          key: key,
          left: p.dx * box.maxWidth - size / 2,
          top: p.dy * box.maxHeight - size / 2,
          width: size,
          height: size,
          child: child,
        );
    return Stack(
      children: [
        for (final s in _gone)
          at(
            s.place,
            key: ObjectKey(s),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 760),
              builder: (_, t, _) {
                final out = Curves.easeOutCubic.transform(min(1, t * 2.2));
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: 1 - out,
                      child: Transform.scale(
                        scale: 1 + .7 * out,
                        child: const CustomPaint(
                          size: Size.square(big),
                          painter: _TargetPainter(),
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, -58 * Curves.easeOut.transform(t)),
                      child: Opacity(
                        opacity: 1 - t * t,
                        child: Text(
                          '+1',
                          style: ZText.display(24, color: Z.amber),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        if (_on)
          at(
            _target,
            key: ValueKey(_hits),
            Semantics(
              button: true,
              label: 'Target',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                // On touching, not on letting go: this is about speed.
                onTapDown: (_) => _hit(),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: .4, end: 1),
                  duration: const Duration(milliseconds: 260),
                  curve: Z.spring,
                  builder: (_, s, child) =>
                      Transform.scale(scale: s, child: child),
                  child: const CustomPaint(painter: _TargetPainter()),
                ),
              ),
            ),
          ),
        if (!_on)
          Center(
            child: _finished
                ? Reveal(
                    pop: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$_hits', style: ZText.display(62, height: 1)),
                        const SizedBox(height: 6),
                        Text(
                          _best
                              ? 'targets, your best so far'
                              : 'targets. Your best is '
                                    '${Game.of(context).store.practiceBest}',
                          style: ZText.body(16, color: Z.pale),
                        ),
                      ],
                    ),
                  )
                : const Opacity(
                    opacity: .5,
                    child: CustomPaint(
                      size: Size.square(96),
                      painter: _TargetPainter(),
                    ),
                  ),
          ),
        if (_on)
          Positioned(
            left: 18,
            top: 12,
            child: Text(
              '$_hits',
              style: ZText.display(24, color: Colors.white70),
            ),
          ),
      ],
    );
  }
}

class _TargetPainter extends CustomPainter {
  const _TargetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    canvas.drawCircle(
      c + const Offset(0, 4),
      r * .95,
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    for (final (k, colour) in const [
      (.95, Z.hit),
      (.65, Colors.white),
      (.33, Z.hit),
    ]) {
      canvas.drawCircle(c, r * k, Paint()..color = colour);
    }
  }

  @override
  bool shouldRepaint(_TargetPainter old) => false;
}
