import 'dart:math' as math;

import '../rules/game_rules.dart';
import '../rules/geometry.dart';
import '../rules/teams.dart';
import '../rules/tuning.dart';
import 'target_resolver.dart';

typedef Json = Map<String, dynamic>;

enum LifeState {
  alive,
  healing,
  aimingGrenade,
  eliminated,
  protected,
  steppedOut,
}

class MatchSettings {
  const MatchSettings({
    this.mode = GameMode.solo,
    this.arena = Arena.house,
    this.minutes = 10,
    this.showOpponents = false,
    this.scoreLimit,
  });

  factory MatchSettings.fromJson(Json j) => MatchSettings(
    mode: GameMode.values.byName(j['mode'] as String),
    arena: Arena.values.byName(j['arena'] as String),
    minutes: j['minutes'] as int,
    showOpponents: j['opponents'] as bool,
    scoreLimit: j['limit'] as int?,
  );

  final GameMode mode;
  final Arena arena;
  final int minutes;
  final bool showOpponents;
  final int? scoreLimit;

  MatchSettings copy({
    GameMode? mode,
    Arena? arena,
    int? minutes,
    bool? showOpponents,
    int? Function()? scoreLimit,
  }) => MatchSettings(
    mode: mode ?? this.mode,
    arena: arena ?? this.arena,
    minutes: minutes ?? this.minutes,
    showOpponents: showOpponents ?? this.showOpponents,
    scoreLimit: scoreLimit == null ? this.scoreLimit : scoreLimit(),
  );

  Json toJson() => {
    'mode': mode.name,
    'arena': arena.name,
    'minutes': minutes,
    'opponents': showOpponents,
    'limit': scoreLimit,
  };
}

/// A message for one player, or for everyone when [to] is null.
class Out {
  const Out(this.to, this.msg);
  final String? to;
  final Json msg;
}

class Fighter {
  Fighter(this.id, this.name, this.team, this.kit);

  final String id;
  final String name;
  final int team;

  /// The two guns chosen before the match. Every new life starts with them.
  final List<Gun> kit;

  late List<Gun> guns;
  late List<int> ammo;
  int hand = 0;
  int health = 0;
  int grenades = 0;
  int heals = 0;
  LifeState state = LifeState.alive;

  /// When the current state ends, or 0 when it has no end.
  int until = 0;
  int reloadUntil = 0;
  int lastShot = -100000;
  int eliminatedAt = -100000;
  final Map<BodyPart, int> hurt = {};

  /// What others can still take after an elimination.
  Gun? lootGun;
  int lootGrenades = 0, lootHeals = 0;

  List<double>? outfit;
  Spot? spot;
  double? heading;
  bool connected = true;
  int lostAt = 0;

  int kills = 0, deaths = 0, shots = 0, hits = 0, dealt = 0;

  Gun get gun => guns[hand];
  bool get living =>
      state == LifeState.alive ||
      state == LifeState.healing ||
      state == LifeState.aimingGrenade;
  bool get canBeHurt => living && connected;

  Json you(int now) => {
    't': 'you',
    'health': health,
    'state': state.name,
    'until': until,
    'guns': [for (final g in guns) g.name],
    'ammo': ammo,
    'hand': hand,
    'reload': reloadUntil > now ? reloadUntil : 0,
    'grenades': grenades,
    'heals': heals,
    'hurt': {for (final e in hurt.entries) e.key.name: e.value},
  };

  Json result() => {
    'id': id,
    'name': name,
    'team': team,
    'kills': kills,
    'deaths': deaths,
    'shots': shots,
    'hits': hits,
    'damage': dealt,
  };
}

class _Grenade {
  _Grenade(this.thrower, this.spot, this.at);
  final Fighter thrower;
  final Spot spot;
  final int at;
}

/// The host's referee. It decides every hit, health value and score. It has no
/// clock, network or camera of its own: the caller passes the time in.
class MatchEngine {
  MatchEngine(this.rules, this.settings);

