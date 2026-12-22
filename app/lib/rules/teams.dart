import 'dart:math';

import 'game_rules.dart';

abstract final class Teams {
  /// How many teams to make for this many players.
  static int count(GameRules rules, GameMode mode, int players) {
    final m = rules.modes[mode]!;
    if (players == 0) return 0;
    final needed = (players / m.teamSize).ceil();
    return needed.clamp(players < 2 ? 1 : 2, m.maxTeams);
  }

  /// Spreads players over teams as evenly as possible, in random order.
  static Map<String, int> assign(
    GameRules rules,
    GameMode mode,
    List<String> ids, [
    Random? random,
  ]) {
    final teams = count(rules, mode, ids.length);
    final order = List.of(ids)..shuffle(random);
    return {for (var i = 0; i < order.length; i++) order[i]: i % teams};
  }

  /// The team for one more player when the others must stay where they are.
  /// [taken] has the team of each player already in.
  static int place(
    GameRules rules,
    GameMode mode,
    Iterable<int> taken, [
    Random? random,
  ]) {
    final m = rules.modes[mode]!;
    final sizes = List.filled(m.maxTeams, 0);
    for (final t in taken) {
      sizes[t]++;
    }
    final used = sizes.where((n) => n > 0).length;
    final empty = sizes.indexOf(0);
    final open = [
      for (var t = 0; t < sizes.length; t++)
        if (sizes[t] > 0 && sizes[t] < m.teamSize) t,
    ];
    if (empty >= 0 &&
        (open.isEmpty || used < count(rules, mode, taken.length + 1))) {
      return empty;
    }
    final least = open.map((t) => sizes[t]).reduce(min);
    final best = open.where((t) => sizes[t] == least).toList();
    return best[(random ?? Random()).nextInt(best.length)];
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
