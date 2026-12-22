import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'art.dart';
import 'theme.dart';
import 'widgets.dart';

/// The live camera on the left, showing through, and words on the right.
class CameraPage extends StatelessWidget {
  const CameraPage({
    super.key,
    required this.title,
    required this.children,
    this.progress,
    this.tall = false,
    this.sweep = false,
    this.live = true,
  });
  final String title;
  final List<Widget> children;

  /// From 0 to 1, drawn around the frame.
  final double? progress;

  /// A frame for a person instead of a code.
  final bool tall;
  final bool sweep;

  /// False hides the camera, for example while it is not allowed.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            flex: 56,
            child: ColoredBox(
              color: live ? Colors.transparent : Z.night,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (sweep)
                    Looping(
                      period: const Duration(milliseconds: 4800),
                      still: .25,
                      builder: (_, t, _) => CustomPaint(
                        painter: _Frame(
                          tall: tall,
                          progress: progress,
                          sweep: (1 - math.cos(t * 2 * math.pi)) / 2,
                        ),
                      ),
                    )
                  else
                    CustomPaint(
                      painter: _Frame(tall: tall, progress: progress),
                    ),
                  Positioned(
                    left: math.max(14, safe.left),
                    top: 14,
                    child: Press(
                      label: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const _RoundBack(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 44,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Z.royal, Z.deep, Z.night],
                  stops: [0, .45, 1],
                ),
              ),
              child: SizedBox.expand(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    26,
                    Space.of(context).pick(16, 24, 48),
                    math.max(24, safe.right),
                    20 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Reveal(
                        child: Semantics(
                          header: true,
                          child: Text(title, style: ZText.display(23)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final (i, w) in children.indexed)
                        Reveal(order: i + 1, child: w),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundBack extends StatelessWidget {
  const _RoundBack();

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Z.night.withValues(alpha: .45),
    ),
    child: const ZIcon(Ico.back),
  );
}

class _Frame extends CustomPainter {
  _Frame({required this.tall, this.progress, this.sweep});
  final bool tall;
  final double? progress, sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * (tall ? .8 : .62);
    final box = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: tall ? h * .55 : h,
      height: h,
    );
    final round = RRect.fromRectAndRadius(box, const Radius.circular(24));
    // Dim everything outside the frame, so it is clear where to point.
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(round),
      Paint()..color = Z.night.withValues(alpha: .5),
    );
    Paint pen(Color c, [double w = 5]) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    final done = progress ?? 0;
    for (final m in (Path()..addRRect(round)).computeMetrics()) {
      final corner = m.length * .07;
      for (final x in [box.left, box.right]) {
        for (final y in [box.top, box.bottom]) {
          canvas
            ..save()
            ..clipRect(
              Rect.fromCenter(
                center: Offset(x, y),
                width: corner * 1.6,
                height: corner * 1.6,
              ),
            )
            ..drawRRect(round, pen(done >= 1 ? Z.heal : Colors.white))
            ..restore();
        }
      }
      if (done > 0) {
        canvas.drawPath(m.extractPath(0, m.length * done), pen(Z.heal, 6));
      }
    }
    if (sweep != null && done == 0) {
      final y = box.top + box.height * (.1 + .8 * sweep!);
      final a = Offset(box.left + 18, y), b = Offset(box.right - 18, y);
      canvas
        ..drawLine(
          a,
          b,
          pen(Z.ember, 9)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        )
        ..drawLine(a, b, pen(Z.amber, 3.5));
    }
  }

  @override
  bool shouldRepaint(_Frame old) =>
      old.progress != progress || old.sweep != sweep;
}
