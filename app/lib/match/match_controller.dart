import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../game.dart';
import '../net/host_server.dart';
import '../net/join_code.dart';
import '../net/secure_link.dart';
import '../position/tracker.dart';
import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/tuning.dart';
import '../store.dart';
import '../vision/aim.dart';
import '../vision/follower.dart';
import '../vision/native.dart';
import 'host_session.dart';
import 'match_engine.dart';
import 'player_session.dart';
import 'target_resolver.dart';

class LoggedShot {
  LoggedShot(
    this.time,
    this.gun,
    this.seen,
    this.distance,
    this.age, {
    this.inView = 0,
    this.off,
  });
  final DateTime time;
  final Gun gun;

  /// The part this phone saw in the crosshair, or null for nobody.
  final BodyPart? seen;
  final double? distance;

  /// How old the picture was, in milliseconds.
  final int age;

  /// People in the picture, and how many degrees away the nearest one was.
  final int inView;
  final double? off;
  final Stopwatch _wait = Stopwatch()..start();

  /// Waiting for the host until this is set.
  String? result;
  int? damage;

  /// Milliseconds from firing until the host's answer arrived back here.
  int? answer;
  bool get hit => damage != null;

  void finish(String text, {int? damage}) {
    result = text;
    this.damage = damage;
    answer = _wait.elapsedMilliseconds;
  }
}

/// Numbers for the hit test. They stay on this phone unless its owner copies
/// them.
class TestLog {
  final List<LoggedShot> shots = [];
  double perSecond = 0;
  int took = 0, age = 0, delay = 0;

  /// The model in use, when the phone chooses it by itself.
  String? model;
  PhoneStats stats = const PhoneStats();

  void clear() => shots.clear();

  String report(PhoneInfo info, String model) {
    final last = shots.reversed.take(10).toList();
    final done = [
      for (final s in shots)
        if (s.hit && s.answer != null) s.answer!,
    ]..sort();
    final middle = done.isEmpty ? '-' : '${done[done.length ~/ 2]} ms';
    return [
      'ZORDAR hit test',
      'Phone: ${info.model}, ${info.system}, ${info.memory} MB',
      'Detection: ${this.model ?? model}, ${perSecond.toStringAsFixed(1)} a second, $took ms',
      'Memory: ${stats.memory} MB. Battery: ${stats.heatText}',
      'Network, one way: $delay ms. Shot to answer, middle value: $middle',
      'Last ${last.length} shots: ${last.where((s) => s.hit).length} hits',
      '',
      'Shot | Gun | Seen | Metres | Result | Damage | Answer ms | In view '
          '| Off by',
      for (final (i, s) in shots.indexed)
        '${i + 1} | ${s.gun.label} | ${s.seen?.label ?? 'nobody'} '
            '| ${s.distance?.toStringAsFixed(1) ?? '-'} '
            '| ${s.result ?? 'no answer'} | ${s.damage ?? '-'} '
            '| ${s.answer ?? '-'} | ${s.inView} '
            '| ${s.off == null ? '-' : '${s.off!.toStringAsFixed(1)}°'}',
    ].join('\n');
  }
}

/// A short message at the top left of the match screen.
class HitNote {
  const HitNote(this.title, this.gun, this.damage, this.mine);
  final String title;

  /// A gun's name, or "grenade".
  final String gun;
  final int damage;

  /// True when this player did the damage.
  final bool mine;
}

enum Warning {
  dark('It is too dark here', 'Turn on a light before you go on.'),
  running('Slow down', 'Walk, and look up from the screen before you move.'),
  edge('You are at the edge', 'Turn back towards the middle of the arena.'),
  hot('Your phone is hot', 'Tap Step out and let it cool down for a while.'),
  memory('Storage is almost full', 'Recording may stop by itself.');

  const Warning(this.title, this.text);
  final String title, text;
}

/// Joins the phone, the network and the match for the screens.
class MatchController extends ChangeNotifier {
  MatchController._(
    this.game,
    this.session, {
    this.host,
    this.server,
    this.code,
  }) {
    _events = session.events.listen(_onMessage);
    session.addListener(notifyListeners);
    _phone = game.phone.events.listen(_onPhone);
    game.phone.awake(true).ignore();
    _life = AppLifecycleListener(onResume: _comeBack);
  }

