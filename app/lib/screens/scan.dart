import 'dart:async';

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/player_session.dart';
import '../match/target_resolver.dart';
import '../ui/art.dart';
import '../ui/camera_frame.dart';
import '../ui/widgets.dart';
import '../vision/aim.dart';
import '../vision/native.dart';

/// Learns this player's clothes and body shape, so shots can be matched to
/// them. Nobody has to do it.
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
  bool _live = false, _done = false, _front = false;
  int _tries = 0;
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
    _listen(_game!);
    unawaited(_start(_game!));
  }

  void _listen(Game game) {
    _seen = game.phone.events.listen((e) {
      if (e is PeopleSeen) _look(e.frame);
      if (e is CameraBroke && mounted) {
        setState(() => _problem = CameraBroke.text);
      }
    });
  }

  Future<void> _start(Game game) async {
    final q = game.quality, mine = ++_tries;
    try {
      await game.phone.camera(
        CameraPlan(
          front: _front ? FrontCamera.scan : FrontCamera.off,
          model: game.model,
          width: q.width,
          people: 1,
          gap: q.gap,
        ),
      );
      if (mounted && mine == _tries) setState(() => _live = true);
    } catch (_) {
      if (!mounted || mine != _tries) return;
      setState(
        () => _problem = _front
            ? 'The front camera did not start. Try the back camera.'
            : 'The camera did not start.',
      );
    }
  }

  /// Starts again with the other camera. Pictures from the first do not count.
  void _turn() {
    if (_done) return;
    setState(() {
      _front = !_front;
      _live = false;
      _problem = null;
      _views.clear();
    });
    unawaited(_start(_game!));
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
    if (_done || !_live || !mounted) return;
    final p = const Aim().nearest(f);
    if (p == null || p.outfit.length != Outfit.length) return;
    if (!Outfit.hasTop(p.outfit)) return;
    setState(() => _views.add(p.outfit));
    if (_views.length < _needed) return;
    _done = true;
    widget.match.session.sendOutfit(Outfit.average(_views));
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
                : _front
                ? 'Lean this phone against something. Stand 2 metres back, so '
                      'you can see yourself from head to knees.'
                : 'Hand this phone to a friend. They stand 2 metres away and '
                      'point it at you, from head to knees.'),
      ),
      const SizedBox(height: 14),
      if (!_done) ...[
        GoButton(
          _front ? 'Use the back camera' : 'Use the front camera',
          icon: Ico.camera,
          quiet: true,
          onTap: _turn,
        ),
        const SizedBox(height: 10),
        GoButton(
          'Not now',
          quiet: true,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 14),
        const Words(
          'You can skip this. With three or more players, some shots at you '
          'may then not count.',
        ),
        const SizedBox(height: 10),
      ],
      const Words(
        'Only the colours of your clothes and the shape of your body are kept, '
        "as a short list of numbers on the host's phone. They are deleted "
        'after the match. Your face is not used, and no picture is saved.',
      ),
    ],
  );
}