  final GameRules rules;
  final MatchSettings settings;
  final Map<String, Fighter> fighters = {};
  final List<_Grenade> _grenades = [];

  /// Every elimination: who, whom and the gun. A player who comes back gets
  /// the newest ones, so their list is complete again.
  final List<List<String>> kills = [];
  static const maxLog = 200;
  int startAt = 0;
  int endAt = 0;
  bool over = false;

  bool get _teamGame => settings.mode != GameMode.solo;

  void add(
    String id,
    String name,
    int team,
    List<Gun> kit, {
    List<double>? outfit,
  }) => fighters[id] = Fighter(id, name, team, List.of(kit))..outfit = outfit;

  List<Out> start(int at) {
    startAt = at;
    endAt = at + settings.minutes * 60000;
    for (final f in fighters.values) {
      _newLife(f);
      f.state = LifeState.alive;
      f.until = 0;
    }
    return [
      Out(null, {'t': 'start', 'at': at, 'end': endAt, ...settings.toJson()}),
      for (final f in fighters.values) Out(f.id, f.you(at)),
      _score(),
    ];
  }

  void _newLife(Fighter f) {
    f
      ..guns = List.of(f.kit)
      ..ammo = [for (final g in f.kit) gunTuning[g]!.magazine]
      ..hand = 0
      ..health = rules.health
      ..grenades = rules.startGrenades
      ..heals = rules.startHeals
      ..reloadUntil = 0
      ..lootGun = null
      ..lootGrenades = 0
      ..lootHeals = 0
      ..hurt.clear();
  }

  /// Handles one action from one player. Anything not allowed is ignored.
  List<Out> handle(String id, Json m, int now) {
    final f = fighters[id];
    if (f == null || over || now < startAt || !f.connected) return const [];
    final due = tick(now);
    if (over) return due;
    return [...due, ..._act(f, m, now)];
  }

  List<Out> _act(Fighter f, Json m, int now) {
    switch (m['t']) {
      case 'shot':
        return _shot(f, m, now);
      case 'reload':
        final full = gunTuning[f.gun]!;
        if (f.state != LifeState.alive ||
            f.reloadUntil > now ||
            f.ammo[f.hand] == full.magazine) {
          return const [];
        }
        f.reloadUntil = now + full.reload;
      case 'swap':
        if (f.state != LifeState.alive) return const [];
        f
          ..hand = 1 - f.hand
          ..reloadUntil = 0;
      case 'heal':
        if (f.state != LifeState.alive ||
            f.heals == 0 ||
            f.health >= rules.health) {
          return const [];
        }
        f
          ..state = LifeState.healing
          ..until = now + rules.healTime
          ..reloadUntil = 0;
      case 'healCancel':
        if (f.state != LifeState.healing) return const [];
        _backToAlive(f);
      case 'grenadeAim':
        if (f.state != LifeState.alive || f.grenades == 0) return const [];
        f
          ..state = LifeState.aimingGrenade
          ..until = now + rules.grenadeCountdown
          ..reloadUntil = 0;
      case 'grenadeCancel':
        if (f.state != LifeState.aimingGrenade) return const [];
        _backToAlive(f);
      case 'grenadeThrow':
        return _throw(f, m, now);
      case 'pickup':
        return _pickup(f, m, now);
      case 'stepOut':
        if (f.state == LifeState.steppedOut) return const [];
        // Leaving while out keeps the wait: coming back starts it again.
        f
          ..state = LifeState.steppedOut
          ..until = 0
          ..reloadUntil = 0;
      case 'stepIn':
        if (f.state != LifeState.steppedOut) return const [];
        f
          ..state = LifeState.eliminated
          ..until = now + rules.respawnWait;
      default:
        return const [];
    }
    return [Out(f.id, f.you(now))];
  }

  void _backToAlive(Fighter f) => f
    ..state = LifeState.alive
    ..until = 0;

