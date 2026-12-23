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

  test('body shape separates the same clothes only when it differs a lot', () {
    final clothes = outfit(2, 3);
    String? who(List<double> other) => TargetResolver.resolve(
      Sighting(outfit: dressed(clothes, [.7, .45, 1.6])),
      [
        Candidate('same', outfit: dressed(clothes, [.72, .46, 1.65])),
        Candidate('other', outfit: dressed(clothes, other)),
      ],
    )?.id;
    expect(who([.78, .5, 1.75]), isNull);
    expect(who([1.4, 1.0, 2.8]), 'same');
    // Colours matter more than shape.
    final m = TargetResolver.resolve(
      Sighting(outfit: dressed(clothes, [.7, .45, 1.6])),
      [
        Candidate('clothes', outfit: dressed(clothes, [1.4, 1.0, 2.8])),
        Candidate('shape', outfit: dressed(outfit(7, 8), [.7, .45, 1.6])),
      ],
    );
    expect(m?.id, 'clothes');
  });

  test('a part hidden in some pictures is averaged over the others', () {
    final a = Outfit.average([
      dressed(outfit(2, 3), [.8, .4, 0]),
      dressed(outfit(2, 3), [.6, .4, 1.6]),
    ]);
    expect(a, hasLength(Outfit.length));
    expect(a[24] * Outfit.mostShape, closeTo(.7, 1e-9));
    expect(a[26] * Outfit.mostShape, closeTo(1.6, 1e-9));
    expect(Outfit.shapeLike(a, outfit(2, 3)), isNull);
  });

  test('hidden legs are ignored, not counted against', () {
    final top = [...outfit(2, 3).take(12), ...List.filled(15, 0.0)];
    expect(Outfit.similarity(top, outfit(2, 7)), 1);
  });
}
