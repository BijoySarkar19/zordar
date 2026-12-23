import '../match/match_engine.dart';
import '../match/target_resolver.dart';
import '../rules/game_rules.dart';

/// Players must run the same version. Raise this when messages or rules change.
const protocolVersion = 5;

typedef _Check = bool Function(Object? v);

bool _bool(Object? v) => v is bool;
bool _json(Object? v) => v is Map<String, dynamic>;
_Check _int(int min, int max) =>
    (v) => v is int && v >= min && v <= max;
_Check _num(num min, num max) =>
    (v) => v is num && v.isFinite && v >= min && v <= max;
_Check _text(int max) =>
    (v) => v is String && v.length <= max;
_Check _oneOf(List<Enum> values) =>
    (v) => v is String && values.any((e) => e.name == v);
_Check _orNull(_Check c) =>
    (v) => v == null || c(v);
_Check _list(_Check c, int min, int max) =>
    (v) => v is List && v.length >= min && v.length <= max && v.every(c);

final _time = _int(0, 1 << 40);
final _bearing = _num(0, 360);
final _outfit = _list(_num(0, 1), Outfit.length, Outfit.length);
final _id = _text(16);
final _seen = <String, _Check>{
  'outfit': _orNull(_outfit),
  'bearing': _orNull(_bearing),
  'distance': _orNull(_num(0, 200)),
};

/// What a player may send. Every field is checked, and extra ones are dropped,
/// because the host must not trust another phone.
final Map<String, Map<String, _Check>> _fromPlayer = {
  'hello': {
    'version': _int(0, 1 << 20),
    'name': _text(14),
    'colour': _int(0, 4),
    'guns': _list(_oneOf(Gun.values), 2, 2),
    'token': _orNull(_text(40)),
  },
  'profile': {'colour': _int(0, 4), 'guns': _list(_oneOf(Gun.values), 2, 2)},
  'outfit': {'outfit': _outfit},
  'ping': {'c': _time},
  'shot': {'part': _orNull(_oneOf(BodyPart.values)), 'at': _time, ..._seen},
  'reload': {},
  'swap': {},
  'heal': {},
  'healCancel': {},
  'grenadeAim': {},
  'grenadeCancel': {},
  'grenadeThrow': {'bearing': _bearing, 'distance': _num(0, 10)},
  'pickup': _seen,
  'stepOut': {},
  'stepIn': {},
  'position': {
    'lat': _orNull(_num(-90, 90)),
    'lon': _orNull(_num(-180, 180)),
    'x': _orNull(_num(-5000, 5000)),
    'y': _orNull(_num(-5000, 5000)),
    'acc': _num(0, 500),
    'heading': _bearing,
  },
  'sharing': {'on': _bool},
  'recording': {'on': _bool},
  'face': {'to': _id, 'img': _text(24000)},
  'leave': {},
};

final _players = _list(_json, 0, 12);

/// What the host may send. A player checks these too.
final Map<String, Map<String, _Check>> _fromHost = {
  'welcome': {'id': _id, 'token': _text(40), 'key': _orNull(_text(40))},
  'code': {'key': _orNull(_text(40))},
  'refuse': {'why': _text(20)},
  'lobby': {
    'mode': _oneOf(GameMode.values),
    'arena': _oneOf(Arena.values),
    'minutes': _int(1, 60),
    'opponents': _bool,
    'limit': _orNull(_int(1, 1000)),
    'open': _bool,
    'players': _players,
    'problem': _orNull(_text(80)),
  },
  'countdown': {'at': _time},
  'start': {
    'at': _time,
    'end': _time,
    'mode': _oneOf(GameMode.values),
    'arena': _oneOf(Arena.values),
    'minutes': _int(1, 60),
    'opponents': _bool,
    'limit': _orNull(_int(1, 1000)),
  },
  'pong': {'c': _time, 'h': _time},
  'you': {
    'health': _int(0, 1000),
    'state': _oneOf(LifeState.values),
    'until': _time,
    'guns': _list(_oneOf(Gun.values), 2, 2),
    'ammo': _list(_int(0, 999), 2, 2),
    'hand': _int(0, 1),
    'reload': _time,
    'grenades': _int(0, 99),
    'heals': _int(0, 99),
    'hurt': _json,
  },
  'miss': {'why': _text(20)},
  'hit': {
    'by': _id,
    'to': _id,
    'gun': _text(10),
    'part': _orNull(_oneOf(BodyPart.values)),
    'damage': _int(0, 1000),
    'health': _int(0, 1000),
  },
  'eliminated': {'id': _id, 'by': _id, 'gun': _text(10)},
  // Each one is who, whom and the gun.
  'kills': {'list': _list(_list(_id, 3, 3), 0, MatchEngine.maxLog)},
  'respawn': {'id': _id},
  'healed': {},
  'grenadeWarn': {'at': _time, 'bearing': _bearing, 'distance': _num(0, 100)},
  'grenadeBlast': {},
  'picked': {
    'gun': _orNull(_oneOf(Gun.values)),
    'heals': _int(0, 99),
    'grenades': _int(0, 99),
  },
  'pickupFailed': {'why': _text(20)},
  'map': {
    'dots': _list(_json, 0, 12),
    'me': _orNull(_json),
    'radius': _num(0, 1000),
  },
  'score': {'teams': _json, 'players': _players},
  'end': {
    'why': _text(20),
    'teams': _json,
    'winner': _orNull(_int(0, 11)),
    'best': _orNull(_id),
    'players': _players,
  },
  'recording': {'names': _list(_text(14), 0, 12)},
  'face': {'from': _id, 'img': _text(24000)},
};

/// Returns a clean copy, or null if the message is not valid.
Json? checkFromPlayer(Object? m) => _check(m, _fromPlayer);
Json? checkFromHost(Object? m) => _check(m, _fromHost);

Json? _check(Object? m, Map<String, Map<String, _Check>> all) {
  if (m is! Map<String, dynamic>) return null;
  final fields = all[m['t']];
  if (fields == null) return null;
  final clean = <String, dynamic>{'t': m['t']};
  for (final e in fields.entries) {
    if (!e.value(m[e.key])) return null;
    clean[e.key] = m[e.key];
  }
  return clean;
}

/// Tidies a nickname so it cannot break the layout of another screen.
String cleanName(String name) {
  final s = name
      .replaceAll(RegExp(r'[\p{C}\p{Zl}\p{Zp}]', unicode: true), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.isEmpty) return 'Player';
  return String.fromCharCodes(s.runes.take(14)).trim();
}
