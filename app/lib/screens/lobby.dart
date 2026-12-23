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
  String? _picked;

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
                      'Scanning is your choice. It helps the game tell '
                      'players apart. Clear the floor, keep the lights on, '
                      'and walk.',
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

  /// The player the host picked to move, if they are still here.
  LobbyPlayer? _held(PlayerSession s) =>
      _picked == null ? null : s.player(_picked!);

  void _pick(PlayerSession s, LobbyPlayer p) {
    final held = _held(s);
    if (held == null || held.team == p.team) {
      // Picks this player, or lets go of them.
      setState(() => _picked = held?.id == p.id ? null : p.id);
      return;
    }
    widget.match.host!.swapPlayers(held.id, p.id);
    setState(() => _picked = null);
  }

  void _move(LobbyPlayer p, int team) {
    widget.match.host!.moveToTeam(p.id, team);
    setState(() => _picked = null);
  }

  Widget _teams(BuildContext context, PlayerSession s) {
    final rules = Game.of(context).rules.modes[s.settings.mode]!;
    final host = widget.match.isHost, held = host ? _held(s) : null;
    final used = s.players.fold(0, (a, p) => p.team > a ? p.team : a);
    // The host sees one empty team to move someone into, if there is room.
    final shown = (used + (host ? 2 : 1)).clamp(2, rules.maxTeams);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  !host
                      ? 'Teams form at random. Only the host can change them.'
                      : held == null
                      ? 'Teams form at random. Tap a player to move them.'
                      : 'Moving ${held.name}. Tap a team, or a player to '
                            'swap with.',
                  style: ZText.body(
                    14.5,
                    weight: 600,
                    color: held == null ? Z.soft : Z.amber,
                  ),
                ),
              ),
            ),
            if (host) ...[
              const SizedBox(width: 12),
              IntrinsicWidth(
                child: GoButton(
                  'Shuffle',
                  icon: Ico.shuffle,
                  quiet: true,
                  onTap: s.players.length < 2
                      ? null
                      : () {
                          widget.match.host!.shuffleTeams();
                          setState(() => _picked = null);
                        },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final across = (box.maxWidth / 162).floor().clamp(1, 3);
            final w = (box.maxWidth - 12 * (across - 1)) / across;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var t = 0; t < shown; t++)
                  SizedBox(width: w, child: _team(s, t, rules, held)),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _team(PlayerSession s, int team, ModeRules rules, LobbyPlayer? held) {
    final all = s.players.where((p) => p.team == team).toList();
    final mine = s.myTeam == team;
    final open =
        held != null && held.team != team && all.length < rules.teamSize;
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: mine ? .12 : .05),
        border: Border.all(
          color: open
              ? Z.amber
              : mine
              ? Z.team
              : const Color(0x33FFFFFF),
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
            Text(
              open ? 'Tap to move here' : 'Empty',
              style: ZText.body(14, color: open ? Z.amber : Z.soft),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: widget.match.isHost ? 0 : 6,
              children: [
                for (final p in all)
                  Reveal(
                    key: ValueKey(p.id),
                    pop: true,
                    child: widget.match.isHost
                        ? _movable(s, p, held)
                        : PlayerChip(p, small: true),
                  ),
              ],
            ),
        ],
      ),
    );
    if (!widget.match.isHost) return card;
    return Press(
      scale: .98,
      onTap: open ? () => _move(held, team) : null,
      child: card,
    );
  }

  Widget _movable(PlayerSession s, LobbyPlayer p, LobbyPlayer? held) => Press(
    label:
        '${p.name}, ${p.scanned ? 'outfit scanned' : 'not scanned'}. '
        '${held == null
            ? 'Tap to move'
            : held.id == p.id
            ? 'Tap to leave them here'
            : held.team == p.team
            ? 'Tap to move them instead'
            : 'Tap to swap with ${held.name}'}',
    selected: held?.id == p.id,
    onTap: () => _pick(s, p),
    // The space around it makes it easier to hit.
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: PlayerChip(p, small: true, picked: held?.id == p.id),
    ),
  );
}

class PlayerChip extends StatelessWidget {
  const PlayerChip(
    this.p, {
    super.key,
    this.small = false,
    this.picked = false,
  });
  final LobbyPlayer p;
  final bool small, picked;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${p.name}, ${p.scanned ? 'outfit scanned' : 'not scanned'}',
    excludeSemantics: true,
    child: Opacity(
      opacity: p.here ? 1 : .45,
      child: Container(
        padding: const EdgeInsets.only(right: 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: picked ? .24 : .11),
          borderRadius: BorderRadius.circular(22),
        ),
        // Drawn over the chip, so that picking it does not change its size.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: picked ? Z.amber : Colors.transparent,
            width: 2,
          ),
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
