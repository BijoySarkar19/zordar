import 'package:flutter/material.dart';

import '../game.dart';
import '../ui/art.dart';
import '../ui/panel.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'editor.dart';
import 'info.dart';
import 'practice.dart';
import 'profile.dart';

/// Shown once, before Home. Everything here can be changed later.
class FirstLaunch extends StatefulWidget {
  const FirstLaunch({super.key});

  @override
  State<FirstLaunch> createState() => _FirstLaunchState();
}

class _FirstLaunchState extends State<FirstLaunch> {
  int _step = 0;
  static const _steps = 6;

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_step + 1 < _steps) {
      setState(() => _step++);
    } else {
      final store = Game.of(context).store;
      store.change(() => store.ready = true);
    }
  }

  void _back() => setState(() => _step--);

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context), store = game.store;
    Widget page(String title, Widget child, {bool scroll = true}) => Panel(
      title: title,
      full: true,
      scroll: scroll,
      back: _step > 0,
      onBack: _back,
      end: _Dots(_step, _steps),
      child: child,
    );
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: ColoredBox(
        color: Z.night,
        child: AnimatedSwitcher(
          duration: Duration(milliseconds: game.calm ? 0 : 260),
          child: KeyedSubtree(
            key: ValueKey(_step),
            child: switch (_step) {
              0 => page(
                'Welcome to ZORDAR',
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const ProfileForm(),
                    const SizedBox(height: 22),
                    Reveal(order: 5, child: GoButton('Next', onTap: _next)),
                  ],
                ),
              ),
              1 => page(
                'Your camera is your aim',
                _Ask(
                  icon: Ico.camera,
                  text:
                      'Point your phone at other players to aim. ZORDAR works '
                      'out who is in your crosshair on this phone. The '
                      'picture is never saved or sent, unless you record a '
                      'video yourself.',
                  yes: 'Allow the camera',
                  onYes: () async {
                    await game.phone.permission('camera');
                    if (mounted) _next();
                  },
                  no: 'Not now',
                  onNo: _next,
                ),
              ),
              2 => page(
                'Share your reactions?',
                _Ask(
                  icon: Ico.videos,
                  text:
                      'When somebody hits you, they can see your face for a '
                      'moment. It goes straight to their phone over the '
                      'local network and is not kept. You can turn this on '
                      'or off at any time, even during a match.',
                  yes: 'Share my face',
                  onYes: () {
                    store.change(() => store.faceSharing = true);
                    _next();
                  },
                  no: 'Keep it off',
                  onNo: () {
                    store.change(() => store.faceSharing = false);
                    _next();
                  },
                ),
              ),
              3 => page('Play safely', SafetyRules(onOk: _next)),
              4 => page(
                'Practice',
                PracticeRange(onSkip: _next),
                scroll: false,
              ),
              _ => page(
                'Make it yours',
                _Ask(
                  icon: Ico.buttons,
                  text:
                      'Every button and display in a match can be moved, '
                      'resized and faded. You can do it now, or later from '
                      'Buttons on the Home screen.',
                  yes: 'Adjust the buttons',
                  onYes: () async {
                    await context.screen<void>(const EditorScreen());
                    if (mounted) _next();
                  },
                  no: 'Skip',
                  onNo: _next,
                ),
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _Ask extends StatelessWidget {
  const _Ask({
    required this.icon,
    required this.text,
    required this.yes,
    required this.onYes,
    required this.no,
    required this.onNo,
  });
  final Ico icon;
  final String text, yes, no;
  final VoidCallback onYes, onNo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TwoColumns(
      weights: const (6, 5),
      left: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Reveal(
              order: 1,
              pop: true,
              child: Container(
                width: 84,
                height: 84,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: Z.hot,
                ),
                child: ZIcon(icon, size: 42, color: Z.ink),
              ),
            ),
            const SizedBox(width: 22),
            Expanded(child: Words(text)),
          ],
        ),
      ],
      right: [
        GoButton(yes, onTap: onYes),
        const SizedBox(height: 10),
        GoButton(no, quiet: true, onTap: onNo),
      ],
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots(this.at, this.count);
  final int at, count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${at + 1} of $count',
    child: Row(
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: i == at ? 22 : 8,
            height: 8,
            margin: const EdgeInsets.only(left: 6),
            decoration: BoxDecoration(
              color: i == at ? Z.amber : Colors.white.withValues(alpha: .3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