  static Future<MatchController> asHost(Game game) async {
    final host = HostSession(game.rules, game.store.settings);
    final server = await HostServer.start(
      host,
      newSecret: game.store.newMatchSecret,
    );
    final (a, b) = LocalLink.pair();
    host
      ..connect(a)
      ..run();
    final c = MatchController._(
      game,
      PlayerSession(b, game.rules),
      host: host,
      server: server,
      code: await server.code(),
    );
    c._hello();
    return c;
  }

  static Future<MatchController> asGuest(Game game, JoinCode code) async {
    await game.phone.network(true).catchError((_) {});
    final link = await connectToHost(code);
    return MatchController._(game, PlayerSession(link, game.rules), code: code)
      .._hello();
  }

  void _hello() => session.hello(
    name: game.store.name,
    colour: game.store.colour,
    kit: game.store.kit,
  );

  final Game game;
  final PlayerSession session;
  final HostSession? host;
  final HostServer? server;

  /// How to reach the host. Null for a host with no local network.
  JoinCode? code;

  late final StreamSubscription<Json> _events;
  late final StreamSubscription<PhoneEvent> _phone;
  late final AppLifecycleListener _life;
  final List<Timer> _timers = [];
  bool _disposed = false;

  CameraFacts facts = const CameraFacts();
  String? cameraProblem;
  Frame? _frame;
  final _follower = Follower();
  final _frameAge = Stopwatch();
  int _frameDelay = 0;
  double yaw = 0, pitch = 0;
  bool _aimed = false;
  Tracker? _tracker;
  double _zoom = 1;
  bool get zoomed => _zoom > 1;

  /// Changes many times a second. Only the map and crosshair listen to it.
  final direction = ValueNotifier<double>(0);
  final locked = ValueNotifier<BodyPart?>(null);

  /// Degrees above the horizon.
  final tilt = ValueNotifier<double>(0);

  /// How many degrees the camera sees across, with the zoom.
  double get sees => _aim.across;

  // Effects. Each one is a number that goes up, so a screen can react to it.
  final shots = ValueNotifier<int>(0);
  final hurts = ValueNotifier<int>(0);
  final marks = ValueNotifier<int>(0);

  /// Changes when this player eliminates somebody else.
  final knocks = ValueNotifier<int>(0);

  /// Who that was. More than one if they fell almost together.
  final List<String> knocked = [];
  int _knockedAt = 0;
  final blasts = ValueNotifier<int>(0);
  bool lastMarkHead = false;
  HitNote? note;
  String? toast;
  Warning? warning;
  String? eliminatedBy;

  bool sharing = false;
  Uint8List? myFace, theirFace;
  String? theirName;
  String? _attacker;
  int _sendFacesUntil = 0;
  FrontCamera _front = FrontCamera.off;

  bool recording = false;
  bool savingVideo = false;

  final _clock = Stopwatch()..start();
  int get _now => _clock.elapsedMilliseconds;

  bool get isHost => host != null;
  bool get canRecord =>
      facts.record ||
      _frontWithBack && game.quality.recording && game.info.recording;

  // The camera and sensors

  /// The number of friends this phone can reach depends on its network, which
  /// may be turned on after the lobby opens.
  Future<void> refreshCode() async {
    final next = await server?.code();
    if (next == null || _disposed) return;
    code = next;
    notifyListeners();
  }

  bool _renewing = false;

  /// Back to the lobby for another match, which gets its own code.
  Future<void> playAgain() async {
    if (_renewing || _disposed) return;
    _renewing = true;
    try {
      await server?.renew();
      if (_disposed) return;
      await refreshCode();
      host?.again();
    } finally {
      _renewing = false;
    }
  }

  /// Players who are out and may still have something to pick up.
  final Set<String> _out = {};
  bool canPickUp = false;

