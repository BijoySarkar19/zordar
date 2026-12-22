import 'dart:math' as math;

/// Metres from the shared starting point: x is east, y is north.
class Spot {
  const Spot(this.x, this.y, {this.accuracy = 0});
  final double x, y;

  /// How far wrong this may be, in metres.
  final double accuracy;

  double distanceTo(Spot o) =>
      math.sqrt(math.pow(o.x - x, 2) + math.pow(o.y - y, 2));

  /// Compass direction to [o] in degrees: 0 is north, 90 is east.
  double bearingTo(Spot o) => wrap360(deg(math.atan2(o.x - x, o.y - y)));

  Spot moved(double bearing, double distance, {double? accuracy}) => Spot(
    x + math.sin(rad(bearing)) * distance,
    y + math.cos(rad(bearing)) * distance,
    accuracy: accuracy ?? this.accuracy,
  );
}

double rad(double degrees) => degrees * math.pi / 180;
double deg(double radians) => radians * 180 / math.pi;
double wrap360(double a) => (a % 360 + 360) % 360;

/// The smallest turn from [a] to [b], from -180 to 180 degrees.
double turn(double a, double b) {
  final d = wrap360(b - a);
  return d > 180 ? d - 360 : d;
}

/// How far away a grenade lands, from the phone's tilt. [pitch] is degrees
/// below the horizon. Phones are assumed to be held at 1.4 metres (to test).
double throwDistance(double pitch, {double holdingHeight = 1.4}) {
  if (pitch < 8) return 10;
  final d = holdingHeight / math.tan(rad(math.min(pitch, 89.9)));
  return d.clamp(0, 10).toDouble();
}
