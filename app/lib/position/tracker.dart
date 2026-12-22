import '../rules/geometry.dart';

/// Counts steps from how hard the phone moves. A step is a clear push followed
/// by a calmer moment.
class StepCounter {
  static const _push = 2.2, _calm = 1.1;
  static const _quickest = 330;

  double _smooth = 0;
  bool _up = false;
  int _last = -10000;

  /// Returns true when [force], in m/s² without gravity, completes a step.
  bool add(int ms, double force) {
    _smooth = _smooth * .8 + force * .2;
    if (!_up && _smooth > _push && ms - _last >= _quickest) {
      _up = true;
      _last = ms;
      return true;
    }
    if (_smooth < _calm) _up = false;
    return false;
  }
}

/// Where this player is. Outdoors it uses GPS. Indoors it begins at the shared
/// starting point and adds steps in the direction the phone faces, so it slowly
/// becomes less certain.
class Tracker {
  Tracker({required this.outdoors});
  final bool outdoors;

  static const stepLength = .6;
  static const _startAccuracy = .8;
  static const _errorPerMetre = .12;
  static const _maxAccuracy = 12.0;

  final _steps = StepCounter();
  double _x = 0, _y = 0, _walked = 0;
  ({double lat, double lon, double accuracy})? gps;
  double heading = 0;
  int steps = 0;

  void moved(int ms, double force) {
    if (!_steps.add(ms, force)) return;
    steps++;
    final next = Spot(_x, _y).moved(heading, stepLength);
    _x = next.x;
    _y = next.y;
    _walked += stepLength;
  }

  void fix(double lat, double lon, double accuracy) =>
      gps = (lat: lat, lon: lon, accuracy: accuracy);

  Spot get spot => Spot(
    _x,
    _y,
    accuracy: (_startAccuracy + _walked * _errorPerMetre).clamp(
      0,
      _maxAccuracy,
    ),
  );

  /// Standing at the starting point again: the error so far is forgotten.
  void backAtStart() {
    _x = _y = _walked = 0;
  }
}