  void _lookForPickup() {
    final f = _frame;
    var near = false;
    if (f != null && _out.isNotEmpty && session.state == LifeState.alive) {
      final p = _aim.nearest(f);
      final d = p == null ? null : _aim.distanceTo(p, f.aspect);
      near = d != null && d <= Tuning.pickupRange * 1.3;
    }
    if (near == canPickUp) return;
    canPickUp = near;
    notifyListeners();
  }

  Future<void> enterMatch() async {
    if (_timers.isNotEmpty || _disposed) return;
    game.log.clear();
    _tracker = Tracker(outdoors: session.settings.arena == Arena.outdoors);
    await game.phone.sensors(on: true, gps: _tracker!.outdoors);
    await game.phone.volumeFires(game.store.volumeFires);
    if (_disposed) return;
    _every(250, _sendPosition);
    _every(1000, _everySecond);
    _every(3000, _checkPhone);
    if (game.store.faceSharing) {
      await setSharing(true);
    } else {
      await _camera();
    }
  }

  /// The phone turns its sensors off while the app is hidden.
  void _comeBack() {
    if (_timers.isEmpty || _disposed) return;
    game.phone.sensors(on: true, gps: _tracker?.outdoors ?? false).ignore();
    game.phone.awake(true).ignore();
  }

  void _every(int ms, void Function() f) =>
      _timers.add(Timer.periodic(Duration(milliseconds: ms), (_) => f()));

  Future<void> leaveMatch() async {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _loading?.cancel();
    holdFire(false);
    _ticking?.cancel();
    if (recording) await _setRecording(false);
    await game.phone.volumeFires(false);
    await game.phone.sensors(on: false);
    await game.phone.cameraStop();
    sharing = false;
    myFace = theirFace = null;
    _frame = null;
    _follower.clear();
    _front = FrontCamera.off;
    _zoom = 1;
  }

  Future<void> _camera() async {
    final q = game.quality;
    try {
      facts = await game.phone.camera(
        CameraPlan(
          front: _front,
          back: _front == FrontCamera.only ? BackCamera.none : BackCamera.pose,
          record:
              q.recording &&
              game.info.recording &&
              (!_frontWithBack || _filmBoth),
          hd: q.hd,
          model: game.model,
          far: q.far,
          width: q.width,
          people: q.people,
          gap: q.gap,
        ),
      );
      cameraProblem = null;
    } catch (_) {
      cameraProblem = 'The camera did not start. Close other camera apps.';
    }
    _zoom = 1;
    if (!_disposed) notifyListeners();
  }

  /// Both cameras and a video together. Asked for only when recording starts,
  /// because it is a lot of work for a phone.
  bool _filmBoth = false;
  bool get _frontWithBack => _front == FrontCamera.both;

  void toggleZoom() async {
    final used = await game.phone.zoom(zoomed ? 1 : 2);
    _zoom = used;
    _follower.clear();
    notifyListeners();
  }

  /// What the camera sees gets narrower as it zooms in.
  Aim get _aim {
    double narrow(double a) => 2 * deg(math.atan(math.tan(rad(a / 2)) / _zoom));
    return Aim(across: narrow(facts.across), down: narrow(facts.down));
  }

  Target? _target([Frame? moved]) {
    final f = moved ?? _follower.now(_now);
    // An old picture says nothing about now.
    if (f == null) return null;
    return _aim.at(f, yaw: _aimed ? yaw : null, pitch: _aimed ? pitch : null);
  }

  /// The head nearest to [near], measured in pixels from the middle of a
  /// screen this wide, and how big it looks. Null when nobody's is close.
  ({Offset at, double radius})? headNear(Offset near, double width) {
    final f = _follower.now(_now);
    if (f == null) return null;
    final aim = _aim;
    final (x, y) = aim.crosshair(f, _aimed ? yaw : null, _aimed ? pitch : null);
    if (x < 0) return null;
    final height = width / f.aspect;
    ({Offset at, double radius})? best;
    var closest = width * .15;
    for (final p in f.people) {
      final head = aim.head(p, f.aspect);
      if (head == null) continue;
      final at = Offset((head.x - x) * width, (head.y - y) * height);
      final off = (at - near).distance;
      if (off >= closest) continue;
      closest = off;
      best = (at: at, radius: head.radius * height);
    }
    return best;
  }

