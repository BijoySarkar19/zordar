import 'dart:async';

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'lobby.dart';
import 'match_screen.dart';
import 'results.dart';

/// One match, from the lobby to the results.
class MatchFlow extends StatefulWidget {
  const MatchFlow(this.match, {super.key});
  final MatchController match;

  @override
  State<MatchFlow> createState() => _MatchFlowState();
}

class _MatchFlowState extends State<MatchFlow> {
  MatchController get _c => widget.match;
  PlayerPhase _phase = PlayerPhase.joining;

  @override
  void initState() {
    super.initState();
    _phase = _c.session.phase;
    _c.addListener(_changed);
  }

  void _changed() {
    final next = _c.session.phase;
    if (next == _phase) return;
    final playing =
        next == PlayerPhase.countdown || next == PlayerPhase.playing;
    if (playing) unawaited(_c.enterMatch());
    if (next == PlayerPhase.results || next == PlayerPhase.closed) {
      unawaited(_c.leaveMatch());
    }
    setState(() => _phase = next);
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _c.dispose();
    super.dispose();
  }

  void _leave() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final live =
        _phase == PlayerPhase.countdown || _phase == PlayerPhase.playing;
    return PopScope(
      canPop: !live,
      onPopInvokedWithResult: (popped, _) {
        // Back during a match opens the way out, so nobody leaves by accident.
        if (!popped) _c.session.stepOut();
      },
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: Game.of(context).calm ? 0 : 280),
          child: KeyedSubtree(
            key: ValueKey(live ? 'live' : _phase.name),
            child: switch (_phase) {
              PlayerPhase.joining => _Note(
                title: 'Joining',
                text: 'Saying hello to the host.',
                onBack: _leave,
              ),
              PlayerPhase.lobby => LobbyView(_c),
              PlayerPhase.countdown ||
              PlayerPhase.playing => MatchScreen(_c, onLeave: _leave),
              PlayerPhase.results => ResultsView(_c, onLeave: _leave),
              PlayerPhase.closed => _Note(
                title: 'Not connected',
                text: switch (_c.session.refused) {
                  'version' =>
                    'The host has a different version of ZORDAR. Update both '
                        'phones, then try again.',
                  'started' => 'That match has already started.',
                  'full' => 'That match is full.',
                  'late' => 'You were away for too long to come back.',
                  _ => 'The host closed the lobby or went out of reach.',
                },
                onBack: _leave,
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.title, required this.text, required this.onBack});
  final String title, text;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Panel(
    title: title,
    full: true,
    onBack: onBack,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Reveal(order: 1, child: Text(text, style: ZText.body(17))),
        const SizedBox(height: 22),
        Reveal(
          order: 2,
          child: GoButton('Back to home', quiet: true, onTap: onBack),
        ),
      ],
    ),
  );
}
