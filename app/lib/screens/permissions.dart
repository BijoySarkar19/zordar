import 'package:flutter/material.dart';

import '../game.dart';
import '../rules/game_rules.dart';
import '../ui/panel.dart';
import '../ui/widgets.dart';

/// Asks for what a match needs. Returns false if the camera is not allowed.
Future<bool> askForMatch(BuildContext context, Game game, Arena arena) async {
  if (!await askForCamera(context, game)) return false;
  if (arena == Arena.outdoors) {
    // The match still works without it, only without a map.
    await game.phone.permission('location');
  }
  return true;
}

Future<bool> askForCamera(BuildContext context, Game game) async {
  final answer = await game.phone.permission('camera');
  if (answer == 'granted') return true;
  if (!context.mounted) return false;
  await context.panel<void>(_NeedCamera(blocked: answer == 'blocked'));
  return await game.phone.permission('camera') == 'granted';
}

class _NeedCamera extends StatelessWidget {
  const _NeedCamera({required this.blocked});
  final bool blocked;

  @override
  Widget build(BuildContext context) => Panel(
    title: 'ZORDAR needs the camera',
    child: TwoColumns(
      left: const [
        Words(
          'You aim with the back camera. The picture is used on this phone to '
          'see who is in your crosshair. It is never saved or sent, unless '
          'you record a video yourself.',
        ),
      ],
      right: [
        if (blocked)
          GoButton(
            'Open phone settings',
            onTap: () => Game.of(context).phone.openSettings(),
          ),
        if (blocked) const SizedBox(height: 10),
        GoButton(
          blocked ? 'I have allowed it' : 'Ask again',
          quiet: blocked,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}