  bool canFire(Fighter f, int now) =>
      (f.state == LifeState.alive ||
          (f.state == LifeState.healing && rules.canShootWhileHealing)) &&
      f.reloadUntil <= now &&
      f.ammo[f.hand] > 0 &&
      now - f.lastShot >= gunTuning[f.gun]!.shotGap - Tuning.shotGapSlack;

  List<Out> _shot(Fighter f, Json m, int now) {
    final at = math.min(now, math.max(now - 1000, m['at'] as int? ?? now));
    // Fired before being eliminated, but the message arrived just after.
    final trade =
        f.state == LifeState.eliminated &&
        at < f.eliminatedAt &&
        now - f.eliminatedAt <= Tuning.tradeWindow &&
        f.ammo[f.hand] > 0;
    if (!trade && !canFire(f, now)) return const [];
    // Counted from when it was fired. If it was held up on the way, the next
    // fair shot would otherwise seem too early and be lost.
    final fired = math.max(at, now - Tuning.lateShot);
    final soonest =
        f.lastShot + gunTuning[f.gun]!.shotGap - Tuning.shotGapSlack;
    f
      ..lastShot = math.min(now, math.max(fired, soonest))
      ..shots += 1
      ..ammo[f.hand] -= 1;
    final gun = f.gun;
    final out = <Out>[if (!trade) Out(f.id, f.you(now))];

    final part = m['part'] == null
        ? null
        : BodyPart.values.byName(m['part'] as String);
    final distance = (m['distance'] as num?)?.toDouble();
    final bearing = (m['bearing'] as num?)?.toDouble();
    if (part == null) return [...out, _miss(f, 'nobody')];
    if (distance != null && distance > gunTuning[gun]!.range[settings.arena]!) {
      return [...out, _miss(f, 'range')];
    }
    // Teammates and players who are out are considered too, so that shooting
    // one of them does not count against somebody else.
    final match = TargetResolver.resolve(
      Sighting(
        outfit: (m['outfit'] as List?)?.cast<double>(),
        from: f.spot,
        bearing: bearing,
        distance: distance,
      ),
      [
        for (final o in fighters.values)
          if (o != f && o.connected && o.state != LifeState.steppedOut)
            Candidate(o.id, outfit: o.outfit, spot: o.spot, heading: o.heading),
      ],
    );
    if (match == null) return [...out, _miss(f, 'unsure')];
    final target = fighters[match.id]!;
    if (target.team == f.team) return [...out, _miss(f, 'teammate')];
    if (!target.canBeHurt) return [...out, _miss(f, 'protected')];
    f.hits += 1;
    return [
      ...out,
      ..._hurt(
        target,
        f,
        rules.damageFor(gun, part.area),
        now,
        part: part,
        weapon: gun.name,
      ),
    ];
  }

  Out _miss(Fighter f, String why) => Out(f.id, {'t': 'miss', 'why': why});

  List<Out> _hurt(
    Fighter target,
    Fighter by,
    int damage,
    int now, {
    BodyPart? part,
    required String weapon,
  }) {
    final taken = math.min(damage, target.health);
    target.health -= taken;
    if (part != null) target.hurt[part] = (target.hurt[part] ?? 0) + damage;
    if (by != target) by.dealt += taken;
    final hit = {
      't': 'hit',
      'by': by.id,
      'to': target.id,
      'gun': weapon,
      'part': part?.name,
      'damage': damage,
      'health': target.health,
    };
    final out = <Out>[Out(target.id, hit), if (by != target) Out(by.id, hit)];
    if (target.health > 0) {
      if (target.state == LifeState.healing && rules.hitCancelsHeal) {
        _backToAlive(target);
      }
      return [...out, Out(target.id, target.you(now))];
    }
    target
      ..deaths += 1
      ..state = LifeState.eliminated
      ..until = now + rules.respawnWait
      ..eliminatedAt = now
      ..reloadUntil = 0
      ..lootGun = target.gun
      ..lootGrenades = target.grenades
      ..lootHeals = target.heals;
    if (by.team != target.team) by.kills += 1;
    kills.add([by.id, target.id, weapon]);
    out
      ..add(
        Out(null, {
          't': 'eliminated',
          'id': target.id,
          'by': by.id,
          'gun': weapon,
        }),
      )
      ..add(Out(target.id, target.you(now)))
      ..add(_score());
    final limit = settings.scoreLimit;
    if (limit != null && (scores()[by.team] ?? 0) >= limit) {
      out.addAll(_finish('limit'));
    }
    return out;
  }

