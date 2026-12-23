import 'dart:async';

import 'package:flutter/foundation.dart';

import '../net/protocol.dart';
import '../net/secure_link.dart';
import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/tuning.dart';
import 'match_engine.dart';
import 'target_resolver.dart';

enum PlayerPhase { joining, lobby, countdown, playing, results, closed }

class LobbyPlayer {
  LobbyPlayer(Json j)
    : id = j['id'] as String,
      name = j['name'] as String,
      colour = j['colour'] as int,
      team = j['team'] as int,
      scanned = j['scanned'] as bool,
      here = j['here'] as bool;
  final String id, name;
  final int colour, team;
  final bool scanned, here;
}

class ScoreRow {
  ScoreRow(Json j)
    : id = j['id'] as String,
      name = j['name'] as String,
      team = j['team'] as int,
      kills = j['kills'] as int,
      deaths = j['deaths'] as int,
      shots = j['shots'] as int,
      hits = j['hits'] as int,
      damage = j['damage'] as int;
  final String id, name;
  final int team, kills, deaths, shots, hits, damage;
  int get accuracy => shots == 0 ? 0 : (hits * 100 / shots).round();
}

class MapDot {
  MapDot(Json j)
    : id = j['id'] as String,
      team = j['team'] as int,
      out = j['out'] as bool,
      spot = Spot(
        (j['x'] as num).toDouble(),
        (j['y'] as num).toDouble(),
        accuracy: (j['acc'] as num).toDouble(),
      );
  final String id;
  final int team;
  final bool out;
  final Spot spot;
}

/// Who eliminated whom, and with what.
class Kill {
  const Kill(this.by, this.to, this.gun);
  final ({String id, String name, int team}) by, to;

  /// A gun's name, or "grenade".
  final String gun;
}

class MatchResult {
  MatchResult({
    required this.why,
    required this.teams,
    required this.rows,
    this.winner,
    this.best,
  });
  final String why;
  final Map<int, int> teams;
  final List<ScoreRow> rows;
  final int? winner;
  final String? best;
}

class GrenadeWarning {
  const GrenadeWarning(this.at, this.bearing, this.distance);
  final int at;
  final double bearing, distance;
}

/// The match as one player's phone sees it. It asks; the host decides.
class PlayerSession extends ChangeNotifier {
  PlayerSession(this._link, this.rules, {int Function()? clock})
    : _clock = clock ?? _watchClock() {
    _sub = _link.messages.listen(
      (raw) {
        try {
          final m = checkFromHost(raw);
          if (m != null) _on(m);
        } catch (_) {
          // A bad message is dropped. It must never stop the game.
        }
      },
      onDone: _onClosed,
      onError: (_) => _onClosed(),
    );
  }

  static int Function() _watchClock() {
    final w = Stopwatch()..start();
    return () => w.elapsedMilliseconds;
  }

  final GameRules rules;
  final int Function() _clock;
  Link _link;
  late StreamSubscription<Json> _sub;
  Timer? _pings;

  /// Every message as it arrives, for sounds, vibration and effects.
  final _events = StreamController<Json>.broadcast(sync: true);
  Stream<Json> get events => _events.stream;

  PlayerPhase phase = PlayerPhase.joining;
  String? id, token;
  String? refused;
  MatchSettings settings = const MatchSettings();
  List<LobbyPlayer> players = const [];
  String? problem;
  int startAt = 0, endAt = 0;

  int health = 100;
  LifeState state = LifeState.alive;
  int until = 0;
  List<Gun> guns = const [Gun.rifle, Gun.smg];
  List<int> ammo = const [0, 0];
  int hand = 0;
  int reloadUntil = 0;
  int grenades = 0, heals = 0;
  Map<BodyPart, int> hurt = const {};
  List<ScoreRow> rows = const [];

  /// Every elimination in this match, oldest first.
  List<Kill> kills = const [];
  Map<int, int> teamScores = const {};
  List<MapDot> dots = const [];
  Spot? mySpot;
  double arenaRadius = 12;
  List<String> recorders = const [];
  GrenadeWarning? warning;
  MatchResult? result;

  /// Half the time of the quickest recent round trip, in milliseconds.
  int delay = 0;
  int _offset = 0;
  int _bestTrip = 1 << 30;
  int _lastShot = -100000;
  int _pingCount = 0;

  /// The host's time, as well as this phone can tell.
  int get hostNow => _clock() + _offset;
  Gun get gun => guns[hand];
  LobbyPlayer? player(String? id) =>
      players.where((p) => p.id == id).firstOrNull;
  int get myTeam => player(id)?.team ?? 0;
  bool get teamGame => settings.mode != GameMode.solo;
  bool get reloading => reloadUntil > hostNow;
  int get timeLeft => endAt - hostNow;

  void hello({
    required String name,
    required int colour,
    required List<Gun> kit,
  }) {
    _name = name;
    _colour = colour;
    _kit = kit;
    _link.send({
      't': 'hello',
      'version': protocolVersion,
      'name': cleanName(name),
      'colour': colour,
      'guns': [for (final g in kit) g.name],
      'token': token,
    });
    _pings?.cancel();
    _pings = Timer.periodic(const Duration(milliseconds: 700), (_) {
      checkHost();
      ping();
    });
    _heard = _looked = _clock();
    ping();
  }