  int _frames = 0;
  double _force = 0;
  int _dark = 0;

  void _onPhone(PhoneEvent e) {
    switch (e) {
      case PeopleSeen():
        _frame = e.frame;
        _frameAge
          ..reset()
          ..start();
        _frameDelay = e.age;
        _follower.add(e.frame, _now - e.age, _aim);
        _frames++;
        game.log
          ..took = e.took
          ..model = e.model
          ..age = e.age;
        _dark = e.light < .07 ? _dark + 1 : 0;
        if (_dark > 40) _warn(Warning.dark);
        locked.value = _target()?.part;
        _lookForPickup();
      case BothFailed():
        if (_front != FrontCamera.both || !_filmBoth) return;
        _front = FrontCamera.off;
        _filmBoth = false;
        myFace = null;
        unawaited(_camera());
        _toast('This phone cannot film both cameras. Record again');
      case CameraBroke():
        cameraProblem = CameraBroke.text;
        notifyListeners();
      case AimMoved():
        yaw = e.yaw;
        pitch = e.pitch;
        _aimed = true;
        _tracker?.heading = e.heading;
        direction.value = e.heading;
        tilt.value = e.pitch;
        // The crosshair turns red at the moment it touches somebody.
        locked.value = _target()?.part;
      case PhoneMoved():
        _tracker?.moved(e.ms, e.force);
        _force = _force * .98 + e.force * .02;
        if (_force > 7.5) _warn(Warning.running);
      case GpsFix():
        _tracker?.fix(e.lat, e.lon, e.accuracy);
      case FaceSeen():
        _onMyFace(e.jpeg);
      case VolumePressed():
        holdFire(true);
        holdFire(false);
      case VideoChanged():
        savingVideo = e.state == 'saving';
        recording = false;
        session.recording(false);
        if (e.state == 'saving' &&
            sharing &&
            _front == FrontCamera.off &&
            facts.both &&
            _timers.isNotEmpty) {
          unawaited(_startFront());
        }
        if (e.state == 'saved') _toast('Video saved to your gallery');
        if (e.state == 'failed') _toast('The video could not be saved');
      case AppPaused():
        holdFire(false);
      case CodeSeen():
        return;
    }
    if (e is VideoChanged) notifyListeners();
  }

  void _everySecond() {
    game.log
      ..perSecond = game.log.perSecond * .5 + _frames * .5
      ..delay = session.delay;
    _frames = 0;
    if (theirFace != null && _now - _theirFaceAt > 1500) {
      theirFace = null;
      notifyListeners();
    }
    final left = session.timeLeft;
    if (left > 59000 && left <= 60000) {
      game.sounds.play('minute');
      _toast('One minute left');
    }
    if (session.state == LifeState.alive && session.health <= 25) {
      game.sounds.play('low', volume: .7);
    }
  }

  Future<void> _checkPhone() async {
    final s = await game.phone.stats().catchError((_) => const PhoneStats());
    if (_disposed) return;
    game.log.stats = s;
    if (s.hot) _warn(Warning.hot);
    if (recording && s.free > 0 && s.free < 500) _warn(Warning.memory);
  }

  void _sendPosition() {
    final t = _tracker;
    if (t == null || session.phase != PlayerPhase.playing || session.lost) {
      return;
    }
    if (t.outdoors) {
      final g = t.gps;
      if (g == null) return;
      session.position(
        lat: g.lat,
        lon: g.lon,
        accuracy: g.accuracy,
        heading: t.heading,
      );
    } else {
      session.position(
        x: t.spot.x,
        y: t.spot.y,
        accuracy: t.spot.accuracy,
        heading: t.heading,
      );
    }
    final me = session.mySpot;
    if (me != null && me.accuracy < session.arenaRadius / 2) {
      final out = const Spot(0, 0).distanceTo(me) - me.accuracy;
      if (out > session.arenaRadius) _warn(Warning.edge);
    }
  }

  // Warnings: only on this phone, and the match goes on.

  final Map<Warning, int> _warned = {};

