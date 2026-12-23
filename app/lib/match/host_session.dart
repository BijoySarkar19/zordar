import 'dart:async';
import 'dart:math';

import '../net/protocol.dart';
import '../net/secure_link.dart';
import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/teams.dart';
import '../rules/tuning.dart';
import 'match_engine.dart';

enum HostPhase { lobby, countdown, playing, results }

/// One clock for the whole match. It never jumps when the phone's time changes.
class MatchClock {
  final _watch = Stopwatch()..start();
  int call() => 1000 + _watch.elapsedMilliseconds;
}

class Seat {
  Seat(this.id, this.token, this.name, this.colour, this.kit);
  final String id;
  final String token;
  final String name;
  int colour;
  List<Gun> kit;
  int team = 0;
  List<double>? outfit;
  bool sharing = false;
  bool recording = false;
  Link? link;

  /// When the last message came from this phone.
  int heard = 0;
}

/// The lobby and the running match, on the host's phone.
class HostSession {
  HostSession(this.rules, this.settings, {int Function()? clock})
    : now = clock ?? MatchClock().call;

  static const countdown = 3500;

  /// More than this many messages in a second is not a normal player.
  static const _maxRate = 80;

  final GameRules rules;
  MatchSettings settings;
  final int Function() now;
  final Map<String, Seat> seats = {};

  /// The key in the code. Players who are already here need the new one to come
  /// back after a lost connection. Null in tests without a network.
  String? key;
  final _random = Random.secure();
  HostPhase phase = HostPhase.lobby;
  MatchEngine? engine;
  int _next = 0;
  int _lastMap = 0;
  Timer? _timer;
  bool _closed = false;

  /// When each player last hit each other player, so that a face goes only to
  /// somebody who really hit its owner.
  final Map<(String, String), int> _lastHit = {};
  ({double lat, double lon})? _origin;

  /// Starts the regular updates. Tests call [tick] themselves instead.
  void run() =>
      _timer ??= Timer.periodic(const Duration(milliseconds: 50), (_) {
        _dropSilent();
        tick();
      });

  int _looked = 0;

  /// A phone that walks out of range does not say goodbye, and its connection
  /// can look open for minutes.
  void _dropSilent() {
    final t = now(), slept = t - _looked > 1000;
    _looked = t;
    for (final s in seats.values.toList()) {
      // If this phone itself was asleep, the others were not silent.
      if (slept) s.heard = t;
      final link = s.link;
      if (phase != HostPhase.playing || link == null) continue;
      if (t - s.heard <= Tuning.silence) continue;
      _lost(s);
      link.close();
    }
  }

  void connect(Link link, {void Function()? onClosed}) {
    Seat? seat;
    var second = now(), count = 0;
    // Someone who does not say hello soon is disconnected.
    final hello = Timer(const Duration(seconds: 6), () {
      if (seat == null) link.close();
    });
    link.messages.listen(
      (raw) {
        final t = now();
        if (t - second >= 1000) {
          second = t;
          count = 0;
        }
        if (++count > _maxRate) return;
        final m = checkFromPlayer(raw);
        if (m == null) return;
        if (seat == null) {
          if (m['t'] == 'hello') {
            seat = _hello(link, m);
            if (seat != null) hello.cancel();
            seat?.heard = t;
          }
          return;
        }
        seat!.heard = t;
        if (seat!.link == link) _message(seat!, m);
      },
      onDone: () {
        hello.cancel();
        if (seat?.link == link) _lost(seat!);
        onClosed?.call();
      },
      onError: (_) {},
    );
  }

  Seat? _hello(Link link, Json m) {
    void refuse(String why) {
      link
        ..send({'t': 'refuse', 'why': why})
        ..close();
    }

    if (m['version'] != protocolVersion) {
      refuse('version');
      return null;
    }
    final token = m['token'] as String?;
    if (token != null) {
      final old = seats.values.where((s) => s.token == token).firstOrNull;
      if (old != null) return _rejoin(old, link);
    }
    if (phase != HostPhase.lobby && phase != HostPhase.results) {
      refuse('started');
      return null;
    }
    if (seats.length >= Teams.capacity(rules, settings.mode)) {
      refuse('full');
      return null;
    }
    final seat = Seat(
      'p${_next++}',
      List.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join(),
      _uniqueName(cleanName(m['name'] as String)),
      m['colour'] as int,
      _guns(m['guns']),
    )..link = link;
    seats[seat.id] = seat;
    _welcome(seat);
    _joined(seat);
    _sendLobby();
    return seat;
  }

  void _welcome(Seat seat) => seat.link?.send({
    't': 'welcome',
    'id': seat.id,
    'token': seat.token,
    'key': key,
  });

