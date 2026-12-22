import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr/qr.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../rules/game_rules.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'scan.dart';

class LobbyView extends StatefulWidget {
  const LobbyView(this.match, {super.key});
  final MatchController match;

  @override
  State<LobbyView> createState() => _LobbyViewState();
}

class _LobbyViewState extends State<LobbyView> {
  Timer? _look;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    if (!widget.match.isHost) return;
    // A hotspot turned on after the lobby opened gives a new address.
    _look = Timer.periodic(
      const Duration(seconds: 3),
      (_) => widget.match.refreshCode(),
    );
  }

  @override
  void dispose() {
    _look?.cancel();
    super.dispose();
  }

  void _start() {
    final why = widget.match.host!.start();
    if (why != null) Game.of(context).sounds.play('empty');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.match,
    builder: (context, _) {
      final c = widget.match, s = c.session, set = s.settings;
      final me = s.player(s.id);
      final host = c.isHost;
      return Panel(
        title: host ? 'Your lobby' : 'Lobby',
        full: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (host) ...[
              Reveal(order: 1, child: _code(context)),
              SizedBox(width: Space.of(context).pick(22, 32, 56)),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Reveal(
                    order: 2,
                    child: Words(
                      '${set.mode.label}, ${set.arena.label.toLowerCase()}, '
                      '${set.minutes} minutes'
                      '${set.scoreLimit == null ? '' : ', first to ${set.scoreLimit}'}. '
                      '${set.showOpponents ? 'Opponents show on the map.' : 'Opponents do not show on the map.'}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Reveal(
                    order: 3,
                    child: Row(
                      children: [
                        Expanded(
                          child: GoButton(
                            me?.scanned == true
                                ? 'Outfit scanned'
                                : 'Scan outfit',
                            icon: me?.scanned == true ? Ico.check : Ico.shirt,
                            quiet: true,
                            onTap: () => context.screen<void>(ScanScreen(c)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GoButton(
                            host
                                ? s.problem ?? 'Start match'
                                : 'Waiting for the host',
                            onTap: host && s.problem == null ? _start : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (s.teamGame) _teams(context, s) else _everyone(s.players),
                  const SizedBox(height: 14),
                  Reveal(
                    order: 4,
                    child: Text(
                      'Scan everyone before you start. Clear the floor, keep '
                      'the lights on, and walk.',
                      style: ZText.body(14.5, color: Z.soft),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _code(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).height * .54).clamp(170.0, 320.0);
    final code = widget.match.code?.encode();
    final typed = widget.match.code?.typed;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 30,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: code == null
              ? Center(
                  child: Text(
                    'Turn on Wi-Fi or your hotspot to get a code',
                    textAlign: TextAlign.center,
                    style: ZText.body(15, weight: 600, color: Z.night),
                  ),
                )
              : Semantics(
                  image: true,
                  label: 'Match code for friends to scan',
                  child: CustomPaint(painter: CodePainter(code)),
                ),
        ),
        const SizedBox(height: 10),
        if (code != null)
          SizedBox(
            width: size,
            child: Press(
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: typed ?? code));
                if (mounted) setState(() => _copied = true);
              },
              label: typed == null
                  ? 'Copy the code'
                  : 'Code to type: ${typed.split('').join(' ')}. Tap to copy',
              child: Column(
                children: [
                  if (typed != null) ...[
                    Text(
                      'Or type this code',
                      style: ZText.body(14.5, color: Z.soft, weight: 600),
                    ),
                    FittedBox(child: Text(typed, style: ZText.display(22))),
                    const SizedBox(height: 2),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const ZIcon(Ico.copy, size: 18, color: Z.soft),
                      const SizedBox(width: 8),
                      Text(
                        _copied ? 'Copied' : 'Copy the code',
                        style: ZText.body(14.5, color: Z.soft, weight: 600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _everyone(List<LobbyPlayer> players) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final p in players)
        Reveal(key: ValueKey(p.id), pop: true, child: PlayerChip(p)),
    ],
  );

  Widget _teams(BuildContext context, PlayerSession s) {
    final rules = Game.of(context).rules.modes[s.settings.mode]!;
    final used = s.players.fold(0, (a, p) => p.team > a ? p.team : a);
    // Shows one empty team to move into, if there is room for another.
    final shown = (used + 2).clamp(2, rules.maxTeams);
    return LayoutBuilder(
      builder: (context, box) {
        final across = (box.maxWidth / 162).floor().clamp(1, 3);
        final w = (box.maxWidth - 12 * (across - 1)) / across;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (var t = 0; t < shown; t++)
              SizedBox(width: w, child: _team(s, t, rules)),
          ],
        );
      },
    );
  }

  Widget _team(PlayerSession s, int team, ModeRules rules) {
    final all = s.players.where((p) => p.team == team).toList();
    final mine = s.myTeam == team;
    return Press(
      label:
          'Team ${team + 1}, ${all.length} of ${rules.teamSize}. '
          '${mine ? 'Your team' : 'Tap to join'}',
      onTap: mine || all.length >= rules.teamSize
          ? null
          : () => s.pickTeam(team),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        constraints: const BoxConstraints(minHeight: 104),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withValues(alpha: mine ? .12 : .05),
          border: Border.all(
            color: mine ? Z.team : const Color(0x33FFFFFF),
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Team ${team + 1}', style: ZText.display(14)),
                ),
                Text(
                  mine ? 'Yours' : '${all.length}/${rules.teamSize}',
                  style: ZText.body(
                    13.5,
                    weight: 600,
                    color: mine ? Z.team : Z.soft,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (all.isEmpty)
              Text('Tap to join', style: ZText.body(14, color: Z.soft))
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in all)
                    Reveal(
                      key: ValueKey(p.id),
                      pop: true,
                      child: PlayerChip(p, small: true),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class PlayerChip extends StatelessWidget {
  const PlayerChip(this.p, {super.key, this.small = false});
  final LobbyPlayer p;
  final bool small;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${p.name}, ${p.scanned ? 'outfit scanned' : 'not scanned'}',
    excludeSemantics: true,
    child: Opacity(
      opacity: p.here ? 1 : .45,
      child: Container(
        padding: const EdgeInsets.only(right: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .11),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar(p.name, p.colour, size: small ? 30 : 40),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ZText.body(small ? 14 : 16, weight: 600),
              ),
            ),
            const SizedBox(width: 7),
            ZIcon(
              Ico.shirt,
              size: small ? 16 : 19,
              color: p.scanned ? Z.heal : Colors.white30,
            ),
          ],
        ),
      ),
    ),
  );
}

/// The match code as a picture. Black on white, so weak cameras can read it.
class CodePainter extends CustomPainter {
  CodePainter(this.text)
    : _code = QrImage(
        QrCode.fromData(data: text, errorCorrectLevel: QrErrorCorrectLevel.M),
      );
  final String text;
  final QrImage _code;

  @override
  void paint(Canvas canvas, Size size) {
    final n = _code.moduleCount, s = size.shortestSide / n;
    final p = Path();
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!_code.isDark(y, x)) continue;
        p.addRect(Rect.fromLTWH(x * s, y * s, s + .3, s + .3));
      }
    }
    canvas.drawPath(p, Paint()..color = Z.night);
  }

  @override
  bool shouldRepaint(CodePainter old) => old.text != text;
}
