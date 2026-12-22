import 'dart:async';

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../match/target_resolver.dart';
import '../ui/camera_frame.dart';
import '../ui/widgets.dart';
import '../vision/aim.dart';
import '../vision/native.dart';

/// Learns this player's clothes, so shots can be matched to them.
class ScanScreen extends StatefulWidget {
  const ScanScreen(this.match, {super.key});
  final MatchController match;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  static const _needed = 12;
  StreamSubscription<PhoneEvent>? _seen;
  Game? _game;
  final List<List<double>> _views = [];
  bool _live = false, _done = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    widget.match.addListener(_matchChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_game != null) return;
    _game = Game.of(context);
    unawaited(_start(_game!));
  }

  Future<void> _start(Game game) async {
    _seen = game.phone.events.listen((e) {
      if (e is PeopleSeen) _look(e.frame);
      if (e is CameraBroke && mounted) {
        setState(() => _problem = CameraBroke.text);
      }
    });
    final q = game.quality;
    try {
      await game.phone.camera(
        CameraPlan(model: game.model, width: q.width, people: 1, gap: q.gap),
      );
      if (mounted) setState(() => _live = true);
    } catch (_) {
      if (mounted) setState(() => _problem = 'The camera did not start.');
    }
  }

  /// A match that starts takes the camera for itself.
  void _matchChanged() {
    if (widget.match.session.phase == PlayerPhase.lobby || !mounted) return;
    widget.match.removeListener(_matchChanged);
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    widget.match.removeListener(_matchChanged);
    _seen?.cancel();
    if (widget.match.session.phase == PlayerPhase.lobby) {
      _game?.phone.cameraStop().ignore();
    }
    super.dispose();
  }

  void _look(Frame f) {
    if (_done || !mounted) return;
    final p = const Aim().nearest(f);
    if (p == null || p.outfit.length != Outfit.length) return;
    setState(() => _views.add(p.outfit));
    if (_views.length < _needed) return;
    _done = true;
    widget.match.session.sendOutfit([
      for (var i = 0; i < Outfit.length; i++)
        _views.fold(0.0, (sum, v) => sum + v[i]) / _views.length,
    ]);
    _game!.sounds.play('heal');
    _game!.phone.vibrate(60).ignore();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) => CameraPage(
    title: _done ? 'Got it' : 'Scan your outfit',
    live: _live,
    tall: true,
    progress: _views.length / _needed,
    children: [
      Words(
        _problem ??
            (_done
                ? 'Other phones can now tell you apart.'
                : 'Hand this phone to a friend. They stand 2 metres away and '
                      'point it at you, from head to knees.'),
      ),
      const SizedBox(height: 12),
      const Words(
        'Only the colours of your clothes are kept, as a short list of '
        "numbers on the host's phone. They are deleted after the match.",
      ),
      const SizedBox(height: 18),
      if (!_done)
        GoButton(
          'Not now',
          quiet: true,
          onTap: () => Navigator.of(context).pop(),
        ),
    ],
  );
}