  void _warn(Warning w) {
    if (session.phase != PlayerPhase.playing) return;
    final last = _warned[w];
    if (warning != null || (last != null && _now - last < 30000)) return;
    _warned[w] = _now;
    warning = w;
    game.sounds.play('warning');
    game.phone.vibrate(200).ignore();
    notifyListeners();
  }

  void okWarning() {
    final w = warning;
    if (w != null) _warned[w] = _now;
    warning = null;
    notifyListeners();
  }

  // Firing

  Timer? _firing;

  void holdFire(bool down) {
    _firing?.cancel();
    _firing = null;
    if (!down) return;
    if (session.state == LifeState.aimingGrenade) {
      throwGrenade();
      return;
    }
    fire();
    // The rifle and SMG keep firing. The others need another press.
    if (gunTuning[session.gun]!.holds) {
      _firing = Timer.periodic(
        Duration(milliseconds: gunTuning[session.gun]!.shotGap + 5),
        (_) => fire(),
      );
    }
  }

  void fire() {
    final s = session;
    if (s.state != LifeState.alive || s.phase != PlayerPhase.playing) return;
    if (!s.reloading && s.ammo[s.hand] == 0) return _reloadEmpty();
    final frame = _follower.now(_now), target = _target(frame);
    final gun = s.gun;
    final fired = s.fire(
      part: target?.part,
      outfit: target == null || target.person.outfit.length != Outfit.length
          ? null
          : target.person.outfit,
      bearing: _tracker?.heading,
      distance: target?.distance,
    );
    if (!fired) return;
    game.sounds.play(gun.name);
    game.phone.vibrate(gun == Gun.smg ? 12 : 22).ignore();
    shots.value++;
    final log = game.log.shots
      ..add(
        LoggedShot(
          DateTime.now(),
          gun,
          target?.part,
          target?.distance,
          _frameDelay + _frameAge.elapsedMilliseconds,
          inView: frame?.people.length ?? 0,
          off: frame == null
              ? null
              : _aim.offBy(
                  frame,
                  yaw: _aimed ? yaw : null,
                  pitch: _aimed ? pitch : null,
                ),
        ),
      );
    if (log.length > 500) log.removeAt(0);
    if (s.ammo[s.hand] == 0) {
      _reloadEmpty();
      return;
    }
    final load = gunTuning[gun]!.load;
    if (load == null) return;
    _loading?.cancel();
    _loading = Timer(Duration(milliseconds: load.after), () {
      // Swapped, reloading or out by now.
      if (s.gun != gun || s.reloading || s.state != LifeState.alive) return;
      game.sounds.play(load.sound);
      game.phone.vibrate(15).ignore();
    });
  }

  Timer? _loading;

  int _askedReload = -100000;

  /// An empty gun reloads by itself. While the button is held, a rifle or SMG
  /// goes on firing afterwards.
  void _reloadEmpty() {
    final s = session;
    // Asked already, or done and the full magazine is still on its way here.
    if (_now - _askedReload < 500) return;
    if (s.reloadUntil > 0 && s.hostNow - s.reloadUntil < 500) return;
    _askedReload = _now;
    reload();
  }

  void _answer(String result, {int? damage}) {
    for (final s in game.log.shots) {
      if (s.result == null) {
        s.finish(result, damage: damage);
        return;
      }
    }
  }

  void reload() {
    final s = session;
    if (s.state != LifeState.alive || s.reloading) return;
    if (s.ammo[s.hand] == gunTuning[s.gun]!.magazine) return;
    game.sounds.play('reload');
    s.reload();
  }

  void swap() {
    if (session.state != LifeState.alive) return;
    holdFire(false);
    _askedReload = -100000;
    game.sounds.play('swap');
    session.swap();
  }

  void heal() {
    final s = session;
    if (s.state == LifeState.healing) {
      s.heal();
      return;
    }
    if (s.health >= game.rules.health) return _toast('You are at full health');
    if (s.heals == 0) return _toast('No heals left');
    s.heal();
  }

  // Grenades

  double get throwRange => throwDistance(-pitch);

