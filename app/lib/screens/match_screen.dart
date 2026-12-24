import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game.dart';
import '../match/match_controller.dart';
import '../match/match_engine.dart';
import '../match/player_session.dart';
import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/tuning.dart';
import '../ui/art.dart';
import '../ui/hud_art.dart';
import '../ui/hud_layout.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'match_effects.dart';

const _shade = [Shadow(color: Color(0xE604061C), blurRadius: 7)];

/// The countdown and the match, drawn over the live camera.
class MatchScreen extends StatefulWidget {
  const MatchScreen(this.match, {super.key, required this.onLeave});
  final MatchController match;
  final VoidCallback onLeave;

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with TickerProviderStateMixin {
  MatchController get c => widget.match;
  PlayerSession get s => c.session;

  late final Timer _clock;
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Moves the ring on the fire button while a slow gun gets ready.
  late final _ready = AnimationController(vsync: this);

  /// Makes the skull in the list jump out for a new elimination.
  late final _fell = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    value: 1,
  );

  /// When this phone first saw each elimination.
  final List<int> _fellAt = [];
  bool _drawing = false;
  int _count = 0;

  /// The whole list of eliminations is open.
  bool _listing = false;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    c.shots.addListener(_shot);
  }

  void _shot() {
    final gun = gunTuning[s.gun]!;
    if (gun.holds) return;
    _ready
      ..duration = Duration(milliseconds: gun.shotGap)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _clock.cancel();
    c.shots.removeListener(_shot);
    _spin.dispose();
    _ready.dispose();
    _fell.dispose();
    if (!_drawing) _face?.dispose();
    super.dispose();
  }

  int _beat = 0;

  void _tick() {
    if (!mounted) return;
    _beat++;
    final left = s.startAt - s.hostNow;
    if (s.phase == PlayerPhase.countdown) {
      final n = (left / 1000).ceil();
      if (n != _count && n >= 1 && n <= 3) {
        Game.of(context).sounds.play('count');
      }
      _count = n;
    }
    if (s.reloading && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!s.reloading && _spin.isAnimating) {
      _spin
        ..stop()
        ..value = 0;
    }
    if (_fellAt.length > s.kills.length) _fellAt.clear();
    if (_fellAt.length < s.kills.length) {
      while (_fellAt.length < s.kills.length) {
        _fellAt.add(s.hostNow);
      }
      if (!Game.of(context).calm) _fell.forward(from: 0);
    }
    if (c.recording && _beat.isEven) unawaited(_draw());
    setState(() {});
  }

  /// Sends the match display to the recorder. It is never seen on screen.
  Future<void> _draw() async {
    if (_drawing) return;
    _drawing = true;
    try {
      final game = Game.of(context);
      final image = await paintHud(
        game.store.hud,
        _data(game),
        const Size(960, 540),
        face: await _myFace(),
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (bytes != null && c.recording) {
        await game.phone.overlay(bytes.buffer.asUint8List(), 960, 540);
      }
    } catch (_) {
      // A missed drawing only leaves the last one in the video for longer.
    } finally {
      _drawing = false;
    }
  }

  Uint8List? _faceFrom;
  ui.Image? _face;

  /// Only this player's own face goes into the video. The others agreed to a
  /// short reaction, not to being recorded.
  Future<ui.Image?> _myFace() async {
    final jpeg = c.myFace;
    if (identical(jpeg, _faceFrom)) return _face;
    final image = jpeg == null ? null : await decodeImageFromList(jpeg);
    _face?.dispose();
    _faceFrom = jpeg;
    return _face = image;
  }

  HudData _data(Game game) {
    final rules = game.rules;
    final left = math.max(0, s.timeLeft) + 999;
    final others = s.teamScores.entries.where((e) => e.key != s.myTeam);
    final near = c.note;
    final healing = s.state == LifeState.healing;
    return HudData(
      dots: [
        for (final d in s.dots)
          if (d.id != s.id) _dot(d),
      ],
      me: Offset(s.mySpot?.x ?? 0, s.mySpot?.y ?? 0),
      radius: s.arenaRadius,
      noteName: near?.title,
      noteGun: near?.gun ?? '',
      noteDamage: near?.damage ?? 0,
      noteMine: near?.mine ?? false,
      time:
          '${'${left ~/ 60000}'.padLeft(2, '0')}:'
          '${'${left ~/ 1000 % 60}'.padLeft(2, '0')}',
      mine: s.teamScores[s.myTeam] ?? 0,
      best: others.fold(0, (a, e) => math.max(a, e.value)),
      goal: s.settings.scoreLimit,
      kills: [for (final k in s.kills) _killLine(k)],
      fresh: _fellAt.where((at) => s.hostNow - at < 5000).length,
      out: _isOut,
      sharing: c.sharing,
      recording: c.recording,
      canRecord: c.canRecord && !c.savingVideo,
      steppedOut: s.state == LifeState.steppedOut,
      health: s.health,
      fullHealth: rules.health,
      hurt: s.hurt,
      heals: s.heals,
      healing: healing
          ? 1 - (s.until - s.hostNow) / math.max(1, rules.healTime)
          : null,
      guns: (s.guns[s.hand], s.guns[1 - s.hand]),
      ammo: (s.ammo[s.hand], s.ammo[1 - s.hand]),
      grenades: s.grenades,
      aimingGrenade: s.state == LifeState.aimingGrenade,
      zoomed: c.zoomed,
      reloading: s.reloading,
      canAct:
          !s.lost &&
          (s.state == LifeState.aimingGrenade ||
              s.state == LifeState.alive && !s.reloading),
    );
  }

  bool get _isOut =>
      s.state == LifeState.eliminated || s.state == LifeState.steppedOut;

  KillLine _killLine(Kill k) => KillLine(
    k.by.id == k.to.id ? '' : k.by.name,
    k.gun,
    k.to.name,
    byUs: k.by.team == s.myTeam,
    toUs: k.to.team == s.myTeam,
  );

  HudDot _dot(MapDot d) {
    final place = Offset(d.spot.x, d.spot.y);
    if (d.team == s.myTeam) {
      return HudDot(place, Z.team, DotShape.circle, out: d.out);
    }
    if (!s.teamGame) return HudDot(place, Z.hit, DotShape.diamond, out: d.out);
    // Numbered without my own team, so the first opponents are always red.
    final n = d.team > s.myTeam ? d.team - 1 : d.team;
    const shapes = [
      DotShape.diamond,
      DotShape.triangle,
      DotShape.square,
      DotShape.hexagon,
      DotShape.star,
    ];
    return HudDot(
      place,
      Z.teams[n % Z.teams.length],
      shapes[n % shapes.length],
      out: d.out,
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = Game.of(context);
    if (s.phase == PlayerPhase.countdown) return _countdown(game);
    final data = _data(game);
    final size = MediaQuery.sizeOf(context);
    final layout = game.store.hud;
    HudPainter.soft = game.quality.rich;
    final aiming = s.state == LifeState.aimingGrenade;
    return Stack(
      fit: StackFit.expand,
      children: [
        _Flashes(
          c,
          calm: game.calm,
          low: !_isOut && s.health <= game.rules.health / 4,
        ),
        if (s.state == LifeState.eliminated)
          DeathScene(
            left: () => s.until - s.hostNow,
            all: game.rules.respawnWait,
            calm: game.calm,
            fell: c.eliminatedBy != null,
          ),
        if (!_isOut && game.store.blood)
          HeadSplash(c, calm: game.calm, rich: game.quality.rich),
        if (aiming)
          CustomPaint(
            painter: _Landing(tilt: c.tilt, sees: c.sees, rules: game.rules),
          ),
        if (!aiming && !_isOut) _Sight(c),
        if (!_isOut) KillMark(c, calm: game.calm),
        for (final i in HudItem.values)
          if (!data.hides(i)) _item(i, layout, data, size),
        _centre(context, game, size),
        _top(game, size),
      ],
    );
  }

  Widget _countdown(Game game) {
    final n = _count;
    return Center(
      child: n > 3 || n < 1
          ? Text(
              n > 3 ? 'Get ready' : 'Go',
              style: ZText.display(44).copyWith(shadows: _shade),
            )
          : TweenAnimationBuilder<double>(
              key: ValueKey(n),
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: game.calm ? 0 : 520),
              curve: Z.settle,
              builder: (_, t, child) => Opacity(
                opacity: t.clamp(0, 1),
                child: Transform.scale(scale: 2.2 - 1.2 * t, child: child),
              ),
              child: Text(
                '$n',
                textScaler: TextScaler.noScaling,
                style: ZText.display(
                  MediaQuery.sizeOf(context).height * .38,
                  height: 1,
                ).copyWith(shadows: _shade),
              ),
            ),
    );
  }

  Widget _item(HudItem i, HudLayout layout, HudData data, Size size) {
    if (i == HudItem.face && !c.showFaceBox) return const SizedBox.shrink();
    final b = layout.box(i, size.width, size.height);
    if (i == HudItem.kills && _listing) {
      // Down to the body image, however tall the screen is.
      final body = layout.box(HudItem.body, size.width, size.height);
      final below = body.top > b.top + b.height ? body.top : size.height;
      return Positioned(
        key: const ValueKey('all kills'),
        left: b.left,
        top: b.top,
        width: b.width,
        height: math.max(b.height, below - b.top - 8),
        child: _AllKills(
          data,
          unit: b.width / i.width,
          onClose: () => setState(() => _listing = false),
        ),
      );
    }
    final Widget art = i == HudItem.face
        ? _FaceBox(c)
        : CustomPaint(
            painter: HudPainter(
              i,
              data,
              heading: i == HudItem.map ? c.direction : null,
              spin: switch (i) {
                HudItem.reload => _spin,
                HudItem.fire => _ready,
                HudItem.kills => _fell,
                _ => null,
              },
              charge: i == HudItem.fire && !gunTuning[s.gun]!.holds
                  ? () => s.charge
                  : null,
            ),
          );
    final (String, VoidCallback)? action = switch (i) {
      HudItem.camera => (
        c.sharing ? 'Turn the front camera off' : 'Turn the front camera on',
        () => c.setSharing(!c.sharing),
      ),
      HudItem.record => (
        c.recording ? 'Stop recording' : 'Record',
        c.toggleRecording,
      ),
      HudItem.stepOut => (
        data.steppedOut ? 'Step in' : 'Step out',
        data.steppedOut ? s.stepIn : s.stepOut,
      ),
      HudItem.heal => ('Heal, ${s.heals} left', c.heal),
      HudItem.gunOnShoulder => ('Swap guns', c.swap),
      HudItem.kills when data.kills.isNotEmpty => (
        'Show all ${data.kills.length} eliminations',
        () => setState(() => _listing = true),
      ),
      HudItem.grenade => (
        data.aimingGrenade
            ? 'Cancel the grenade'
            : 'Grenade, ${s.grenades} left',
        c.grenade,
      ),
      HudItem.aim => ('Aim', c.toggleZoom),
      HudItem.reload || HudItem.gunInHand => ('Reload', c.reload),
      _ => null,
    };
    Widget w = RepaintBoundary(
      child: Opacity(opacity: 1 - layout[i].transparency / 100, child: art),
    );
    if (i == HudItem.fire) {
      w = _Hold(label: 'Fire', onHold: c.holdFire, child: w);
    } else if (action != null) {
      w = _Hold(
        label: action.$1,
        onHold: (down) {
          if (down) action.$2();
        },
        child: w,
      );
    } else {
      w = IgnorePointer(child: w);
    }
    return Positioned(
      key: ValueKey(i),
      left: b.left,
      top: b.top,
      width: b.width,
      height: b.height,
      child: w,
    );
  }

  int _seconds(int until) => math.max(0, ((until - s.hostNow) / 1000).ceil());

  Widget _centre(BuildContext context, Game game, Size size) {
    final gap = SizedBox(height: size.height * .025);
    final List<Widget> lines;
    switch (s.state) {
      case LifeState.eliminated:
        final by = c.eliminatedBy;
        lines = [
          // Below the picture and the ring, which tell the same.
          SizedBox(height: size.height * .68),
          by != null
              ? _say('Eliminated by $by', 15)
              : _say('Back in the match soon', 15, plain: true),
        ];
      case LifeState.steppedOut:
        lines = [
          _say('You stepped out', 24),
          const SizedBox(height: 6),
          _say(
            'The match goes on. Nobody can hit you while you are out.',
            16,
            plain: true,
          ),
          gap,
          gap,
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _Line('Step in', colour: Z.amber, onTap: s.stepIn),
              _Line('Leave match', onTap: widget.onLeave),
              if (c.isHost) _Line('End for everyone', onTap: c.host!.endMatch),
            ],
          ),
        ];
      case LifeState.protected:
        lines = [
          SizedBox(height: size.height * .34),
          _say('Protected for ${_seconds(s.until)}', 17, colour: Z.team),
        ];
      case LifeState.alive when c.canPickUp:
        lines = [
          SizedBox(height: size.height * .36),
          _Line('Pick up', colour: Z.amber, onTap: c.pickup),
        ];
      default:
        lines = const [];
    }
    return Center(
      child: IgnorePointer(
        ignoring: lines.isEmpty,
        child: Column(mainAxisSize: MainAxisSize.min, children: lines),
      ),
    );
  }

  static Widget _say(
    String text,
    double size, {
    Color colour = Colors.white,
    bool plain = false,
  }) => Text(
    text,
    textAlign: TextAlign.center,
    style:
        (plain
                ? ZText.body(size, color: colour, weight: 500)
                : ZText.display(size, color: colour))
            .copyWith(shadows: _shade),
  );

  /// Who is making a video. Everyone sees it, the player who records too.
  String? _filming() {
    final me = s.player(s.id)?.name;
    final names = [
      if (c.recording) 'You',
      for (final n in s.recorders)
        if (n != me) n,
    ];
    if (names.isEmpty) return null;
    final one = names.length == 1 && !c.recording;
    return '${names.join(' and ')} ${one ? 'is' : 'are'} recording';
  }

  /// Countdown rings, warnings and short messages, below the timer.
  Widget _top(Game game, Size size) {
    final unit = size.height / HudItem.designHeight;
    final warn = c.warning, grenade = s.warning;
    final aiming = s.state == LifeState.aimingGrenade;
    final filming = _filming();
    final toast = c.cameraProblem ?? c.toast, ends = c.endsIn;
    return Positioned(
      left: size.width * .27,
      right: size.width * .27,
      top: 74 * unit,
      child: Column(
        children: [
          if (aiming)
            _Fuse(left: s.until - s.hostNow, all: game.rules.grenadeCountdown),
          if (aiming)
            ListenableBuilder(
              listenable: c.tilt,
              builder: (_, _) => Opacity(
                opacity: c.throwRange < game.rules.outerRadius ? 1 : 0,
                child: _say(
                  'Too close. It would hurt you too',
                  14,
                  plain: true,
                  colour: Z.amber,
                ),
              ),
            ),
          if (grenade != null)
            ValueListenableBuilder(
              valueListenable: c.direction,
              builder: (_, heading, _) => _Danger(
                turned: turn(heading, grenade.bearing),
                metres: grenade.distance,
                left: grenade.at - s.hostNow,
              ),
            ),
          if (ends != null)
            _Ending(
              left: ends,
              title: s.lost ? 'Host lost' : 'Everyone else is gone',
              text: s.lost ? 'Trying to connect again.' : 'Waiting for them.',
              calm: game.calm,
            ),
          if (warn != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ZIcon(Ico.warning, size: 22, color: Z.amber),
                        const SizedBox(width: 8),
                        Flexible(child: _say(warn.title, 17, colour: Z.amber)),
                      ],
                    ),
                    const SizedBox(height: 3),
                    _say(warn.text, 15, plain: true),
                    const SizedBox(height: 7),
                    _Line('OK', onTap: c.okWarning, small: true),
                  ],
                ),
              ),
            )
          else if (toast != null)
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _say(toast, 16, plain: true),
              ),
            ),
          if (filming != null)
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _say(
                  filming,
                  13.5,
                  plain: true,
                  colour: const Color(0xFFFF9AA0),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Counts down to the end of a match that lost its connection.
class _Ending extends StatelessWidget {
  const _Ending({
    required this.left,
    required this.title,
    required this.text,
    required this.calm,
  });
  final int left;
  final String title, text;
  final bool calm;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Semantics(
      liveRegion: true,
      label: '$title. The match ends in $left seconds',
      child: ExcludeSemantics(
        child: Column(
          children: [
            _MatchScreenState._say(title, 17, colour: Z.amber),
            const SizedBox(height: 2),
            _MatchScreenState._say('$text The match ends in', 14, plain: true),
            TweenAnimationBuilder<double>(
              key: ValueKey(left),
              tween: Tween(begin: calm ? 1 : 1.35, end: 1),
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
              builder: (_, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: _MatchScreenState._say(
                '$left',
                40,
                colour: left <= 3 ? Z.hit : Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Acts at the first touch and works while other fingers are down.
class _Hold extends StatefulWidget {
  const _Hold({required this.label, required this.onHold, required this.child});
  final String label;
  final ValueChanged<bool> onHold;
  final Widget child;

  @override
  State<_Hold> createState() => _HoldState();
}

class _HoldState extends State<_Hold> {
  int? _finger;

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    if (mounted) setState(() {});
    widget.onHold(false);
  }

  @override
  void dispose() {
    // The button can go away under a finger, when its owner is eliminated.
    if (_finger != null) {
      _finger = null;
      widget.onHold(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    onTap: () {
      widget.onHold(true);
      widget.onHold(false);
    },
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_finger != null) return;
        setState(() => _finger = e.pointer);
        widget.onHold(true);
      },
      onPointerUp: _up,
      onPointerCancel: _up,
      child: AnimatedScale(
        scale: _finger == null ? 1 : .9,
        duration: Duration(milliseconds: _finger == null ? 200 : 50),
        curve: Z.settle,
        child: widget.child,
      ),
    ),
  );
}

/// An outlined, see-through button for the middle of the match screen.
class _Line extends StatelessWidget {
  const _Line(
    this.text, {
    required this.onTap,
    this.colour = Colors.white,
    this.small = false,
  });
  final String text;
  final VoidCallback onTap;
  final Color colour;
  final bool small;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    child: Container(
      constraints: BoxConstraints(minHeight: small ? 40 : 48, minWidth: 76),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0x1A04061C),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colour, width: 2),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          text,
          style: ZText.display(
            small ? 14 : 15,
            color: colour,
          ).copyWith(shadows: _shade),
        ),
      ),
    ),
  );
}

/// Every elimination so far, newest first. It scrolls, and a tap closes it.
class _AllKills extends StatelessWidget {
  const _AllKills(this.data, {required this.unit, required this.onClose});
  final HudData data;
  final double unit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final all = data.kills;
    return Semantics(
      button: true,
      label: 'Close the list of eliminations',
      onTap: onClose,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(6 * unit, 0, 0, 5 * unit),
              child: Row(
                children: [
                  Text(
                    '${all.length} so far',
                    textScaler: TextScaler.noScaling,
                    style: ZText.body(
                      14.5 * unit,
                      color: Z.amber,
                      weight: 600,
                      height: 1.1,
                    ).copyWith(shadows: _shade),
                  ),
                  SizedBox(width: 8 * unit),
                  ZIcon(Ico.close, size: 15 * unit, color: Z.amber),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemExtent: KillLine.height * unit,
                itemCount: all.length,
                itemBuilder: (_, i) => CustomPaint(
                  painter: KillPainter(all[all.length - 1 - i], unit),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaceBox extends StatelessWidget {
  const _FaceBox(this.c);
  final MatchController c;

  @override
  Widget build(BuildContext context) {
    final other = c.theirFace, face = other ?? c.myFace;
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: face == null
              ? const SizedBox()
              : Transform.flip(
                  // Pictures arrive as in a mirror, which is how people
                  // expect to see themselves, but not each other.
                  flipX: other != null,
                  child: Image.memory(
                    face,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: other == null ? Colors.white : Z.amber,
              width: 2,
            ),
          ),
        ),
        if (other != null && c.theirName != null)
          Positioned(
            left: 4,
            right: 4,
            bottom: 3,
            child: Text(
              c.theirName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ZText.body(11, weight: 600).copyWith(shadows: _shade),
            ),
          ),
      ],
    );
  }
}

/// The crosshair, with a kick for each shot and a mark for each hit.
class _Sight extends StatefulWidget {
  const _Sight(this.c);
  final MatchController c;

  @override
  State<_Sight> createState() => _SightState();
}

class _SightState extends State<_Sight> with TickerProviderStateMixin {
  late final _kick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );
  late final _mark = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.c.shots.addListener(_shot);
    widget.c.marks.addListener(_hit);
  }

  void _shot() => _kick.forward(from: 0);
  void _hit() => _mark.forward(from: 0);

  @override
  void dispose() {
    widget.c.shots.removeListener(_shot);
    widget.c.marks.removeListener(_hit);
    _kick.dispose();
    _mark.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).height * .156;
    return Center(
      child: IgnorePointer(
        child: SizedBox.square(
          dimension: size,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: Listenable.merge([_kick, _mark, widget.c.locked]),
              builder: (_, child) => CustomPaint(
                painter: CrosshairPainter(
                  colour: widget.c.locked.value == null ? Colors.white : Z.hit,
                  kick: 1 - Curves.easeOut.transform(_kick.value),
                ),
                foregroundPainter: _mark.isCompleted
                    ? null
                    : _MarkPainter(_mark.value, head: widget.c.lastMarkHead),
                child: child,
              ),
              child: _Part(widget.c.locked),
            ),
          ),
        ),
      ),
    );
  }
}

