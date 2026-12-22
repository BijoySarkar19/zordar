import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../rules/game_rules.dart';
import '../ui/panel.dart';
import '../ui/widgets.dart';
import 'match_flow.dart';
import 'permissions.dart';

class HostPanel extends StatefulWidget {
  const HostPanel({super.key});

  @override
  State<HostPanel> createState() => _HostPanelState();
}

class _HostPanelState extends State<HostPanel> {
  bool _opening = false;
  String? _problem;

  Future<void> _open() async {
    final game = Game.of(context);
    setState(() {
      _opening = true;
      _problem = null;
    });
    if (!await askForMatch(context, game, game.store.settings.arena)) {
      if (mounted) setState(() => _opening = false);
      return;
    }
    try {
      final c = await MatchController.asHost(game);
      if (!mounted) return c.dispose();
      await Navigator.of(
        context,
      ).pushReplacement(FadeRoute<void>((_) => MatchFlow(c)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _problem = 'The lobby could not open. Turn on Wi-Fi or your hotspot.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), store = game.store, rules = game.rules;
    final s = store.settings;
    return Panel(
      title: 'Host a match',
      child: TwoColumns(
        left: [
          const Head('Mode', first: true),
          Choices(
            all: GameMode.values,
            value: s.mode,
            label: (m) => m.label,
            onPick: (m) => store.change(() => store.settings = s.copy(mode: m)),
          ),
          const Head('Arena'),
          Choices(
            all: Arena.values,
            value: s.arena,
            label: (a) => a.label,
            onPick: (a) =>
                store.change(() => store.settings = s.copy(arena: a)),
          ),
          const Head('Match time'),
          Choices(
            all: rules.matchMinutes,
            value: s.minutes,
            label: (n) => '$n min',
            note: (n) => n == rules.recommendedMinutes ? 'Recommended' : null,
            onPick: (n) =>
                store.change(() => store.settings = s.copy(minutes: n)),
          ),
        ],
        right: [
          SwitchRow(
            'Show opponents on the map',
            note: 'Everyone is told before the match',
            on: s.showOpponents,
            onChanged: (v) =>
                store.change(() => store.settings = s.copy(showOpponents: v)),
          ),
          SwitchRow(
            'Score limit',
            note:
                'First ${s.mode == GameMode.solo ? 'player' : 'team'} to '
                '${rules.scoreLimit} wins',
            on: s.scoreLimit != null,
            onChanged: (v) => store.change(
              () => store.settings = s.copy(
                scoreLimit: () => v ? rules.scoreLimit : null,
              ),
            ),
          ),
          const SizedBox(height: 22),
          GoButton(
            _opening ? 'Opening' : 'Open lobby',
            onTap: _opening ? null : _open,
          ),
          if (_problem != null) ...[
            const SizedBox(height: 12),
            Words(_problem!),
          ],
        ],
      ),
    );
  }
}