  Seat? _rejoin(Seat seat, Link link) {
    final old = seat.link;
    seat.link = link;
    old?.close();
    _welcome(seat);
    final back = engine?.reconnected(seat.id, now());
    if (phase == HostPhase.playing && back == null) {
      link
        ..send({'t': 'refuse', 'why': 'late'})
        ..close();
      seat.link = null;
      return null;
    }
    _sendLobby();
    if (back != null) _send(back);
    return seat;
  }

  String _uniqueName(String name) {
    final taken = {for (final s in seats.values) s.name};
    if (!taken.contains(name)) return name;
    for (var i = 2; ; i++) {
      final base = name.length > 11 ? name.substring(0, 11) : name;
      if (!taken.contains('$base $i')) return '$base $i';
    }
  }

  static List<Gun> _guns(Object? names) {
    final g = [for (final n in names! as List) Gun.values.byName(n as String)];
    // Two of the same gun is not a choice of two.
    if (g[0] == g[1]) g[1] = Gun.values.firstWhere((o) => o != g[0]);
    return g;
  }

  void _lost(Seat seat) {
    seat
      ..link = null
      ..sharing = false
      ..recording = false;
    if (phase == HostPhase.lobby || phase == HostPhase.results) {
      seats.remove(seat.id);
      if (!_settled) _mix();
    } else {
      engine?.disconnected(seat.id, now());
    }
    _sendRecording();
    _sendLobby();
  }

  void _message(Seat seat, Json m) {
    switch (m['t']) {
      case 'ping':
        seat.link?.send({'t': 'pong', 'c': m['c'], 'h': now()});
      case 'leave':
        final link = seat.link;
        _lost(seat);
        link?.close();
      case 'profile' when phase == HostPhase.lobby:
        seat
          ..colour = m['colour'] as int
          ..kit = _guns(m['guns']);
        _sendLobby();
      case 'outfit':
        if (phase == HostPhase.results) return;
        seat.outfit = (m['outfit'] as List).cast<num>().map((n) {
          return n.toDouble();
        }).toList();
        engine?.setOutfit(seat.id, seat.outfit!);
        _sendLobby();
      case 'sharing':
        seat.sharing = m['on'] as bool;
      case 'recording':
        seat.recording = m['on'] as bool;
        _sendRecording();
      case 'face':
        _face(seat, m);
      case 'position':
        _position(seat, m);
      default:
        final e = engine;
        if (phase == HostPhase.playing && e != null) {
          _send(e.handle(seat.id, m, now()));
        }
    }
  }

  void _face(Seat from, Json m) {
    final to = seats[m['to']];
    final hit = _lastHit[(m['to'] as String, from.id)];
    if (!from.sharing || to == null || !to.sharing) return;
    if (hit == null || now() - hit > 4000) return;
    // Passed straight on. The host's phone does not show or keep it.
    to.link?.send({'t': 'face', 'from': from.id, 'img': m['img']});
  }

  void _position(Seat seat, Json m) {
    final e = engine;
    if (e == null || phase != HostPhase.playing) return;
    final accuracy = (m['acc'] as num).toDouble();
    final heading = (m['heading'] as num).toDouble();
    Spot? spot;
    if (m['lat'] != null && m['lon'] != null) {
      final lat = (m['lat'] as num).toDouble();
      final lon = (m['lon'] as num).toDouble();
      final o = _origin ??= (lat: lat, lon: lon);
      spot = Spot(
        (lon - o.lon) * 111320 * cos(rad(o.lat)),
        (lat - o.lat) * 110540,
        accuracy: accuracy,
      );
    } else if (m['x'] != null && m['y'] != null) {
      spot = Spot(
        (m['x'] as num).toDouble(),
        (m['y'] as num).toDouble(),
        accuracy: accuracy,
      );
    }
    e.setPosition(seat.id, spot, heading);
  }

  // Lobby

  /// Teams are mixed again each time somebody joins or leaves, until the host
  /// changes them or a match starts. After that nobody is moved automatically.
  bool _settled = false;

  bool get _canArrange =>
      phase == HostPhase.lobby && settings.mode != GameMode.solo;

  void _joined(Seat seat) {
    if (!_settled) return _mix();
    seat.team = Teams.place(rules, settings.mode, [
      for (final s in seats.values)
        if (s != seat) s.team,
    ], _random);
  }

  void _mix() {
    final teams = Teams.assign(
      rules,
      settings.mode,
      seats.keys.toList(),
      _random,
    );
    for (final s in seats.values) {
      s.team = teams[s.id]!;
    }
  }

