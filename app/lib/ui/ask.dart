import 'package:flutter/material.dart';

import '../game.dart';
import 'theme.dart';
import 'widgets.dart';

/// Asks before something that is annoying to undo. Back means Cancel.
/// In a match it is [seeThrough], because the match goes on.
Future<bool> ask(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  bool seeThrough = false,
}) async =>
    await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        opaque: false,
        barrierColor: Z.night.withValues(alpha: seeThrough ? .2 : .6),
        barrierDismissible: true,
        barrierLabel: 'Cancel',
        transitionDuration: Duration(
          milliseconds: Game.of(context).calm ? 0 : 350,
        ),
        reverseTransitionDuration: Duration(
          milliseconds: Game.of(context).calm ? 0 : 180,
        ),
        pageBuilder: (_, _, _) => _Ask(title, text, yes, seeThrough ? .72 : 1),
        transitionsBuilder: (_, a, _, child) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: CurvedAnimation(
              parent: a,
              curve: Z.spring,
              reverseCurve: Curves.easeIn,
            ).drive(Tween(begin: .92, end: 1)),
            child: child,
          ),
        ),
      ),
    ) ??
    false;

class _Ask extends StatelessWidget {
  const _Ask(this.title, this.text, this.yes, this.solid);
  final String title, text, yes;
  final double solid;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          label: title,
          explicitChildNodes: true,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            margin: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Z.royal.withValues(alpha: solid),
                  Z.deep.withValues(alpha: solid),
                ],
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(26, 24, 26, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: ZText.display(22)),
                  const SizedBox(height: 10),
                  Words(text),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: GoButton(
                          'Cancel',
                          quiet: true,
                          onTap: () => Navigator.of(context).pop(false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GoButton(
                          yes,
                          onTap: () => Navigator.of(context).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