  void grenade() {
    final s = session;
    if (s.state == LifeState.aimingGrenade) {
      s.cancelGrenade();
      return;
    }
    if (s.state != LifeState.alive) return;
    if (s.grenades == 0) return _toast('No grenades left');
    holdFire(false);
    game.sounds.play('pin');
    s.aimGrenade();
  }

  void throwGrenade() {
    game.sounds.play('swap', rate: .8);
    game.phone.vibrate(40).ignore();
    session.throwGrenade(_tracker?.heading ?? 0, throwRange);
  }

  Timer? _ticking;

  /// Ticks that come faster as the blast gets closer.
  void _tickUntil(int Function() at) {
    _ticking?.cancel();
    void next() {
      final left = at() - session.hostNow;
      if (left <= 0 || _disposed) return;
      game.sounds.play('tick', rate: left < 1500 ? 1.2 : 1);
      _ticking = Timer(
        Duration(milliseconds: (left / 6).clamp(90, 700).round()),
        next,
      );
    }

    next();
  }

  // Pickups

  /// Whether somebody close enough to be picked from is in view.
  void pickup() {
    final f = _frame;
    if (f == null || _frameAge.elapsedMilliseconds > 500) {
      return _toast('Point your camera at an eliminated player');
    }
    final p = _aim.nearest(f);
    if (p == null) {
      return _toast('Point your camera at an eliminated player');
    }
    session.pickup(
      outfit: p.outfit.length == Outfit.length ? p.outfit : null,
      bearing: _tracker?.heading,
      distance: _aim.distanceTo(p, f.aspect),
    );
  }

  // Messages from the host

  void _onMessage(Json m) {
    final me = session.id;
    switch (m['t']) {
      case 'welcome' || 'code':
        final key = m['key'] as String?;
        if (!isHost && key != null) code = code?.withKey(key);
      case 'countdown':
        eliminatedBy = null;
        note = null;
        _out.clear();
      case 'start':
        game.sounds.play('start');
        game.phone.vibrate(80).ignore();
      case 'hit':
        _onHit(m, me);
      case 'miss':
        _answer(switch (m['why']) {
          'nobody' => 'miss',
          'range' => 'too far',
          'unsure' => 'not sure who',
          'teammate' => 'teammate',
          _ => 'could not be hit',
        });
      case 'you':
        if (session.state == LifeState.aimingGrenade) {
          _tickUntil(() => session.until);
        } else if (session.warning == null) {
          _ticking?.cancel();
        }
      case 'eliminated':
        if (m['id'] != me) _out.add(m['id'] as String);
        _onEliminated(m, me);
      case 'respawn':
        _out.remove(m['id']);
        if (m['id'] == me) {
          eliminatedBy = null;
          game.sounds.play('respawn');
          _frontOnlyWhileOut(false);
        }
      case 'healed':
        game.sounds.play('heal');
      case 'grenadeWarn':
        _tickUntil(() => session.warning?.at ?? 0);
      case 'grenadeBlast':
        _ticking?.cancel();
        blasts.value++;
        game.sounds.play('blast');
        game.phone.vibrate(350).ignore();
      case 'picked':
        game.sounds.play('pickup');
        final gun = m['gun'] as String?;
        final heals = m['heals'] as int, grenades = m['grenades'] as int;
        _toast(
          'Picked up ${[if (gun != null) Gun.values.byName(gun).label, if (heals > 0) '$heals ${heals == 1 ? 'heal' : 'heals'}', if (grenades > 0) '$grenades ${grenades == 1 ? 'grenade' : 'grenades'}'].join(', ')}',
        );
      case 'pickupFailed':
        _toast(switch (m['why']) {
          'far' => 'Move closer to pick up',
          'empty' => 'Nothing left to pick up',
          _ => 'Point your camera at an eliminated player',
        });
      case 'face':
        if (!sharing) return;
        theirFace = base64Decode(m['img'] as String);
        theirName = session.player(m['from'] as String)?.name;
        _theirFaceAt = _now;
      case 'end':
        final won = session.result?.winner;
        game.sounds.play(
          won == null
              ? 'draw'
              : won == session.myTeam
              ? 'win'
              : 'loss',
        );
        _saveResult();
      case 'lost':
        unawaited(_reconnect());
    }
  }