  List<Out> _throw(Fighter f, Json m, int now) {
    if (f.state != LifeState.aimingGrenade) return const [];
    final from = f.spot ?? const Spot(0, 0, accuracy: 50);
    final spot = from.moved(
      (m['bearing'] as num).toDouble(),
      (m['distance'] as num).toDouble(),
    );
    final grenade = _Grenade(f, spot, f.until);
    _grenades.add(grenade);
    f.grenades -= 1;
    _backToAlive(f);
    final warnings = <Out>[];
    for (final o in fighters.values) {
      if (o.spot == null || !o.canBeHurt) continue;
      final d = o.spot!.distanceTo(spot);
      if (d > Tuning.warnRadius) continue;
      warnings.add(
        Out(o.id, {
          't': 'grenadeWarn',
          'at': grenade.at,
          'bearing': o.spot!.bearingTo(spot),
          'distance': d,
        }),
      );
    }
    return [Out(f.id, f.you(now)), ...warnings];
  }

  List<Out> _explode(Fighter thrower, Spot? spot, int now, {Fighter? held}) {
    final out = <Out>[];
    // Work out every distance first, so the order of players cannot matter.
    final caught = <(Fighter, int, double)>[];
    for (final o in fighters.values) {
      if (!o.canBeHurt) continue;
      if (o == thrower && !rules.grenadeHurtsThrower) continue;
      if (o != thrower &&
          o.team == thrower.team &&
          !rules.grenadeHurtsTeammates) {
        continue;
      }
      double distance, uncertainty;
      if (o == held) {
        distance = uncertainty = 0;
      } else if (spot == null || o.spot == null) {
        continue;
      } else {
        distance = o.spot!.distanceTo(spot);
        uncertainty = math.max(o.spot!.accuracy, spot.accuracy);
      }
      final damage = rules.blastDamage(distance, uncertainty: uncertainty);
      if (damage > 0) caught.add((o, damage, distance));
    }
    for (final o in fighters.values) {
      final near =
          o == held ||
          (spot != null &&
              o.spot != null &&
              o.spot!.distanceTo(spot) <= Tuning.warnRadius);
      if (near) out.add(Out(o.id, {'t': 'grenadeBlast'}));
    }
    for (final (o, damage, _) in caught) {
      if (over) break;
      out.addAll(_hurt(o, thrower, damage, now, weapon: 'grenade'));
    }
    return out;
  }

  List<Out> _pickup(Fighter f, Json m, int now) {
    if (f.state != LifeState.alive) return const [];
    final distance = (m['distance'] as num?)?.toDouble() ?? 99;
    if (distance > Tuning.pickupRange) return [_noPickup(f, 'far')];
    final match = TargetResolver.resolve(
      Sighting(
        outfit: (m['outfit'] as List?)?.cast<double>(),
        from: f.spot,
        bearing: (m['bearing'] as num?)?.toDouble(),
      ),
      [
        for (final o in fighters.values)
          if (o != f && o.state == LifeState.eliminated)
            Candidate(o.id, outfit: o.outfit, spot: o.spot, heading: o.heading),
      ],
    );
    final from = match == null ? null : fighters[match.id];
    if (from == null) return [_noPickup(f, 'unsure')];
    final heals = math.min(from.lootHeals, rules.maxHeals - f.heals);
    final grenades = math.min(
      from.lootGrenades,
      rules.maxGrenades - f.grenades,
    );
    final gun = from.lootGun;
    // Taking a gun you already carry only fills its magazine.
    if (gun != null) {
      final same = f.guns.indexOf(gun);
      final slot = same >= 0 ? same : f.hand;
      f
        ..guns[slot] = gun
        ..ammo[slot] = gunTuning[gun]!.magazine
        ..reloadUntil = 0;
    }
    if (gun == null && heals == 0 && grenades == 0) {
      return [_noPickup(f, 'empty')];
    }
    f
      ..heals += heals
      ..grenades += grenades;
    from
      ..lootGun = null
      ..lootHeals -= heals
      ..lootGrenades -= grenades;
    return [
      Out(f.id, {
        't': 'picked',
        'gun': gun?.name,
        'heals': heals,
        'grenades': grenades,
      }),
      Out(f.id, f.you(now)),
    ];
  }

