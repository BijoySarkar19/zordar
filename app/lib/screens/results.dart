import 'package:flutter/material.dart';

import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../rules/game_rules.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class ResultsView extends StatelessWidget {
  const ResultsView(this.match, {super.key, required this.onLeave});
  final MatchController match;
  final VoidCallback onLeave;

  static String title(PlayerSession s, MatchResult r) {
    final w = r.winner;
    if (w == null) return 'Draw';
    if (w == s.myTeam) return s.teamGame ? 'Your team won' : 'You won';
    if (s.teamGame) return 'Team ${w + 1} won';
    return '${r.rows.where((p) => p.team == w).firstOrNull?.name ?? 'Player'} '
        'won';
  }

  static String why(MatchResult r) => switch (r.why) {
    'time' => 'Time ran out.',
    'limit' => 'The score limit was reached.',
    'left' => 'Everyone else left.',
    'hostLeft' => "The host's phone left. These are the last scores.",
    _ => 'The host ended the match.',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: match,
    builder: (context, _) {
      final s = match.session, r = s.result;
      if (r == null) return const SizedBox.shrink();
      final teams = r.teams.keys.toList()
        ..sort((a, b) => r.teams[b]!.compareTo(r.teams[a]!));
      int order(ScoreRow a, ScoreRow b) {
        final t = s.teamGame
            ? teams.indexOf(a.team).compareTo(teams.indexOf(b.team))
            : 0;
        if (t != 0) return t;
        return b.kills != a.kills
            ? b.kills.compareTo(a.kills)
            : a.deaths.compareTo(b.deaths);
      }

      final rows = [...r.rows]..sort(order);
      final best = r.rows.where((p) => p.id == r.best).firstOrNull;
      return Panel(
        title: title(s, r),
        full: true,
        back: false,
        end: Row(
          children: [
            if (match.isHost && !s.lost) ...[
              _Top('Play again', hot: true, onTap: match.host!.again),
              const SizedBox(width: 10),
            ],
            _Top('Home', onTap: onLeave),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Reveal(
              order: 1,
              child: Words(
                '${why(r)}'
                '${match.isHost || s.lost ? '' : ' Stay here if the host wants to play again.'}',
              ),
            ),
            const SizedBox(height: 12),
            if (best != null)
              Reveal(order: 2, child: _Best(best, s.player(best.id)?.colour)),
            const SizedBox(height: 10),
            Reveal(order: 3, child: _line(context, null, s, r)),
            for (final (i, p) in rows.indexed)
              Reveal(order: 4 + i, child: _line(context, p, s, r)),
          ],
        ),
      );
    },
  );

  Widget _line(
    BuildContext context,
    ScoreRow? p,
    PlayerSession s,
    MatchResult r,
  ) {
    final head = p == null, me = p?.id == s.id;
    Widget number(String title, String? value, int flex) => Expanded(
      flex: flex,
      child: Text(
        value ?? title,
        textAlign: TextAlign.end,
        style: head
            ? ZText.body(13.5, color: Z.soft)
            : ZText.display(15, color: me ? Z.amber : Colors.white),
      ),
    );
    return Container(
      padding: EdgeInsets.symmetric(vertical: head ? 4 : 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x24FFFFFF))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 34,
            child: head
                ? const SizedBox()
                : Row(
                    children: [
                      Avatar(p.name, s.player(p.id)?.colour ?? 0, size: 32),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZText.body(16, weight: 600),
                        ),
                      ),
                      if (s.settings.mode != GameMode.solo) ...[
                        const SizedBox(width: 8),
                        Text(
                          'Team ${p.team + 1}',
                          style: ZText.body(
                            13.5,
                            color: p.team == s.myTeam ? Z.team : Z.soft,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
          number('Eliminations', p == null ? null : '${p.kills}', 16),
          number('Deaths', p == null ? null : '${p.deaths}', 14),
          number('Accuracy', p == null ? null : '${p.accuracy}%', 16),
          number('Damage', p == null ? null : '${p.damage}', 14),
        ],
      ),
    );
  }
}

class _Best extends StatelessWidget {
  const _Best(this.p, this.colour);
  final ScoreRow p;
  final int? colour;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const ZIcon(Ico.scores, size: 30, color: Z.amber),
      const SizedBox(width: 12),
      Text('Best player', style: ZText.body(16, color: Z.pale)),
      const SizedBox(width: 12),
      Avatar(p.name, colour ?? 0, size: 34),
      const SizedBox(width: 9),
      Flexible(
        child: Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ZText.display(18, color: Z.amber),
        ),
      ),
    ],
  );
}

class _Top extends StatelessWidget {
  const _Top(this.text, {required this.onTap, this.hot = false});
  final String text;
  final VoidCallback onTap;
  final bool hot;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: hot ? Z.hot : null,
        color: hot ? null : Colors.white.withValues(alpha: .13),
      ),
      child: Text(
        text,
        style: ZText.display(14, color: hot ? Z.ink : Colors.white),
      ),
    ),
  );
}