  int _theirFaceAt = 0;

  void _onHit(Json m, String? me) {
    final damage = m['damage'] as int, gun = m['gun'] as String;
    final by = m['by'] as String, to = m['to'] as String;
    if (by == me && to != me) {
      final part = m['part'] as String?;
      if (gun != 'grenade') _answer(part ?? 'hit', damage: damage);
      lastMarkHead = part == 'head';
      marks.value++;
      note = HitNote(session.player(to)?.name ?? 'Player', gun, damage, true);
      game.sounds.play(switch (part) {
        'head' => 'hit_head',
        'body' => 'hit_body',
        _ => 'hit_limb',
      });
    }
    if (to == me) {
      hurts.value++;
      note = HitNote(session.player(by)?.name ?? 'You', gun, damage, false);
      game.sounds.play('hurt');
      game.phone.vibrate(120).ignore();
      if (sharing && by != me) {
        _attacker = by;
        _sendFacesUntil = _now + 1600;
      }
    }
    _noteTimer?.cancel();
    _noteTimer = Timer(const Duration(milliseconds: 2600), () {
      note = null;
      if (!_disposed) notifyListeners();
    });
  }

  Timer? _noteTimer;

  void _onEliminated(Json m, String? me) {
    if (m['id'] == me) {
      holdFire(false);
      eliminatedBy = m['by'] == me
          ? 'your own grenade'
          : session.player(m['by'] as String)?.name ?? 'a player';
      game.sounds.play('eliminated');
      game.phone.vibrate(400).ignore();
      _frontOnlyWhileOut(true);
    } else if (m['by'] == me) {
      game.sounds.play('knockout');
      if (_now - _knockedAt > 1200) knocked.clear();
      _knockedAt = _now;
      knocked.add(session.player(m['id'] as String)?.name ?? 'a player');
      knocks.value++;
    }
  }

  Timer? _toastTimer;

  void _toast(String text) {
    toast = text;
    _toastTimer?.cancel();
    _toastTimer = Timer(const Duration(milliseconds: 2200), () {
      toast = null;
      if (!_disposed) notifyListeners();
    });
    if (!_disposed) notifyListeners();
  }

  // Front camera. Off means nothing is captured and there is no box.

  bool get showFaceBox =>
      sharing &&
      (theirFace != null || (myFace != null && _front != FrontCamera.off));

  Future<void> setSharing(bool on) async {
    if (on) {
      final answer = await game.phone.permission('camera');
      if (answer != 'granted') return;
    }
    if (recording && !on && _front != FrontCamera.off) {
      // The camera must really stop, and that ends the video.
      await _setRecording(false);
    }
    sharing = on;
    myFace = theirFace = null;
    session.sharing(on);
    if (recording) {
      // Changing cameras now would cut the video off.
      if (on) _toast('Your camera turns on after this video');
    } else if (on) {
      await _startFront();
    } else {
      _front = FrontCamera.off;
      _filmBoth = false;
      await _camera();
    }
    notifyListeners();
  }

  Future<void> _startFront() async {
    // Ask for both. Phones that cannot do it say so in the answer.
    _front = FrontCamera.both;
    _filmBoth = false;
    await _camera();
    if (!facts.front && !_disposed) {
      _front = FrontCamera.off;
      await _camera();
      _toast('Your face shows only when you are eliminated');
    }
  }

  /// For phones that cannot run both cameras together.
  void _frontOnlyWhileOut(bool out) {
    if (!sharing || _front == FrontCamera.both || recording) return;
    final wanted = out ? FrontCamera.only : FrontCamera.off;
    if (_front == wanted) return;
    _front = wanted;
    if (out) _sendFacesUntil = _now + 3500;
    if (!out) myFace = null;
    unawaited(_camera());
  }

  void _onMyFace(Uint8List jpeg) {
    // A picture already on its way when the camera was turned off.
    if (!sharing || _front == FrontCamera.off) return;
    myFace = jpeg;
    final to = _attacker;
    if (to != null && _now < _sendFacesUntil) {
      final img = base64Encode(jpeg);
      if (img.length <= 24000) session.sendFace(to, img);
    }
    notifyListeners();
  }