  String _name = '';
  int _colour = 0;
  List<Gun> _kit = const [Gun.rifle, Gun.smg];

  /// Uses a new connection after the old one dropped, keeping the same place.
  void resume(Link link) {
    _sub.cancel();
    _link.close();
    _link = link;
    _bestTrip = 1 << 30;
    _sub = link.messages.listen(
      (raw) {
        final m = checkFromHost(raw);
        if (m != null) _on(m);
      },
      onDone: _onClosed,
      onError: (_) => _onClosed(),
    );
    hello(name: _name, colour: _colour, kit: _kit);
  }

  int _heard = 0, _looked = 0;

  /// The host's phone can vanish without closing the connection, for example
  /// when its Wi-Fi is turned off. Then nothing at all arrives.
  void checkHost() {
    final t = _clock();
    // If this phone itself was asleep, the host was not silent.
    if (t - _looked > 2000) _heard = t;
    _looked = t;
    if (phase != PlayerPhase.playing || lost) return;
    if (t - _heard <= Tuning.silence) return;
    _sub.cancel();
    _link.close();
    _onClosed();
  }

  void ping() => _send({'t': 'ping', 'c': _clock()});

  void _send(Json m) => _link.send(m);

  void _on(Json m) {
    _heard = _clock();
    switch (m['t']) {
      case 'welcome':
        id = m['id'] as String;
        token = m['token'] as String;
        lost = false;
        if (phase == PlayerPhase.joining || phase == PlayerPhase.closed) {
          phase = PlayerPhase.lobby;
        }
      case 'refuse':
        refused = m['why'] as String;
        if (phase == PlayerPhase.playing) {
          // Back too late: the place is gone, but the scores are still here.
          lost = true;
          giveUp();
          return;
        }
        phase = PlayerPhase.closed;
      case 'pong':
        _onPong(m);
      case 'lobby':
        settings = MatchSettings.fromJson(m);
        problem = m['problem'] as String?;
        // The host chose to play again.
        if (phase == PlayerPhase.results && m['open'] == true) {
          phase = PlayerPhase.lobby;
        }
        players = [
          for (final p in m['players'] as List) LobbyPlayer(p as Json),
        ];
      case 'countdown':
        startAt = m['at'] as int;
        result = null;
        kills = const [];
        phase = PlayerPhase.countdown;
      case 'start':
        settings = MatchSettings.fromJson(m);
        startAt = m['at'] as int;
        endAt = m['end'] as int;
        dots = const [];
        mySpot = null;
        warning = null;
        phase = PlayerPhase.playing;
      case 'you':
        _onYou(m);
      case 'eliminated':
        kills = [
          ...kills,
          Kill(
            _who(m['by'] as String),
            _who(m['id'] as String),
            m['gun'] as String,
          ),
        ];
      case 'kills':
        kills = [
          for (final k in m['list'] as List)
            if (k case [final String by, final String to, final String gun])
              Kill(_who(by), _who(to), gun),
        ];
      case 'grenadeWarn':
        warning = GrenadeWarning(
          m['at'] as int,
          (m['bearing'] as num).toDouble(),
          (m['distance'] as num).toDouble(),
        );
      case 'grenadeBlast':
        warning = null;
      case 'map':
        dots = [for (final d in m['dots'] as List) MapDot(d as Json)];
        arenaRadius = (m['radius'] as num).toDouble();
        final me = m['me'] as Json?;
        mySpot = me == null
            ? null
            : Spot(
                (me['x'] as num).toDouble(),
                (me['y'] as num).toDouble(),
                accuracy: (me['acc'] as num).toDouble(),
              );
      case 'score':
        rows = [for (final r in m['players'] as List) ScoreRow(r as Json)];
        teamScores = _teams(m['teams']);
      case 'recording':
        recorders = (m['names'] as List).cast<String>();
      case 'end':
        rows = [for (final r in m['players'] as List) ScoreRow(r as Json)];
        _finish(
          MatchResult(
            why: m['why'] as String,
            teams: _teams(m['teams']),
            rows: rows,
            winner: m['winner'] as int?,
            best: m['best'] as String?,
          ),
        );
    }
    _events.add(m);
    notifyListeners();
  }

  /// The name is kept, because a player may leave before the match ends.
  ({String id, String name, int team}) _who(String id) {
    final p = player(id), r = rows.where((r) => r.id == id).firstOrNull;
    return (
      id: id,
      name: p?.name ?? r?.name ?? 'Player',
      team: p?.team ?? r?.team ?? -1,
    );
  }

  static Map<int, int> _teams(Object? j) => {
    for (final e in (j! as Json).entries) int.parse(e.key): e.value as int,
  };

  void _finish(MatchResult r) {
    result = r;
    teamScores = r.teams;
    phase = PlayerPhase.results;
    // Positions and warnings are deleted when the match ends.
    dots = const [];
    mySpot = null;
    warning = null;
  }

