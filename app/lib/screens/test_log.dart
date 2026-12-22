import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Shows the numbers that decide whether hit detection is good enough.
class TestLogPanel extends StatefulWidget {
  const TestLogPanel({super.key});

  @override
  State<TestLogPanel> createState() => _TestLogPanelState();
}

class _TestLogPanelState extends State<TestLogPanel> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), log = game.log;
    final last = log.shots.reversed.take(10).toList();
    Widget fact(String name, String value) =>
        LineRow(name, end: Text(value, style: ZText.display(15)));
    return Panel(
      title: 'Hit test log',
      child: TwoColumns(
        weights: const (2, 3),
        left: [
          const Head('This phone', first: true),
          fact(
            'Hits, last ${last.length} shots',
            '${last.where((s) => s.hit).length}',
          ),
          fact('Detections a second', log.perSecond.toStringAsFixed(1)),
          fact('Time for each', '${log.took} ms'),
          fact('Network, one way', '${log.delay} ms'),
          fact('Memory', '${log.stats.memory} MB'),
          fact('Battery', log.stats.heatText),
          fact('Model', log.model ?? game.model),
          const SizedBox(height: 16),
          GoButton(
            _copied ? 'Copied' : 'Copy as text',
            icon: Ico.copy,
            onTap: () async {
              await Clipboard.setData(
                ClipboardData(text: log.report(game.info, game.model)),
              );
              if (mounted) setState(() => _copied = true);
            },
          ),
          const SizedBox(height: 10),
          const Words('Nothing is sent. Copy it to share it yourself.'),
        ],
        right: [
          const Head('Shots, newest first', first: true),
          if (log.shots.isEmpty)
            const Words('Play a match, then come back here.')
          else
            for (final s in log.shots.reversed.take(60)) _ShotLine(s),
        ],
      ),
    );
  }
}

class _ShotLine extends StatelessWidget {
  const _ShotLine(this.s);
  final LoggedShot s;

  @override
  Widget build(BuildContext context) => LineRow(
    s.hit ? 'Hit, ${s.result}' : 'No hit, ${s.result ?? 'no answer'}',
    note:
        '${s.gun.label}. Saw ${s.seen?.label ?? 'nobody'}'
        '${s.seen != null
            ? ''
            : s.inView == 0
            ? ', none in the picture'
            : ', ${s.off?.toStringAsFixed(1) ?? '?'}° off'}'
        '${s.distance == null ? '' : ' at ${s.distance!.toStringAsFixed(1)} m'}'
        '${s.answer == null ? '' : '. ${s.answer} ms'}',
    end: Text(
      s.damage == null ? '' : '${s.damage}',
      style: ZText.display(17, color: Z.hit),
    ),
  );
}