  // Recording

  Future<void> toggleRecording() => _setRecording(!recording);

  Future<void> _setRecording(bool on) async {
    if (!on) {
      recording = false;
      session.recording(false);
      await game.phone.recordStop();
      notifyListeners();
      return;
    }
    if (!game.quality.recording || !game.info.recording) {
      return _toast('Recording is off on this phone');
    }
    if (await game.phone.permission('gallery') != 'granted') return;
    final mic =
        game.store.micInVideos &&
        await game.phone.permission('mic') == 'granted';
    if (_frontWithBack && !facts.record) {
      _filmBoth = true;
      await _camera();
      if (!facts.front) {
        _front = FrontCamera.off;
        _filmBoth = false;
        myFace = null;
        _toast('This phone cannot film both cameras. Only the back one is on');
      }
    }
    if (!facts.record) return _toast('This phone cannot record while playing');
    try {
      await game.phone.recordStart(mic: mic);
      recording = true;
      session.recording(true);
    } catch (_) {
      _toast('Recording could not start. Check your free storage');
    }
    notifyListeners();
  }

  // Leaving and coming back

  bool reconnecting = false;

  Future<void> _reconnect() async {
    final to = code;
    if (isHost || to == null || session.phase != PlayerPhase.playing) {
      session.giveUp();
      return;
    }
    if (reconnecting) return;
    reconnecting = true;
    holdFire(false);
    // Shots the host never answered.
    for (final shot in game.log.shots) {
      if (shot.result == null) shot.finish('host lost');
    }
    game.sounds.play('warning');
    game.phone.vibrate(300).ignore();
    notifyListeners();
    // Ends on time, even while an attempt to connect is still waiting.
    _ending?.cancel();
    _ending = Timer(Duration(milliseconds: math.max(0, session.endsIn)), () {
      if (!_disposed && session.lost) session.giveUp();
    });
    bool trying() =>
        !_disposed && session.lost && session.phase == PlayerPhase.playing;
    while (trying()) {
      try {
        final link = await connectToHost(to);
        if (!trying()) {
          await link.close();
          break;
        }
        session.resume(link);
        await Future<void>.delayed(const Duration(milliseconds: 1500));
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    }
    reconnecting = false;
    if (_disposed) return;
    if (!session.lost) {
      _ending?.cancel();
      _toast('Connected again');
      if (sharing) session.sharing(true);
      if (recording) session.recording(true);
    }
    notifyListeners();
  }

  Timer? _ending;

  /// Seconds until the match ends because of a lost connection, or null. A
  /// guest has lost the host; a host has lost everyone else.
  int? get endsIn {
    final left = session.lost && session.phase == PlayerPhase.playing
        ? session.endsIn
        : host?.engine?.alone(host!.now());
    return left == null ? null : math.max(0, (left / 1000).ceil());
  }

  void _saveResult() {
    final r = session.result;
    final me = r?.rows.where((p) => p.id == session.id).firstOrNull;
    if (r == null || me == null) return;
    game.store.addMatch(
      PastMatch(
        when: DateTime.now(),
        mode: session.settings.mode,
        won: r.winner == null ? null : r.winner == me.team,
        kills: me.kills,
        deaths: me.deaths,
        accuracy: me.accuracy,
        damage: me.damage,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _life.dispose();
    unawaited(leaveMatch());
    _ending?.cancel();
    _noteTimer?.cancel();
    _toastTimer?.cancel();
    _events.cancel();
    _phone.cancel();
    session.removeListener(notifyListeners);
    unawaited(
      session.leave().whenComplete(() {
        session.dispose();
        return server?.stop();
      }),
    );
    game.phone.network(false).ignore();
    game.phone.awake(false).ignore();
    direction.dispose();
    locked.dispose();
    tilt.dispose();
    for (final n in [shots, hurts, marks, blasts, knocks]) {
      n.dispose();
    }
    super.dispose();
  }
}
