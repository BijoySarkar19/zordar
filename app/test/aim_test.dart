import 'package:flutter_test/flutter_test.dart';
import 'package:zordar/position/tracker.dart';
import 'package:zordar/rules/game_rules.dart';
import 'package:zordar/vision/aim.dart';
import 'package:zordar/vision/follower.dart';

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

  test('every part is where it is on a real body', () {
    // Shares of the trunk's length: across from the middle, down from the
    // shoulders. The body stands with arms a little away from the sides.
    const size = .3;
    BodyPart? at(double across, double down) =>
        hit(standing(.5 - across * size * .75, .5 - down * size, size));
    expect(at(0, -.45), BodyPart.head);
    expect(at(.15, -.6), BodyPart.head);
    expect(at(0, -.12), BodyPart.body, reason: 'neck');
    expect(at(0, .3), BodyPart.body, reason: 'chest');
    expect(at(.28, .15), BodyPart.body, reason: 'side of the chest');
    expect(at(0, .95), BodyPart.body, reason: 'belly');
    expect(at(-.52, .7), BodyPart.leftArm);
    expect(at(.55, 1.1), BodyPart.rightArm, reason: 'hand');
    expect(at(-.22, 2.2), BodyPart.leftLeg);
    expect(at(.22, 1.5), BodyPart.rightLeg);
    expect(at(0, -1.2), isNull, reason: 'above the head');
    expect(at(1.1, .5), isNull, reason: 'beside the arm');
  });

  test('a forearm in front of the chest is an arm', () {
    final p = standing(.5, .4, .2);
    final points = [...p.points];
    points[Joint.leftWrist * 3] = .5;
    points[Joint.leftWrist * 3 + 1] = .5;
    expect(hit(Person(points, const [])), BodyPart.leftArm);
    points[Joint.leftWrist * 3 + 2] = .4;
    expect(hit(Person(points, const [])), BodyPart.body, reason: 'unsure');
  });

  test('bending over does not make somebody far away or thin', () {
    final p = standing(.5, .4, .2);
    final points = [...p.points];
    for (final hip in [Joint.leftHip, Joint.rightHip]) {
      points[hip * 3 + 1] = .44;
    }
    final bent = aim.distanceTo(Person(points, const []), 4 / 3)!;
    expect(bent, lessThan(aim.distanceTo(p, 4 / 3)! * 1.3));
  });

  test('a shot just beside a body counts, further away does not', () {
    // The edge of the head, .28 of the size from its middle.
    Person beside(double by) =>
        standing(.5 + (.28 + by) * .2 * .75, .5 + .45 * .2, .2);
    expect(hit(beside(.05)), BodyPart.head);
    expect(hit(beside(.2)), isNull);
    final f = Frame(people: [beside(.2)]);
    expect(aim.offBy(f), closeTo(.2 * .2 * 52, .1));
  });

  group('following', () {
    Frame frame(List<Person> people, {double yaw = 0}) =>
        Frame(people: people, yaw: yaw, pitch: 0);

    test('somebody walking is hit where they are, not where they were', () {
      final f = Follower();
      // A fast walk across the picture, one picture every 100 ms.
      for (var i = 0; i < 6; i++) {
        f.add(frame([standing(.2 + i * .03, .4, .1)]), i * 100, aim);
      }
      // 100 ms after the last picture they are at .38.
      final now = f.now(600)!.people.single;
      expect(now.points[0], closeTo(.38, .006));
    });

    test('turning the phone is not mistaken for walking', () {
      final f = Follower();
      for (var i = 0; i < 5; i++) {
        final yaw = i * 2.0;
        // Somebody standing still moves left as the phone turns right.
        final (x, _) = aim.crosshair(frame(const []), -yaw, 0);
        f.add(frame([standing(x, .4, .15)], yaw: yaw), i * 100, aim);
      }
      final (last, _) = aim.crosshair(frame(const []), -8, 0);
      expect(f.now(500)!.people.single.points[0], closeTo(last, .01));
    });

    test('one missed picture does not lose anybody, a longer time does', () {
      final f = Follower()
        ..add(frame([standing(.5, .4, .2)]), 0, aim)
        ..add(frame(const []), 100, aim);
      expect(aim.at(f.now(150)!)?.part, BodyPart.body);
      f.add(frame(const []), 400, aim);
      expect(f.now(410)!.people, isEmpty);
    });

    test('an old picture is not used', () {
      final f = Follower()..add(frame([standing(.5, .4, .2)]), 0, aim);
      expect(f.now(501), isNull);
    });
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
