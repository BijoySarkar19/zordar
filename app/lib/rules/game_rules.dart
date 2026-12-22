import 'dart:convert';
import 'dart:math' as math;

enum Gun {
  rifle('Rifle'),
  smg('SMG'),
  shotgun('Shotgun'),
  sniper('Sniper');

  const Gun(this.label);
  final String label;
}

enum HitArea { head, body, limb }

/// The parts marked separately on the body image.
enum BodyPart {
  head(HitArea.head, 'head'),
  body(HitArea.body, 'body'),
  leftArm(HitArea.limb, 'left arm'),
  rightArm(HitArea.limb, 'right arm'),
  leftLeg(HitArea.limb, 'left leg'),
  rightLeg(HitArea.limb, 'right leg');

  const BodyPart(this.area, this.label);
  final HitArea area;
  final String label;
}

enum GameMode {
  solo('Solo', '2 to 12'),
  duo('Duo', 'Teams of 2'),
  squad('Squad', 'Teams of 4');

  const GameMode(this.label, this.note);
  final String label;
  final String note;
}

enum Arena {
  room('One room'),
  house('Whole house'),
  outdoors('Outdoors');

  const Arena(this.label);
  final String label;
}

class ModeRules {
  ModeRules.fromJson(Map<String, dynamic> j)
    : teamSize = j['teamSize'] as int,
      minPlayers = j['minPlayers'] as int,
      maxTeams = j['maxTeams'] as int;
  final int teamSize;
  final int minPlayers;
  final int maxTeams;
}

/// Every number in the rules, loaded from game_rules.json. Never retype one.
class GameRules {
  GameRules.fromJson(this.json)
    : minPlayers = json['players']['min'] as int,
      maxPlayers = json['players']['max'] as int,
      modes = {
        for (final m in GameMode.values)
          m: ModeRules.fromJson(json['modes'][m.name] as Map<String, dynamic>),
      },
      matchMinutes = (json['matchMinutes']['options'] as List).cast<int>(),
      recommendedMinutes = json['matchMinutes']['recommended'] as int,
      scoreLimitOn = json['scoreLimit']['enabledAtFirst'] as bool,
      scoreLimit = json['scoreLimit']['default'] as int,
      health = json['health'] as int,
      respawnWait = _seconds(json['respawn']['waitSeconds']),
      protection = _seconds(json['respawn']['protectionSeconds']),
      connectionLost = _seconds(json['connectionLost']['endSeconds']),
      damage = {
        for (final g in Gun.values)
          g: {
            for (final a in HitArea.values)
              a: json['damage'][g.name][a.name] as int,
          },
      },
      startGrenades = json['loadout']['grenades'] as int,
      startHeals = json['loadout']['heals'] as int,
      maxGrenades = json['carryLimit']['grenades'] as int,
      maxHeals = json['carryLimit']['heals'] as int,
      grenadeCountdown = _seconds(json['grenade']['countdownSeconds']),
      innerRadius = (json['grenade']['innerRadiusMetres'] as num).toDouble(),
      innerDamage = json['grenade']['innerDamage'] as int,
      outerRadius = (json['grenade']['outerRadiusMetres'] as num).toDouble(),
      outerDamage = json['grenade']['outerDamage'] as int,
      grenadeHurtsThrower = json['grenade']['hurtsThrower'] as bool,
      grenadeHurtsTeammates = json['grenade']['hurtsTeammates'] as bool,
      healAmount = json['heal']['amount'] as int,
      healTime = _seconds(json['heal']['seconds']),
      canShootWhileHealing = json['heal']['canShoot'] as bool,
      hitCancelsHeal = json['heal']['hitCancels'] as bool,
      layouts = json['layouts'] as int,
      minButtonSize = json['buttonEditor']['sizePercent'][0] as int,
      maxButtonSize = json['buttonEditor']['sizePercent'][1] as int,
      maxTransparency = json['buttonEditor']['maxTransparencyPercent'] as int,
      stepOutMaxTransparency =
          json['buttonEditor']['stepOutMaxTransparencyPercent'] as int,
      practiceSeconds = json['practiceSeconds'] as int;

  factory GameRules.parse(String text) =>
      GameRules.fromJson(jsonDecode(text) as Map<String, dynamic>);

  final Map<String, dynamic> json;
  final int minPlayers, maxPlayers;
  final Map<GameMode, ModeRules> modes;
  final List<int> matchMinutes;
  final int recommendedMinutes;
  final bool scoreLimitOn;
  final int scoreLimit;
  final int health;

  /// Times are in milliseconds.
  final int respawnWait, protection, grenadeCountdown, healTime;

  /// How long the match waits for a lost connection before it ends, or before
  /// a player's place is given up.
  final int connectionLost;
  final Map<Gun, Map<HitArea, int>> damage;
  final int startGrenades, startHeals, maxGrenades, maxHeals;
  final double innerRadius, outerRadius;
  final int innerDamage, outerDamage;
  final bool grenadeHurtsThrower, grenadeHurtsTeammates;
  final int healAmount;
  final bool canShootWhileHealing, hitCancelsHeal;
  final int layouts;
  final int minButtonSize, maxButtonSize;
  final int maxTransparency, stepOutMaxTransparency;
  final int practiceSeconds;

  int damageFor(Gun gun, HitArea area) => damage[gun]![area]!;

  int healed(int current) => math.min(health, current + healAmount);

  /// [uncertainty] is how far wrong the positions may be, in metres. When it
  /// is too large to tell the inner ring from the outer one, the lower damage
  /// is used.
  int blastDamage(double distance, {double uncertainty = 0}) {
    if (distance > outerRadius) return 0;
    if (distance <= innerRadius && uncertainty <= innerRadius) {
      return innerDamage;
    }
    return outerDamage;
  }

  static int _seconds(Object? s) => ((s! as num) * 1000).round();
}