  Out _noPickup(Fighter f, String why) =>
      Out(f.id, {'t': 'pickupFailed', 'why': why});

  /// Moves everything on to [now]. Call it often, about 20 times a second.
  List<Out> tick(int now) {
    if (over || startAt == 0 || now < startAt) return const [];
    final out = <Out>[];
    final due = _grenades.where((g) => g.at <= now).toList();
    _grenades.removeWhere((g) => g.at <= now);
    for (final g in due) {
      out.addAll(_explode(g.thrower, g.spot, now));
      if (over) return out;
    }
    for (final f in fighters.values.toList()) {
      if (f.reloadUntil > 0 && f.reloadUntil <= now) {
        f
          ..reloadUntil = 0
          ..ammo[f.hand] = gunTuning[f.gun]!.magazine;
        out.add(Out(f.id, f.you(now)));
      }
      // A loop, because a phone that stutters may owe more than one change.
      while (f.until > 0 && f.until <= now && !over) {
        out.addAll(_stateEnds(f, now));
      }
      if (over) return out;
    }
    if (now >= endAt) out.addAll(_finish('time'));
    return out;
  }

  List<Out> _stateEnds(Fighter f, int now) {
    switch (f.state) {
      case LifeState.healing:
        f
          ..health = rules.healed(f.health)
          ..heals -= 1;
        // The body image clears as health comes back.
        if (f.health == rules.health) f.hurt.clear();
        _backToAlive(f);
        return [
          Out(f.id, f.you(now)),
          Out(f.id, const {'t': 'healed'}),
        ];
      case LifeState.aimingGrenade:
        f.grenades -= 1;
        _backToAlive(f);
        final out = _explode(f, f.spot, now, held: f);
        return [...out, Out(f.id, f.you(now))];
      case LifeState.eliminated:
        _newLife(f);
        f
          ..state = LifeState.protected
          ..until = f.until + rules.protection;
        return [
          Out(f.id, f.you(now)),
          Out(null, {'t': 'respawn', 'id': f.id}),
        ];
      case LifeState.protected:
        _backToAlive(f);
        return [Out(f.id, f.you(now))];
      case LifeState.alive || LifeState.steppedOut:
        f.until = 0;
        return const [];
    }
  }

  void setPosition(String id, Spot? spot, double? heading) {
    fighters[id]
      ?..spot = spot
      ..heading = heading;
  }

  void setOutfit(String id, List<double> outfit) =>
      fighters[id]?.outfit = outfit;

  /// The map for each player. Opponents are left out here, before anything is
  /// sent, unless the host turned them on.
  List<Out> maps() => [
    for (final me in fighters.values)
      if (me.connected)
        Out(me.id, {
          't': 'map',
          'dots': [
            for (final o in fighters.values)
              if (o != me &&
                  o.spot != null &&
                  o.connected &&
                  ((_teamGame && o.team == me.team) || settings.showOpponents))
                {
                  'id': o.id,
                  'team': o.team,
                  'x': _round(o.spot!.x),
                  'y': _round(o.spot!.y),
                  'acc': _round(o.spot!.accuracy),
                  'out': o.state == LifeState.eliminated,
                },
          ],
        }),
  ];