/// Names the part under the crosshair, just below it.
class _Part extends StatelessWidget {
  const _Part(this.part);
  final ValueNotifier<BodyPart?> part;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: part,
    builder: (_, p, _) => p == null
        ? const SizedBox.expand()
        : OverflowBox(
            maxWidth: 200,
            alignment: Alignment.bottomCenter,
            child: FractionalTranslation(
              translation: const Offset(0, 1.05),
              child: Text(
                switch (p.area) {
                  HitArea.head => 'Head',
                  HitArea.body => 'Body',
                  HitArea.limb =>
                    p == BodyPart.leftArm || p == BodyPart.rightArm
                        ? 'Arm'
                        : 'Leg',
                },
                textAlign: TextAlign.center,
                style: ZText.display(
                  12,
                  color: p.area == HitArea.head ? Z.amber : Colors.white,
                ).copyWith(shadows: _shade),
              ),
            ),
          ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, {required this.head});
  final double t;
  final bool head;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero), r = size.width / 2;
    final out = Curves.easeOut.transform(t);
    final pen = Paint()
      ..color = (head ? Z.amber : Colors.white).withValues(alpha: 1 - t * t)
      ..strokeWidth = head ? 5 : 3.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final d = Offset.fromDirection(math.pi / 4 + i * math.pi / 2);
      canvas.drawLine(
        o + d * r * (.52 + .18 * out),
        o + d * r * (.86 + .3 * out),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t;
}

