import 'package:flutter/material.dart';

import '../game.dart';
import '../ui/hud_art.dart';
import '../ui/hud_layout.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Moves everything on the match screen. Changes are kept only by Save.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.onDone});

  /// Used on first launch instead of closing.
  final VoidCallback? onDone;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  List<HudLayout>? _all;
  int _at = 0;
  HudItem _picked = HudItem.fire;
  bool _hidden = false, _moving = false, _saved = false;

  HudLayout get _layout => _all![_at];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = Game.of(context).store;
    if (_all != null) return;
    _all = [for (final l in store.layouts) l.copy()];
    _at = store.layout;
  }

  void _close() =>
      widget.onDone == null ? Navigator.of(context).pop() : widget.onDone!();

  Future<void> _save() async {
    final store = Game.of(context).store;
    store.change(() {
      store.layouts = _all!;
      store.layout = _at;
    });
    setState(() => _saved = true);
    await Future<void>.delayed(const Duration(milliseconds: 550));
    if (mounted) _close();
  }

  void _change(HudPlace Function(HudPlace) f) {
    final rules = Game.of(context).rules;
    setState(() => _layout.set(rules, _picked, f(_layout[_picked])));
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final order = [
      for (final i in HudItem.values)
        if (i != _picked) i,
      _picked,
    ];
    return Material(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF26379E),
              Color(0xFF121A5C),
              Color(0xFF0B1145),
              Color(0xFF0B1145),
            ],
            stops: [0, .74, .74, 1],
          ),
        ),
        child: Stack(
          children: [
            // A lit doorway, to judge see-through items against.
            Positioned(
              left: screen.width * .33,
              top: screen.height * .1,
              width: screen.width * .24,
              height: screen.height * .64,
              child: const Opacity(
                opacity: .28,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFFFD27A), Color(0xFFFF7E3D)],
                    ),
                  ),
                ),
              ),
            ),
            for (final i in order) _item(i, screen),
            _tool(screen),
          ],
        ),
      ),
    );
  }

  Widget _item(HudItem i, Size screen) {
    final b = _layout.box(i, screen.width, screen.height);
    final touching = _layout.overlap(i, screen.width, screen.height) != null;
    final on = i == _picked;
    return Positioned(
      key: ValueKey(i),
      left: b.left,
      top: b.top,
      width: b.width,
      height: b.height,
      child: Semantics(
        button: true,
        selected: on,
        label: i.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _picked = i),
          onPanStart: (_) => setState(() {
            _picked = i;
            _moving = true;
          }),
          onPanUpdate: (d) => _change(
            // From where it really is, so it follows the finger at the edges.
            (p) => p.copy(
              x: p.x + d.delta.dx / screen.width * 100,
              y: p.y + d.delta.dy / screen.height * 100,
            ),
          ),
          onPanEnd: (_) => _settle(i, screen),
          onPanCancel: () => _settle(i, screen),
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: 1 - _layout[i].transparency / 100,
                child: CustomPaint(painter: HudPainter(i, HudData.sample)),
              ),
              Positioned(
                left: -5,
                top: -5,
                right: -5,
                bottom: -5,
                child: CustomPaint(
                  painter: _Outline(
                    colour: touching
                        ? Z.hit
                        : on
                        ? Z.amber
                        : const Color(0x59FFFFFF),
                    solid: on || touching,
                    width: on ? 2.5 : 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Stores the place on the screen, not where the finger went past the edge.
  void _settle(HudItem i, Size screen) {
    if (!_moving) return;
    final b = _layout.box(i, screen.width, screen.height);
    setState(() {
      _moving = false;
      _layout.set(
        Game.of(context).rules,
        i,
        _layout[i].copy(
          x: (b.left + b.width / 2) / screen.width * 100,
          y: (b.top + b.height / 2) / screen.height * 100,
        ),
      );
    });
  }

  Widget _tool(Size screen) {
    final rules = Game.of(context).rules;
    final place = _layout[_picked];
    final touch = _layout.overlap(_picked, screen.width, screen.height);
    final space = Space.of(context);
    final most = HudLayout.maxTransparency(rules, _picked);
    final head = Row(
      mainAxisSize: _hidden ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Flexible(
          fit: _hidden ? FlexFit.loose : FlexFit.tight,
          child: Text(
            _picked.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ZText.display(16),
          ),
        ),
        if (touch != null) ...[
          const SizedBox(width: 10),
          Text(
            'Touches ${touch.label.toLowerCase()}',
            style: ZText.body(13.5, color: const Color(0xFFFF9AA0)),
          ),
        ],
        const SizedBox(width: 12),
        _Small(
          _hidden ? 'Show' : 'Hide',
          onTap: () => setState(() => _hidden = !_hidden),
        ),
      ],
    );
    final gap = SizedBox(height: space.pick(4, 6, 12));
    final box = Container(
      width: _hidden ? null : (screen.width * .49).clamp(330.0, 440.0),
      padding: EdgeInsets.fromLTRB(16, space.pick(7, 10, 18), 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xF20A0F3D),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x77000000),
            blurRadius: 40,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: _hidden
          ? head
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                head,
                _slider(
                  'Size',
                  place.size,
                  rules.minButtonSize,
                  rules.maxButtonSize,
                  (v) => _change((p) => p.copy(size: v)),
                ),
                _slider(
                  'Transparency',
                  place.transparency,
                  0,
                  most,
                  (v) => _change((p) => p.copy(transparency: v)),
                ),
                gap,
                Row(
                  children: [
                    for (var i = 0; i < _all!.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _Small(
                          'Layout ${i + 1}',
                          on: i == _at,
                          onTap: () => setState(() => _at = i),
                        ),
                      ),
                    ],
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: _Small(
                        'Use for all',
                        onTap: () =>
                            setState(() => _layout.useForAll(rules, _picked)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _Small(
                        'Mirror',
                        onTap: () => setState(_layout.mirror),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _Small(
                        'Reset',
                        onTap: () =>
                            setState(() => _all![_at] = HudLayout.fresh()),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _Small(
                        _saved ? 'Saved' : 'Save',
                        hot: true,
                        onTap: _saved ? null : _save,
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
    return AnimatedAlign(
      duration: const Duration(milliseconds: 380),
      curve: Z.settle,
      alignment: Alignment(0, _hidden ? .55 : -.1),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: _moving ? .25 : 1,
        child: box,
      ),
    );
  }

  Widget _slider(
    String name,
    int value,
    int min,
    int max,
    ValueChanged<int> onChanged,
  ) => SizedBox(
    height: Space.of(context).pick(32, 38, 50),
    child: Row(
      children: [
        SizedBox(width: 100, child: Text(name, style: ZText.body(15))),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(
              context,
            ).copyWith(overlayShape: SliderComponentShape.noOverlay),
            child: Slider(
              min: min.toDouble(),
              max: max.toDouble(),
              value: value.clamp(min, max).toDouble(),
              semanticFormatterCallback: (v) => '$name ${v.round()} percent',
              onChanged: (v) => onChanged(v.round()),
            ),
          ),
        ),
        SizedBox(
          width: 50,
          child: Text(
            '$value%',
            textAlign: TextAlign.end,
            style: ZText.body(15, weight: 600),
          ),
        ),
      ],
    ),
  );
}

class _Small extends StatelessWidget {
  const _Small(
    this.text, {
    required this.onTap,
    this.on = false,
    this.hot = false,
  });
  final String text;
  final VoidCallback? onTap;
  final bool on, hot;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    selected: on ? true : null,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: Space.of(context).pick(34, 38, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: hot
            ? null
            : on
            ? Colors.white
            : Colors.white.withValues(alpha: .12),
        gradient: hot ? Z.hot : null,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Center(
        widthFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: ZText.body(
              14,
              weight: hot ? 700 : 600,
              color: hot
                  ? Z.ink
                  : on
                  ? Z.night
                  : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

class _Outline extends CustomPainter {
  _Outline({required this.colour, required this.solid, required this.width});
  final Color colour;
  final bool solid;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(11)),
      );
    final pen = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    if (solid) {
      canvas.drawPath(p, pen);
      return;
    }
    for (final m in p.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, d + 4), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Outline old) =>
      old.colour != colour || old.solid != solid || old.width != width;
}
