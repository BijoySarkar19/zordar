import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/match/target_resolver.dart';
import 'package:zordar/rules/geometry.dart';

import 'helpers.dart';

void main() {
  test('picks the player whose clothes match', () {
    final m = TargetResolver.resolve(Sighting(outfit: outfit(2, 3)), [
      Candidate('red', outfit: outfit(0, 3)),
      Candidate('blue', outfit: outfit(2, 3)),
    ]);
    expect(m?.id, 'blue');
  });

  test('similar clothes with no other clue are a miss', () {
    final m = TargetResolver.resolve(Sighting(outfit: outfit(2, 3)), [
      Candidate('one', outfit: outfit(2, 3)),
      Candidate('two', outfit: outfit(2, 3)),
    ]);
    expect(m, isNull);
  });

  test('direction settles it between similar clothes', () {
    final m = TargetResolver.resolve(
      Sighting(
        outfit: outfit(2, 3),
        from: const Spot(0, 0, accuracy: 1),
        bearing: 0,
      ),
      [
        Candidate(
          'ahead',
          outfit: outfit(2, 3),
          spot: const Spot(0, 10, accuracy: 1),
        ),
        Candidate(
          'behind',
          outfit: outfit(2, 3),
          spot: const Spot(0, -10, accuracy: 1),
        ),
      ],
    );
    expect(m?.id, 'ahead');
  });

  test('a stranger in different clothes is not the only opponent', () {
    final only = [Candidate('foe', outfit: outfit(2, 3))];
    expect(
      TargetResolver.resolve(Sighting(outfit: outfit(8, 9)), only),
      isNull,
    );
    expect(
      TargetResolver.resolve(Sighting(outfit: outfit(2, 3)), only)?.id,
      'foe',
    );
  });

  test('hidden legs are ignored, not counted against', () {
    final top = [...outfit(2, 3).take(12), ...List.filled(12, 0.0)];
    expect(Outfit.similarity(top, outfit(2, 7)), 1);
  });
}