/// Red edges when hurt and warm edges for a blast. Never more than three
/// flashes a second, for people who are sensitive to them.
class _Flashes extends StatefulWidget {
  const _Flashes(this.c, {required this.calm, required this.low});
  final MatchController c;
  final bool calm, low;

  @override
  State<_Flashes> createState() => _FlashesState();
}

class _FlashesState extends State<_Flashes>
    with SingleTickerProviderStateMixin {
  late final _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  final _since = Stopwatch()..start();
  Color _colour = Z.hit;

  @override
  void initState() {
    super.initState();
    widget.c.hurts.addListener(_hurt);
    widget.c.blasts.addListener(_blast);
  }

  void _hurt() => _flash(Z.hit);
  void _blast() => _flash(Z.amber);

  void _flash(Color colour) {
    if (_since.elapsedMilliseconds < 380) return;
    _since.reset();
    _colour = colour;
    _t.forward(from: 0);
  }

  @override
  void dispose() {
    widget.c.hurts.removeListener(_hurt);
    widget.c.blasts.removeListener(_blast);
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, _) {
          final flash = (1 - _t.value) * (widget.calm ? .3 : .62);
          final alpha = math.max(flash, widget.low ? .2 : 0.0);
          if (alpha <= .005) return const SizedBox.expand();
          final colour = flash > .2 ? _colour : Z.hit;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 1.05,
                colors: [
                  colour.withValues(alpha: 0),
                  colour.withValues(alpha: alpha),
                ],
                stops: const [.55, 1],
              ),
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    ),
  );
}

