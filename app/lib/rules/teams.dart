import 'game_rules.dart';

abstract final class Teams {
  /// How many teams to make for this many players.
  static int count(GameRules rules, GameMode mode, int players) {
    final m = rules.modes[mode]!;
    if (players == 0) return 0;
    final needed = (players / m.teamSize).ceil();
    return needed.clamp(players < 2 ? 1 : 2, m.maxTeams);
  }

  /// Spreads players over teams as evenly as possible, in joining order.
  static Map<String, int> assign(
    GameRules rules,
    GameMode mode,
    List<String> ids,
  ) {
    final teams = count(rules, mode, ids.length);
    return {for (var i = 0; i < ids.length; i++) ids[i]: i % teams};
  }

  static int capacity(GameRules rules, GameMode mode) {
    final m = rules.modes[mode]!;
    return (m.teamSize * m.maxTeams).clamp(0, rules.maxPlayers);
  }

  /// Why the match cannot start yet, or null when it can.
  static String? problem(GameRules rules, GameMode mode, Map<String, int> of) {
    final m = rules.modes[mode]!;
    if (of.length < m.minPlayers) {
      final missing = m.minPlayers - of.length;
      return 'Waiting for $missing more ${missing == 1 ? 'player' : 'players'}';
    }
    if (of.length > capacity(rules, mode)) return 'Too many players';
    final sizes = <int, int>{};
    for (final t in of.values) {
      sizes[t] = (sizes[t] ?? 0) + 1;
    }
    if (sizes.length < 2) return 'Everyone is on one team';
    if (sizes.keys.any((t) => t < 0 || t >= m.maxTeams)) {
      return 'Too many teams';
    }
    if (sizes.values.any((n) => n > m.teamSize)) {
      return 'A team has too many players';
    }
    return null;
  }
}
