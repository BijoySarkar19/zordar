import 'dart:async';

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../ui/ask.dart';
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
  bool _asking = false;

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
    // The question no longer fits, and must not cover the start of a match.
    if (_asking) Navigator.of(context).pop(false);
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _c.dispose();
    super.dispose();
  }

  void _leave() => Navigator.of(context).pop();

  /// Nobody should leave by accident. The match does not wait for the answer.
  Future<void> _askToLeave() async {
    final lobby = _phase == PlayerPhase.lobby;
    _asking = true;
    final leave = await ask(
      context,
      title: lobby ? 'Leave the lobby?' : 'Quit this match?',
      text: _c.isHost
          ? 'You are the host, so this ends it for everyone.'
          : lobby
          ? 'You can join again with the same code.'
          : 'The match goes on without you.',
      yes: lobby ? 'Leave' : 'Quit',
      seeThrough: !lobby,
    );
    _asking = false;
    if (leave && mounted) _leave();
  }

  @override
  Widget build(BuildContext context) {
    final live =
        _phase == PlayerPhase.countdown || _phase == PlayerPhase.playing;
    return PopScope(
      canPop: !live && _phase != PlayerPhase.lobby,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_asking) unawaited(_askToLeave());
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