/// The ring and number that count down to a blast.
class _Fuse extends StatelessWidget {
  const _Fuse({required this.left, required this.all});
  final int left, all;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 58,
    child: CustomPaint(
      painter: _FusePainter((left / all).clamp(0, 1)),
      child: Center(
        child: Text(
          '${math.max(0, (left / 1000).ceil())}',
          style: ZText.display(24, height: 1).copyWith(shadows: _shade),
        ),
      ),
    ),
  );
}

class _FusePainter extends CustomPainter {
  _FusePainter(this.left);
  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(4);
    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawOval(box, pen(const Color(0x6604061C), 8))
      ..drawArc(box, -math.pi / 2, 2 * math.pi * left, false, pen(Z.hit, 5.5));
  }

  @override
  bool shouldRepaint(_FusePainter old) => old.left != left;
}

/// Where a nearby grenade is, compared with where the phone points.
class _Danger extends StatelessWidget {
  const _Danger({
    required this.turned,
    required this.metres,
    required this.left,
  });
  final double turned, metres;
  final int left;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Grenade nearby',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Transform.rotate(
          angle: rad(turned),
          child: const ZIcon(Ico.up, size: 40, color: Z.hit, weight: 3.2),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Grenade',
              style: ZText.display(16, color: Z.hit).copyWith(shadows: _shade),
            ),
            Text(
              '${metres.round()} m, ${math.max(0, (left / 1000).ceil())} s',
              style: ZText.body(15, weight: 600).copyWith(shadows: _shade),
            ),
          ],
        ),
      ],
    ),
  );
}

