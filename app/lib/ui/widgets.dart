import 'package:flutter/material.dart';

import '../game.dart';
import 'art.dart';
import 'theme.dart';

/// How big the screen is. Phones held sideways are short.
enum Space {
  small,
  normal,
  large;

  static Space of(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return h >= 600
        ? large
        : h < 372
        ? small
        : normal;
  }

  T pick<T>(T small, T normal, T large) => switch (this) {
    Space.small => small,
    Space.normal => normal,
    Space.large => large,
  };
}

/// A button that shrinks a little under the finger and clicks.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.selected,
    this.toggled,
    this.scale = .95,
    this.quiet = false,
  });
  final VoidCallback? onTap;
  final Widget child;
  final String? label;
  final bool? selected, toggled;
  final double scale;
  final bool quiet;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  void _tap() {
    if (!widget.quiet) Game.of(context).sounds.tap();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    return Semantics(
      button: widget.toggled == null,
      enabled: on,
      label: widget.label,
      selected: widget.selected,
      toggled: widget.toggled,
      excludeSemantics: widget.label != null,
      onTap: on ? _tap : null,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => _tap(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: on ? (_) => _set(true) : null,
          onTapUp: on ? (_) => _set(false) : null,
          onTapCancel: on ? () => _set(false) : null,
          onTap: on ? _tap : null,
          child: AnimatedScale(
            scale: _down ? widget.scale : 1,
            duration: Duration(milliseconds: _down ? 70 : 220),
            curve: Z.spring,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Rises and fades in once, a moment after the item before it.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    this.order = 0,
    this.pop = false,
    this.wait = 0,
    required this.child,
  });
  final int order, wait;

  /// Grows into place instead of rising.
  final bool pop;
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    final calm = Game.of(context).calm;
    // One controller that includes the wait, so nothing is left running.
    final wait = widget.wait + widget.order * 50;
    final all = wait + (widget.pop ? 420 : 480);
    _start = wait / all;
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: all),
      value: calm ? 1 : 0,
    );
    if (!calm) _c!.forward();
  }

  double _start = 0;

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final move = CurvedAnimation(
      parent: _c!,
      curve: Interval(_start, 1, curve: Z.spring),
    );
    final fade = CurvedAnimation(
      parent: _c!,
      curve: Interval(_start, _start + (1 - _start) * .5),
    );
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: move,
        child: widget.child,
        builder: (_, child) => widget.pop
            ? Transform.scale(scale: .4 + .6 * move.value, child: child)
            : Transform.translate(
                offset: Offset(0, 26 * (1 - move.value)),
                child: child,
              ),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, this.colour, {super.key, this.size = 38});
  final String name;
  final int colour;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty
        ? 'P'
        : name.trim().characters.first.toUpperCase();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Z.avatars[colour.clamp(0, Z.avatars.length - 1)],
      ),
      child: ExcludeSemantics(
        child: Text(
          letter,
          textScaler: TextScaler.noScaling,
          style: ZText.display(size * .4),
        ),
      ),
    );
  }
}

/// The main button on a panel.
class GoButton extends StatelessWidget {
  const GoButton(
    this.text, {
    super.key,
    required this.onTap,
    this.quiet = false,
    this.icon,
  });
  final String text;
  final VoidCallback? onTap;

  /// Plain instead of the warm gradient.
  final bool quiet;
  final Ico? icon;

  @override
  Widget build(BuildContext context) {
    final colour = quiet ? Colors.white : Z.ink;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: onTap == null ? .45 : 1,
      child: Press(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: Space.of(context).pick(48, 54, 64),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: quiet ? null : Z.hot,
            color: quiet ? Colors.white.withValues(alpha: .14) : null,
            boxShadow: quiet || onTap == null
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x44FF3B4A),
                      blurRadius: 24,
                      offset: Offset(0, 9),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                ZIcon(icon!, size: 22, color: colour, weight: 2.4),
                const SizedBox(width: 10),
              ],
              Flexible(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    text,
                    key: ValueKey(text),
                    textAlign: TextAlign.center,
                    style: ZText.display(16, color: colour),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round choice. White when chosen.
class Choice extends StatelessWidget {
  const Choice(
    this.text, {
    super.key,
    required this.on,
    required this.onTap,
    this.note,
  });
  final String text;
  final String? note;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    selected: on,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      decoration: BoxDecoration(
        color: on ? Colors.white : Colors.white.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            style: ZText.body(
              16,
              weight: 600,
              height: 1.2,
              color: on ? Z.night : Colors.white,
            ),
          ),
          if (note != null)
            Text(
              note!,
              style: ZText.body(
                12.5,
                height: 1.2,
                color: on ? const Color(0xFF3A4690) : Z.soft,
              ),
            ),
        ],
      ),
    ),
  );
}