  void _onYou(Json m) {
    health = m['health'] as int;
    state = LifeState.values.byName(m['state'] as String);
    until = m['until'] as int;
    guns = [for (final g in m['guns'] as List) Gun.values.byName(g as String)];
    ammo = (m['ammo'] as List).cast<int>();
    hand = m['hand'] as int;
    reloadUntil = m['reload'] as int;
    grenades = m['grenades'] as int;
    heals = m['heals'] as int;
    hurt = {
      for (final e in (m['hurt'] as Json).entries)
        BodyPart.values.byName(e.key): e.value as int,
    };
  }

  void _onPong(Json m) {
    final sent = m['c'] as int, back = _clock();
    final trip = back - sent;
    if (trip < 0) return;
    delay = trip ~/ 2;
    // Start afresh now and then, in case the clocks drift apart.
    if (++_pingCount % 40 == 0) _bestTrip = 1 << 30;
    if (trip <= _bestTrip) {
      _bestTrip = trip;
      _offset = (m['h'] as int) + trip ~/ 2 - back;
    }
  }

  void _onClosed() {
    _pings?.cancel();
    if (phase == PlayerPhase.closed || lost) return;
    lostAt = _clock();
    // If the host leaves during a match, the last scores become the result.
    // Until then the caller may try to connect again.
    lost = true;
    _events.add(const {'t': 'lost'});
    notifyListeners();
  }

  bool lost = false;
  int lostAt = 0;

  /// Milliseconds until this match ends without its host.
  int get endsIn => lostAt + rules.connectionLost - _clock();

  void giveUp() {
    if (phase == PlayerPhase.playing) {
      final top = teamScores.values.fold(0, (a, b) => a > b ? a : b);
      final lead = teamScores.entries.where((e) => e.value == top).toList();
      _finish(
        MatchResult(
          why: 'hostLeft',
          teams: teamScores,
          rows: rows,
          winner: lead.length == 1 && top > 0 ? lead.first.key : null,
        ),
      );
    } else if (phase != PlayerPhase.results) {
      phase = PlayerPhase.closed;
    }
    notifyListeners();
  }

  // Actions

  /// How ready the gun is for its next shot, from 0 to 1.
  double get charge =>
      ((_clock() - _lastShot) / gunTuning[gun]!.shotGap).clamp(0, 1).toDouble();

  bool get canFire =>
      phase == PlayerPhase.playing &&
      !lost &&
      state == LifeState.alive &&
      !reloading &&
      ammo[hand] > 0 &&
      _clock() - _lastShot >= gunTuning[gun]!.shotGap;

  /// Returns false when the gun could not fire. The effect on this phone does
  /// not wait for the host.
  bool fire({
    BodyPart? part,
    List<double>? outfit,
    double? bearing,
    double? distance,
  }) {
    if (!canFire) return false;
    _lastShot = _clock();
    ammo = [...ammo]..[hand] -= 1;
    _send({
      't': 'shot',
      'part': part?.name,
      'at': hostNow < 0 ? 0 : hostNow,
      'outfit': outfit,
      'bearing': bearing,
      'distance': distance,
    });
    notifyListeners();
    return true;
  }

  void reload() => _send(const {'t': 'reload'});
  void swap() => _send(const {'t': 'swap'});
  void heal() => _send(
    state == LifeState.healing
        ? const {'t': 'healCancel'}
        : const {'t': 'heal'},
  );
  void aimGrenade() => _send(const {'t': 'grenadeAim'});
  void cancelGrenade() => _send(const {'t': 'grenadeCancel'});
  void throwGrenade(double bearing, double distance) => _send({
    't': 'grenadeThrow',
    'bearing': wrap360(bearing),
    'distance': distance,
  });
  void pickup({List<double>? outfit, double? bearing, double? distance}) =>
      _send({
        't': 'pickup',
        'outfit': outfit,
        'bearing': bearing,
        'distance': distance,
      });
  void stepOut() => _send(const {'t': 'stepOut'});
  void stepIn() => _send(const {'t': 'stepIn'});
  void sendOutfit(List<double> outfit) {
    assert(outfit.length == Outfit.length);
    _send({'t': 'outfit', 'outfit': outfit});
  }

  void sharing(bool on) => _send({'t': 'sharing', 'on': on});
  void recording(bool on) => _send({'t': 'recording', 'on': on});
  void sendFace(String to, String img) =>
      _send({'t': 'face', 'to': to, 'img': img});
  void position({
    double? lat,
    double? lon,
    double? x,
    double? y,
    required double accuracy,
    required double heading,
  }) => _send({
    't': 'position',
    'lat': lat,
    'lon': lon,
    'x': x,
    'y': y,
    'acc': accuracy.clamp(0, 500),
    'heading': wrap360(heading),
  });

  Future<void> leave() async {
    _pings?.cancel();
    if (!lost) _send(const {'t': 'leave'});
    phase = PlayerPhase.closed;
    await _sub.cancel();
    await _link.close();
  }

  @override
  void dispose() {
    _pings?.cancel();
    _sub.cancel();
    _link.close();
    _events.close();
    super.dispose();
  }
}