/// The throw and the two blast circles, drawn on the floor in the picture.
class _Landing extends CustomPainter {
  _Landing({required this.tilt, required this.sees, required this.rules})
    : super(repaint: tilt);
  final ValueNotifier<double> tilt;
  final double sees;
  final GameRules rules;

  static const _height = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final metres = throwDistance(-tilt.value);
    // Pixels for one unit of the tangent of an angle.
    final f = size.width / 2 / math.tan(rad(sees / 2));
    final down = math.atan2(_height, metres);
    final off = (down + rad(tilt.value)).clamp(-1.2, 1.2);
    final at = Offset(size.width / 2, size.height / 2 + math.tan(off) * f);
    final away = math.sqrt(metres * metres + _height * _height);
    void ring(double r, Color colour, int damage, {required bool dashed}) {
      final w = f * r / away, h = w * math.sin(down);
      final box = Rect.fromCenter(center: at, width: w * 2, height: h * 2);
      final path = Path()..addOval(box);
      final pen = Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      final dark = Paint()
        ..color = const Color(0x8804061C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6;
      if (dashed) {
        for (final m in path.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 18) {
            final bit = m.extractPath(d, d + 9);
            canvas
              ..drawPath(bit, dark)
              ..drawPath(bit, pen);
          }
        }
      } else {
        canvas
          ..drawPath(path, dark)
          ..drawPath(path, pen);
      }
      final text = TextPainter(
        text: TextSpan(
          text: '$damage',
          style: ZText.display(15).copyWith(shadows: _shade),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        at +
            Offset(dashed ? w * .78 : 0, 0) -
            Offset(text.width / 2, text.height / 2),
      );
      text.dispose();
    }

    ring(rules.outerRadius, Z.amber, rules.outerDamage, dashed: true);
    ring(rules.innerRadius, Z.hit, rules.innerDamage, dashed: false);

    final from = Offset(size.width * .6, size.height + 10);
    final over = Offset(
      (from.dx + at.dx) / 2,
      math.min(at.dy, size.height) - size.height * .34,
    );
    final dot = Paint()..color = Colors.white;
    for (var i = 0; i <= 22; i++) {
      final t = i / 23, u = 1 - t;
      canvas.drawCircle(
        from * (u * u) + over * (2 * u * t) + at * (t * t),
        3.4 - 1.4 * t,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_Landing old) => old.sees != sees;
}
