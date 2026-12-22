import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../net/join_code.dart';
import '../net/protocol.dart';
import '../net/typed_code.dart';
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
          _problem = 'The camera did not start. Type the code instead.';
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

  Future<void> _tryTyped(String text) async {
    // The long code from an older copy still works when pasted.
    if (text.trim().startsWith('ZORDAR:')) return _try(text);
    if (_joining) return;
    final typed = TypedCode.read(text);
    if (typed == null) {
      setState(
        () => _problem = TypedCode.clean(text).length == 12
            ? "That code has a mistake in it. Check it against the host's "
                  'screen.'
            : 'The code has 12 letters and numbers.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _joining = true;
      _problem = null;
    });
    final code = await typed.open(await localAddresses());
    if (!mounted) return;
    setState(() => _joining = false);
    if (code == null) {
      setState(
        () => _problem = "Connect to the host's Wi-Fi or hotspot first.",
      );
      return;
    }
    await _try(code.encode());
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
            : "Connect to the host's Wi-Fi or hotspot, then scan their "
                  'code or type it.',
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
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [const _Groups()],
          style: ZText.display(19),
          onSubmitted: _tryTyped,
          decoration: InputDecoration(
            hintText: 'XXXX-XXXX-XXXX',
            hintStyle: ZText.display(19, color: Colors.white30),
            filled: true,
            fillColor: Z.night.withValues(alpha: .6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
        const SizedBox(height: 10),
        GoButton('Join', onTap: _joining ? null : () => _tryTyped(_typed.text)),
      ] else
        GoButton(
          'Type the code instead',
          quiet: true,
          onTap: _joining ? null : () => setState(() => _typing = true),
        ),
    ],
  );
}

/// Writes the code in capitals and puts the dashes in.
class _Groups extends TextInputFormatter {
  const _Groups();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    if (now.text.trim().startsWith('ZORDAR:')) return now;
    final all = TypedCode.clean(now.text);
    final s = all.length > 12 ? all.substring(0, 12) : all;
    final text = [
      for (var i = 0; i < s.length; i += 4)
        s.substring(i, i + 4 > s.length ? s.length : i + 4),
    ].join('-');
    // Keeps the cursor after the same letter.
    final end = now.selection.end;
    final before = end < 0
        ? s.length
        : TypedCode.clean(now.text.substring(0, end)).length.clamp(0, s.length);
    final at = before + (before > 0 ? (before - 1) ~/ 4 : 0);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}
