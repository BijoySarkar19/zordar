import 'package:flutter/material.dart';

import '../game.dart';
import '../store.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../vision/native.dart';
import 'host.dart';
import 'practice.dart';

/// Closes this panel and opens another in its place.
void _swap(BuildContext context, Widget page) =>
    Navigator.of(context).pushReplacement(PanelRoute<void>((_) => page));

String _day(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  String two(int n) => '$n'.padLeft(2, '0');
  return '${d.day} ${months[d.month - 1]}, ${two(d.hour)}:${two(d.minute)}';
}

class VideosPanel extends StatefulWidget {
  const VideosPanel({super.key});

  @override
  State<VideosPanel> createState() => _VideosPanelState();
}

class _VideosPanelState extends State<VideosPanel> {
  Future<List<SavedVideo>>? _videos;

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context);
    _videos ??= game.phone.videos();
    return Panel(
      title: 'Videos',
      child: FutureBuilder(
        future: _videos,
        builder: (context, found) {
          final all = found.data;
          if (all == null && !found.hasError) return const SizedBox(height: 80);
          if (all == null || all.isEmpty) return _empty(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, v) in all.indexed)
                Reveal(
                  order: i < 8 ? i + 1 : 8,
                  child: Press(
                    scale: .985,
                    onTap: () => game.phone.openVideo(v.uri),
                    child: LineRow(
                      _day(v.date),
                      note:
                          '${v.seconds ~/ 60} min ${v.seconds % 60} s, '
                          '${(v.bytes / 1048576).round()} MB',
                      start: const SquareIcon(Ico.play),
                      end: const ZIcon(Ico.next, size: 22, color: Z.soft),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              const Words(
                "These are also in your phone's gallery. Delete or share them "
                'from there.',
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty(BuildContext context) => TwoColumns(
    left: const [
      Head('Nothing recorded yet', first: true),
      Words('Tap the red button during a match to start.'),
      SizedBox(height: 10),
      Words(
        "Matches you record will show here, and in your phone's gallery as "
        'MP4 files. Everyone in the match sees a sign while you record.',
      ),
    ],
    right: [
      GoButton('Host a match', onTap: () => _swap(context, const HostPanel())),
    ],
  );
}

class ScoresPanel extends StatelessWidget {
  const ScoresPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Game.of(context).store;
    return Panel(
      title: 'Scores',
      child: TwoColumns(
        weights: const (2, 3),
        left: [
          const Head('Best practice score', first: true),
          Text('${store.practiceBest}', style: ZText.display(56, height: 1.1)),
          const Words('targets in 15 seconds'),
          const SizedBox(height: 18),
          GoButton(
            'Practice',
            onTap: () => _swap(context, const PracticePanel()),
          ),
        ],
        right: [
          const Head('Matches', first: true),
          if (store.matches.isEmpty)
            const Words(
              'Your results will show here after your first match. They stay '
              'on this phone.',
            )
          else
            for (final m in store.matches) _MatchLine(m),
        ],
      ),
    );
  }
}

class _MatchLine extends StatelessWidget {
  const _MatchLine(this.m);
  final PastMatch m;

  @override
  Widget build(BuildContext context) => LineRow(
    '${m.won == null
        ? 'Draw'
        : m.won!
        ? 'Won'
        : 'Lost'}, ${m.mode.label}',
    note: '${_day(m.when)}. ${m.accuracy}% accuracy, ${m.damage} damage',
    start: Container(
      width: 6,
      height: 38,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        color: m.won == null
            ? Z.soft
            : m.won!
            ? Z.heal
            : Z.hit,
      ),
    ),
    end: Text('${m.kills} / ${m.deaths}', style: ZText.display(17)),
  );
}

const safetyRules = [
  'Keep the lights on and clear the floor.',
  'Walk. Do not run, jump or climb.',
  'Look up from the screen before you move.',
  'Stay away from stairs, roads, roofs and water.',
  'Throw grenades with the button, never your phone.',
  'Agree on a word that stops play for everyone.',
];

class SafetyPanel extends StatelessWidget {
  const SafetyPanel({super.key});

  @override
  Widget build(BuildContext context) => Panel(
    title: 'Play safely',
    child: SafetyRules(onOk: () => Navigator.of(context).pop()),
  );
}

class SafetyRules extends StatelessWidget {
  const SafetyRules({super.key, required this.onOk});
  final VoidCallback onOk;

  @override
  Widget build(BuildContext context) {
    Widget rule(String t) => _Step(
      start: const ZIcon(Ico.check, color: Z.heal, weight: 2.6),
      child: Text(t, style: ZText.body(16)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TwoColumns(
          left: [
            for (var i = 0; i < safetyRules.length; i += 2)
              rule(safetyRules[i]),
          ],
          right: [
            for (var i = 1; i < safetyRules.length; i += 2)
              rule(safetyRules[i]),
          ],
        ),
        const SizedBox(height: 14),
        const Reveal(
          order: 5,
          child: Words(
            "Players must be at least 13, with a parent's permission if under "
            '18.',
          ),
        ),
        const SizedBox(height: 18),
        Reveal(order: 6, child: GoButton('OK', onTap: onOk)),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.start, required this.child});
  final Widget start, child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0x24FFFFFF))),
    ),
    child: Row(
      children: [
        start,
        const SizedBox(width: 16),
        Expanded(child: child),
      ],
    ),
  );
}

class HelpPanel extends StatelessWidget {
  const HelpPanel({super.key});

  static const _steps = [
    ('Host', 'One player shares Wi-Fi or a hotspot and picks the rules.'),
    ('Join', 'Everyone else scans or types the code. No sign-up.'),
    ('Play', 'Aim with the back camera, fire and take cover.'),
    ('Win', 'Top the score before time runs out.'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget step(int i) => _Step(
      start: SizedBox(
        width: 30,
        child: Text('${i + 1}', style: ZText.display(24, color: Z.amber)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_steps[i].$1, style: ZText.display(16)),
          const SizedBox(height: 2),
          Text(_steps[i].$2, style: ZText.body(15.5, color: Z.pale)),
        ],
      ),
    );
    return Panel(
      title: 'How to play',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TwoColumns(left: [step(0), step(2)], right: [step(1), step(3)]),
          TwoColumns(
            left: const [
              Head('In a match'),
              Words(
                'Hold Fire to keep shooting with a Rifle or SMG. For a '
                'grenade, tap it, look at the floor where it should land, then '
                'tap Fire. Close to an eliminated player, tap Pick up. Need a '
                'break? Tap Step out.',
              ),
            ],
            right: [
              const Head('Open source'),
              const Words(
                'ZORDAR is free and built in the open. Anyone can help with '
                'code, art, sound, testing or translation. Search for '
                'BijoySarkar19/zordar on GitHub.',
              ),
              const SizedBox(height: 10),
              LinkRow(
                'Licences',
                note: 'The open-source work inside ZORDAR',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'ZORDAR',
                  applicationLegalese: 'Apache License 2.0',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Reveal(
            order: 6,
            child: GoButton(
              'Try practice',
              onTap: () => _swap(context, const PracticePanel()),
            ),
          ),
        ],
      ),
    );
  }
}
