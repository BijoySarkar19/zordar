import 'package:flutter/material.dart';

import 'art.dart';
import 'theme.dart';
import 'widgets.dart';

/// Slides up over the screen before it, which steps back and dims.
class PanelRoute<T> extends PageRoute<T> {
  PanelRoute(this.page);
  final WidgetBuilder page;

  @override
  bool get opaque => false;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => true;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> a,
    Animation<double> b,
  ) => page(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return SlideTransition(
      position: CurvedAnimation(
        parent: animation,
        curve: Z.spring,
        reverseCurve: Curves.easeInCubic,
      ).drive(Tween(begin: const Offset(0, 1.03), end: Offset.zero)),
      child: child,
    );
  }
}

/// Fades between full screens, such as into a match.
class FadeRoute<T> extends PageRouteBuilder<T> {
  FadeRoute(WidgetBuilder page)
    : super(
        pageBuilder: (context, _, _) => page(context),
        transitionDuration: const Duration(milliseconds: 350),
        reverseTransitionDuration: const Duration(milliseconds: 250),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      );
}

extension OpenPanel on BuildContext {
  Future<T?> panel<T>(Widget page) =>
      Navigator.of(this).push<T>(PanelRoute((_) => page));
  Future<T?> screen<T>(Widget page) =>
      Navigator.of(this).push<T>(FadeRoute((_) => page));
}

/// A page with a back button and a title, on the blue gradient.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.title,
    required this.child,
    this.end,
    this.onBack,
    this.scroll = true,
    this.full = false,
    this.back = true,
  });
  final String title;
  final Widget child;
  final Widget? end;
  final VoidCallback? onBack;
  final bool scroll, back;

  /// Fills the screen instead of leaving a gap at the top.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final side = EdgeInsets.only(
      left: safe.left > 22 ? safe.left : 22,
      right: safe.right > 22 ? safe.right : 22,
    );
    Widget centred(Widget w) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Padding(padding: side, child: w),
      ),
    );
    final page = Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          SizedBox(height: Space.of(context).pick(6, 10, 18)),
          centred(
            Row(
              children: [
                if (back) ...[
                  Press(
                    label: 'Back',
                    onTap: onBack ?? () => Navigator.of(context).maybePop(),
                    child: const SquareIcon(Ico.back),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.display(24),
                    ),
                  ),
                ),
                if (end != null) end!,
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: scroll
                ? SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: centred(
                      Padding(
                        padding: EdgeInsets.only(
                          top: 4,
                          bottom: 22 + MediaQuery.viewInsetsOf(context).bottom,
                        ),
                        child: child,
                      ),
                    ),
                  )
                : centred(child),
          ),
        ],
      ),
    );
    return Padding(
      padding: EdgeInsets.only(top: full ? 0 : size.height * .05),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: full
              ? null
              : const BorderRadius.vertical(top: Radius.circular(28)),
          gradient: const LinearGradient(
            begin: Alignment(-.6, -1),
            end: Alignment(.6, 1),
            colors: [Z.royal, Z.deep, Z.night],
            stops: [0, .45, 1],
          ),
        ),
        child: page,
      ),
    );
  }
}

class SquareIcon extends StatelessWidget {
  const SquareIcon(this.icon, {super.key});
  final Ico icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(14),
    ),
    child: ZIcon(icon),
  );
}
