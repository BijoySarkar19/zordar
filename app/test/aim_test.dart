import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/position/tracker.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/vision/aim.dart';

/// Someone standing up, with shoulders to hips [size] of the picture high.
Person standing(double x, double top, double size, {double score = .9}) {
  final joints = <(double, double)>[
    (0, -.45), (-.05, -.5), (.05, -.5), (-.12, -.45), (.12, -.45), // Face
    (-.35, 0), (.35, 0), (-.5, .5), (.5, .5), (-.55, 1), (.55, 1), // Arms
    (-.2, 1), (.2, 1), (-.22, 1.8), (.22, 1.8), (-.22, 2.6), (.22, 2.6), // Legs
  ];
  return Person([
    for (final (dx, dy) in joints) ...[
      x + dx * size * 3 / 4,
      top + dy * size,
      score,
    ],
  ], const []);
}

void main() {
  const aim = Aim();
  BodyPart? hit(Person p, {double? yaw, double? pitch}) => aim
      .at(
        Frame(people: [p], yaw: 0, pitch: 0),
        yaw: yaw,
        pitch: pitch,
      )
      ?.part;

  test('finds the head, body, arms and legs', () {
    expect(hit(standing(.5, .5 + .2 * .45, .2)), BodyPart.head);
    expect(hit(standing(.5, .4, .2)), BodyPart.body);
    expect(hit(standing(.5 + .5 * .2 * .75, .4, .2)), BodyPart.leftArm);
    expect(hit(standing(.5 - .5 * .2 * .75, .4, .2)), BodyPart.rightArm);
    expect(hit(standing(.5 + .22 * .2 * .75, .5 - .36, .2)), BodyPart.leftLeg);
  });

  test('beside a person is a miss', () {
    expect(hit(standing(.8, .4, .2)), isNull);
    expect(aim.at(const Frame(people: [])), isNull);
  });

  test('joints the detector is unsure of are not used', () {
    expect(hit(standing(.5, .4, .2, score: .1)), isNull);
  });

  test('turning after the picture was taken moves the crosshair', () {
    final right = standing(.7, .4, .2);
    expect(hit(right, yaw: 0, pitch: 0), isNull);
    expect(hit(right, yaw: 14.5, pitch: 0), BodyPart.body);
    expect(hit(right, yaw: 345, pitch: 0), isNull);
    final (_, y) = aim.crosshair(
      const Frame(people: [], yaw: 0, pitch: 0),
      0,
      10,
    );
    expect(y, lessThan(.5));
  });

  test('the nearer of two people is hit', () {
    final near = standing(.5, .4, .3), far = standing(.5, .45, .1);
    final f = Frame(people: [far, near]);
    expect(aim.at(f)!.person, near);
  });

  test('distance comes from how tall someone looks', () {
    // Half a metre, at 5 metres, in a picture that is 52 degrees high.
    final p = standing(.5, .4, .1025);
    expect(aim.distanceTo(p, 4 / 3), closeTo(5, .05));
  });

  group('position', () {
    /// Walks at two steps a second, with sensor readings 50 times a second.
    void walk(Tracker t, int steps, {int from = 0}) {
      for (var ms = 0; ms < steps * 500; ms += 20) {
        t.moved(from + ms, ms % 500 < 200 ? 6 : .3);
      }
    }

    test('steps go where the phone faces', () {
      final t = Tracker(outdoors: false)..heading = 90;
      walk(t, 10);
      expect(t.steps, 10);
      expect(t.spot.x, closeTo(6, .01));
      expect(t.spot.y, closeTo(0, .01));
    });

    test('becomes less certain with distance, up to a limit', () {
      final t = Tracker(outdoors: false);
      final before = t.spot.accuracy;
      walk(t, 20);
      expect(t.spot.accuracy, greaterThan(before));
      walk(t, 400, from: 100000);
      expect(t.spot.accuracy, 12);
      t.backAtStart();
      expect(t.spot.accuracy, before);
    });

    test('small shakes are not steps', () {
      final t = Tracker(outdoors: false);
      for (var ms = 0; ms < 5000; ms += 20) {
        t.moved(ms, ms % 100 < 40 ? 1.5 : .2);
      }
      expect(t.steps, 0);
    });
  });
}