class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.all,
    required this.value,
    required this.label,
    required this.onPick,
    this.note,
  });
  final List<T> all;
  final T value;
  final String Function(T) label;
  final String? Function(T)? note;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in all)
        Choice(
          label(v),
          note: note?.call(v),
          on: v == value,
          onTap: () => onPick(v),
        ),
    ],
  );
}

/// A line with a title, a note and something on the right.
class LineRow extends StatelessWidget {
  const LineRow(this.title, {super.key, this.note, this.end, this.start});
  final String title;
  final String? note;
  final Widget? end, start;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 58),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Color(0x24FFFFFF))),
    ),
    child: Row(
      children: [
        if (start != null) ...[start!, const SizedBox(width: 14)],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: ZText.body(16, height: 1.25)),
              if (note != null)
                Text(note!, style: ZText.body(14, color: Z.soft, height: 1.3)),
            ],
          ),
        ),
        if (end != null) ...[const SizedBox(width: 14), end!],
      ],
    ),
  );
}

class SwitchRow extends StatelessWidget {
  const SwitchRow(
    this.title, {
    super.key,
    this.note,
    required this.on,
    required this.onChanged,
  });
  final String title;
  final String? note;
  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onChanged == null ? null : () => onChanged!(!on),
    toggled: on,
    scale: .985,
    child: Opacity(
      opacity: onChanged == null ? .5 : 1,
      child: LineRow(
        title,
        note: note,
        end: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 54,
          height: 32,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: on ? Z.electric : Colors.white.withValues(alpha: .2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 320),
            curve: Z.spring,
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: 24),
            ),
          ),
        ),
      ),
    ),
  );
}

class LinkRow extends StatelessWidget {
  const LinkRow(this.title, {super.key, this.note, required this.onTap});
  final String title;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    scale: .985,
    child: LineRow(
      title,
      note: note,
      end: const ZIcon(Ico.next, size: 22, color: Z.soft),
    ),
  );
}

class Head extends StatelessWidget {
  const Head(this.text, {super.key, this.first = false});
  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: first ? 2 : Space.of(context).pick(10, 13, 22),
      bottom: Space.of(context).pick(5, 6, 9),
    ),
    child: Semantics(header: true, child: Text(text, style: ZText.display(16))),
  );
}

class Words extends StatelessWidget {
  const Words(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 560),
    child: Text(text, style: ZText.body(16, color: Z.pale, height: 1.45)),
  );
}

/// Two columns, each revealing its items in turn.
class TwoColumns extends StatelessWidget {
  const TwoColumns({
    super.key,
    required this.left,
    required this.right,
    this.weights = (1, 1),
  });
  final List<Widget> left, right;
  final (int, int) weights;

  @override
  Widget build(BuildContext context) {
    Widget side(List<Widget> items, int from) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, w) in items.indexed) Reveal(order: from + i, child: w),
      ],
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: weights.$1, child: side(left, 1)),
        SizedBox(width: Space.of(context).pick(22, 34, 56)),
        Expanded(flex: weights.$2, child: side(right, 2)),
      ],
    );
  }
}

/// Runs [builder] every frame with the seconds since it started. It stops
/// completely when the player wants less movement.
class Looping extends StatefulWidget {
  const Looping({
    super.key,
    required this.period,
    required this.builder,
    this.child,
    this.still = 0,
  });
  final Duration period;
  final double still;
  final Widget? child;
  final Widget Function(BuildContext, double, Widget?) builder;

  @override
  State<Looping> createState() => _LoopingState();
}

class _LoopingState extends State<Looping> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Game.of(context).calm) {
      _c
        ..stop()
        ..value = widget.still;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => widget.builder(context, _c.value, child),
  );
}
