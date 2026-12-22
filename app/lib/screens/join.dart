import 'dart:async';

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../net/join_code.dart';
import '../net/protocol.dart';
import '../ui/camera_frame.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../vision/native.dart';
import 'match_flow.dart';
import 'permissions.dart';

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  StreamSubscription<PhoneEvent>? _seen;
  late final Game _game;
  final _typed = TextEditingController();
  bool _live = false, _typing = false, _joining = false, _started = false;
  String? _problem;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _game = Game.of(context);
    unawaited(_start());
  }

  Future<void> _start() async {
    if (!await askForCamera(context, _game)) {
      if (mounted) setState(() => _typing = true);
      return;
    }
    if (!mounted) return;
    _seen = _game.phone.events.listen((e) {
      if (e is CodeSeen) unawaited(_try(e.text));
    });
    try {
      await _game.phone.camera(const CameraPlan(back: BackCamera.qr));
      if (mounted) setState(() => _live = true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _typing = true;
          _problem = 'The camera did not start. Paste the code instead.';
        });
      }
    }
  }

  @override
  void dispose() {
    _seen?.cancel();
    _typed.dispose();
    // The match starts its own camera, so this one is stopped only on leaving.
    if (!_joining) _game.phone.cameraStop().ignore();
    super.dispose();
  }

  Future<void> _try(String text) async {
    if (_joining) return;
    final code = JoinCode.parse(text);
    if (code == null) {
      if (_problem == null) {
        setState(() => _problem = 'That is not a ZORDAR match code.');
      }
      return;
    }
    if (code.version != protocolVersion) {
      setState(
        () => _problem = code.version > protocolVersion
            ? 'The host has a newer ZORDAR. Update this phone first.'
            : 'The host has an older ZORDAR. They need to update.',
      );
      return;
    }
    setState(() {
      _joining = true;
      _problem = null;
    });
    _game.sounds.play('pickup');
    _game.phone.vibrate(40).ignore();
    await _game.phone.cameraStop();
    try {
      final c = await MatchController.asGuest(_game, code);
      if (!mounted) return c.dispose();
      await Navigator.of(
        context,
      ).pushReplacement(FadeRoute<void>((_) => MatchFlow(c)));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _joining = false;
        _live = false;
        _problem =
            "Could not reach the host. Join the host's Wi-Fi or hotspot, then "
            'try again.';
      });
      await _seen?.cancel();
      // Gives time to read this, and stops the same code trying at once.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) await _start();
    }
  }

  @override
  Widget build(BuildContext context) => CameraPage(
    title: 'Join a match',
    live: _live,
    sweep: _live && !_joining,
    progress: _joining ? 1 : null,
    children: [
      Words(
        _joining
            ? 'Found it. Connecting.'
            : "Connect to the host's Wi-Fi or hotspot, then point your camera "
                  'at their code.',
      ),
      if (_problem != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            _problem!,
            style: ZText.body(16, weight: 600, color: Z.amber),
          ),
        ),
      const SizedBox(height: 18),
      if (_typing) ...[
        TextField(
          controller: _typed,
          autocorrect: false,
          enableSuggestions: false,
          style: ZText.body(15),
          onSubmitted: _try,
          decoration: InputDecoration(
            hintText: 'Paste the code that starts with ZORDAR',
            hintStyle: ZText.body(15, color: Z.soft),
            filled: true,
            fillColor: Z.night.withValues(alpha: .6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 10),
        GoButton('Join', onTap: _joining ? null : () => _try(_typed.text)),
      ] else
        GoButton(
          'Paste a code instead',
          quiet: true,
          onTap: _joining ? null : () => setState(() => _typing = true),
        ),
    ],
  );
}