  static double _round(double v) => (v * 10).roundToDouble() / 10;

  /// A dropped player cannot be hit, and their place is held for a while.
  void disconnected(String id, int now) {
    final f = fighters[id];
    if (f == null) return;
    f
      ..connected = false
      ..lostAt = now;
    if (f.state == LifeState.healing || f.state == LifeState.aimingGrenade) {
      _backToAlive(f);
    }
  }

  /// Returns null when the place is gone.
  List<Out>? reconnected(String id, int now) {
    final f = fighters[id];
    if (f == null || over || now - f.lostAt > rules.connectionLost) return null;
    f.connected = true;
    if (f.state != LifeState.steppedOut) {
      f
        ..state = LifeState.eliminated
        ..until = now + rules.respawnWait;
    }
    return [
      Out(id, {
        't': 'start',
        'at': startAt,
        'end': endAt,
        ...settings.toJson(),
      }),
      Out(id, f.you(now)),
      Out(id, _score().msg),
      Out(id, {
        't': 'kills',
        'list': kills.sublist(math.max(0, kills.length - maxLog)),
      }),
    ];
  }

  /// Milliseconds until the match ends because everyone else lost their
  /// connection, or null while there is somebody to play against.
  int? alone(int now) {
    if (over || startAt == 0) return null;
    final here = {
      for (final f in fighters.values)
        if (f.connected) f.team,
    };
    if (here.length > 1) return null;
    var last = 0;
    for (final f in fighters.values) {
      if (!f.connected && !here.contains(f.team)) {
        last = math.max(last, f.lostAt);
      }
    }
    return math.max(0, last + rules.connectionLost - now);
  }

  /// Ends the match when nobody is left to play against.
  List<Out> checkOpponents(int now) {
    if (over || startAt == 0) return const [];
    final teams = {
      for (final f in fighters.values)
        if (f.connected || now - f.lostAt <= rules.connectionLost) f.team,
    };
    return teams.length < 2 ? _finish('left') : const [];
  }

  Map<int, int> scores() {
    final s = <int, int>{};
    for (final f in fighters.values) {
      s[f.team] = (s[f.team] ?? 0) + f.kills;
    }
    return s;
  }

  Json _scoreMap() => {for (final e in scores().entries) '${e.key}': e.value};

  Out _score() => Out(null, {
    't': 'score',
    'teams': _scoreMap(),
    'players': [for (final f in fighters.values) f.result()],
  });

  List<Out> end(String why) => over ? const [] : _finish(why);

  List<Out> _finish(String why) {
    over = true;
    _grenades.clear();
    for (final f in fighters.values) {
      // Outfits and positions are deleted when the match ends.
      f
        ..outfit = null
        ..spot = null
        ..heading = null;
    }
    final s = scores();
    final top = s.values.fold(0, math.max);
    final winners = [
      for (final e in s.entries)
        if (e.value == top) e.key,
    ];
    return [
      Out(null, {
        't': 'end',
        'why': why,
        'teams': _scoreMap(),
        'winner': winners.length == 1 && top > 0 ? winners.first : null,
        'best': _best()?.id,
        'players': [for (final f in fighters.values) f.result()],
      }),
    ];
  }

  /// Most eliminations, then fewest deaths, then most damage.
  Fighter? _best() {
    if (fighters.isEmpty) return null;
    final all = fighters.values.toList()
      ..sort((a, b) {
        final kills = b.kills.compareTo(a.kills);
        if (kills != 0) return kills;
        final deaths = a.deaths.compareTo(b.deaths);
        return deaths != 0 ? deaths : b.dealt.compareTo(a.dealt);
      });
    final best = all.first;
    return best.kills == 0 && best.dealt == 0 ? null : best;
  }

  /// Checks the lobby's teams against the rules.
  static String? cannotStart(
    GameRules rules,
    GameMode mode,
    Map<String, int> teams,
  ) => Teams.problem(rules, mode, teams);
}