  // Only the host's own screen calls these three. No message from another
  // phone can change a team.

  /// New random teams.
  void shuffleTeams() {
    if (!_canArrange) return;
    final before = [for (final s in seats.values) s.team].join(',');
    for (var i = 0; i < 8; i++) {
      _mix();
      // The button must be seen to do something.
      if ([for (final s in seats.values) s.team].join(',') != before) break;
    }
    _settled = true;
    _sendLobby();
  }

  void moveToTeam(String id, int team) {
    final seat = seats[id];
    if (seat == null || !_canArrange) return;
    final m = rules.modes[settings.mode]!;
    final size = seats.values.where((s) => s.team == team && s != seat).length;
    if (team < 0 || team >= m.maxTeams || size >= m.teamSize) return;
    seat.team = team;
    _settled = true;
    _sendLobby();
  }

  /// Two players change places, which also works when every team is full.
  void swapPlayers(String one, String two) {
    final a = seats[one], b = seats[two];
    if (a == null || b == null || !_canArrange) return;
    final team = a.team;
    a.team = b.team;
    b.team = team;
    _settled = true;
    _sendLobby();
  }

  String? get problem => Teams.problem(rules, settings.mode, {
    for (final s in seats.values) s.id: s.team,
  });

  void _sendLobby() {
    if (_closed) return;
    _all({
      't': 'lobby',
      ...settings.toJson(),
      'open': phase == HostPhase.lobby,
      'problem': problem,
      'players': [
        for (final s in seats.values)
          {
            'id': s.id,
            'name': s.name,
            'colour': s.colour,
            'team': s.team,
            'scanned': s.outfit != null,
            'here': s.link != null,
          },
      ],
    });
  }

  void _sendRecording() => _all({
    't': 'recording',
    'names': [
      for (final s in seats.values)
        if (s.recording) s.name,
    ],
  });

  /// Returns why the match cannot start, or null once it is starting.
  String? start() {
    if (phase != HostPhase.lobby) return 'Already started';
    final why = problem;
    if (why != null) return why;
    final e = MatchEngine(rules, settings);
    for (final s in seats.values) {
      e.add(s.id, s.name, s.team, s.kit, outfit: s.outfit);
    }
    engine = e;
    _settled = true;
    _origin = null;
    _lastHit.clear();
    phase = HostPhase.countdown;
    final at = now() + countdown;
    _all({'t': 'countdown', 'at': at});
    _startAt = at;
    return null;
  }

  int _startAt = 0;

  /// Back to the lobby with the same players, for another match.
  void again() {
    if (phase != HostPhase.results) return;
    phase = HostPhase.lobby;
    engine = null;
    seats.removeWhere((_, s) => s.link == null);
    _all({'t': 'code', 'key': key});
    _sendLobby();
  }

  void endMatch() {
    final e = engine;
    if (phase == HostPhase.playing && e != null) _send(e.end('host'));
  }

  void tick() {
    final e = engine;
    if (e == null || _closed) return;
    final t = now();
    if (phase == HostPhase.countdown && t >= _startAt) {
      phase = HostPhase.playing;
      _send(e.start(t));
      for (final s in seats.values) {
        if (s.link == null) e.disconnected(s.id, t);
      }
    }
    if (phase != HostPhase.playing) return;
    _send(e.tick(t));
    if (!e.over) _send(e.checkOpponents(t));
    if (!e.over && t - _lastMap >= 250) {
      _lastMap = t;
      _send(e.maps());
    }
  }

  void _send(List<Out> out) {
    for (final o in out) {
      if (o.msg['t'] == 'hit') {
        _lastHit[(o.msg['by'] as String, o.msg['to'] as String)] = now();
      }
      if (o.to == null) {
        _all(o.msg);
      } else if (o.msg['t'] == 'map') {
        final me = engine?.fighters[o.to]?.spot;
        seats[o.to]?.link?.send({
          ...o.msg,
          'radius': Tuning.arenaRadius[settings.arena],
          'me': me == null ? null : {'x': me.x, 'y': me.y, 'acc': me.accuracy},
        });
      } else {
        seats[o.to]?.link?.send(o.msg);
      }
      if (o.msg['t'] == 'end') _ended();
    }
  }

  void _ended() {
    phase = HostPhase.results;
    _origin = null;
    _lastHit.clear();
    for (final s in seats.values) {
      s.outfit = null;
    }
  }

  void _all(Json m) {
    for (final s in seats.values) {
      s.link?.send(m);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _timer?.cancel();
    await Future.wait([
      for (final s in seats.values.toList())
        if (s.link != null) s.link!.close(),
    ]);
  }
}
