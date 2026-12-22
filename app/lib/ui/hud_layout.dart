import '../rules/game_rules.dart';

/// One movable thing on the match screen. Sizes are for a 1280 by 590 screen,
/// and places are percentages, as in design/home-screen.html.
enum HudItem {
  map('Map', 8.52, 13.22, 162, 108),
  message('Hit message', 8.59, 27.46, 170, 34),
  score('Timer and score', 50, 7.12, 176, 34),
  camera('Front camera', 80.47, 7.29, 48, 44),
  record('Record', 85.62, 7.29, 40, 40),
  stepOut('Step out', 93.28, 7.29, 92, 34),
  face('Face box', 93.44, 20.85, 108, 82),
  body('Body and health', 7.42, 85.59, 144, 120),
  heal('Heal', 19.06, 87.8, 74, 62),
  gunInHand('Gun in hand', 41.88, 89.83, 156, 54),
  swap('Swap guns', 51.25, 88.81, 48, 48),
  gunOnShoulder('Gun on shoulder', 59.84, 89.49, 132, 50),
  grenade('Grenade', 76.56, 72.54, 84, 66),
  aim('Aim', 82.66, 67.8, 64, 64),
  reload('Reload', 81.25, 86.78, 64, 64),
  fire('Fire', 91.02, 81.02, 124, 124);

  const HudItem(this.label, this.x, this.y, this.width, this.height);
  final String label;
  final double x, y, width, height;

  static const designWidth = 1280.0, designHeight = 590.0;
}

class HudPlace {
  const HudPlace(this.x, this.y, {this.size = 100, this.transparency = 25});
  final double x, y;

  /// Percentages.
  final int size, transparency;

  HudPlace copy({double? x, double? y, int? size, int? transparency}) =>
      HudPlace(
        x ?? this.x,
        y ?? this.y,
        size: size ?? this.size,
        transparency: transparency ?? this.transparency,
      );

  List<num> toJson() => [x, y, size, transparency];
}

/// Where everything is on the match screen.
class HudLayout {
  HudLayout(this.places);

  factory HudLayout.fresh() => HudLayout({
    for (final i in HudItem.values)
      i: HudPlace(i.x, i.y, transparency: i == HudItem.fire ? 10 : 25),
  });

  factory HudLayout.fromJson(Object? json, GameRules rules) {
    final layout = HudLayout.fresh();
    if (json is! Map) return layout;
    for (final i in HudItem.values) {
      final v = json[i.name];
      if (v is! List || v.length != 4 || !v.every((n) => n is num)) continue;
      layout.set(
        rules,
        i,
        HudPlace(
          (v[0] as num).toDouble(),
          (v[1] as num).toDouble(),
          size: (v[2] as num).round(),
          transparency: (v[3] as num).round(),
        ),
      );
    }
    return layout;
  }

  final Map<HudItem, HudPlace> places;

  HudPlace operator [](HudItem i) => places[i]!;

  Map<String, Object> toJson() => {
    for (final e in places.entries) e.key.name: e.value.toJson(),
  };

  HudLayout copy() => HudLayout(Map.of(places));

  /// Step out must stay visible, so its limit is lower.
  static int maxTransparency(GameRules r, HudItem i) =>
      i == HudItem.stepOut ? r.stepOutMaxTransparency : r.maxTransparency;

  void set(GameRules r, HudItem i, HudPlace p) => places[i] = HudPlace(
    p.x.clamp(0, 100),
    p.y.clamp(0, 100),
    size: p.size.clamp(r.minButtonSize, r.maxButtonSize),
    transparency: p.transparency.clamp(0, maxTransparency(r, i)),
  );

  void useForAll(GameRules r, HudItem from) {
    final p = this[from];
    for (final i in HudItem.values) {
      set(r, i, this[i].copy(size: p.size, transparency: p.transparency));
    }
  }

  void mirror() {
    for (final i in HudItem.values) {
      places[i] = this[i].copy(x: 100 - this[i].x);
    }
  }

  /// The place on a screen of this size, always fully inside it.
  ({double left, double top, double width, double height}) box(
    HudItem i,
    double screenWidth,
    double screenHeight,
  ) {
    final a = screenWidth / HudItem.designWidth;
    final b = screenHeight / HudItem.designHeight;
    final unit = (a < b ? a : b) * this[i].size / 100;
    final w = i.width * unit, h = i.height * unit;
    const edge = 4.0;
    double inside(double centre, double size, double all) =>
        (centre - size / 2).clamp(edge, all - size - edge).toDouble();
    return (
      left: inside(this[i].x / 100 * screenWidth, w, screenWidth),
      top: inside(this[i].y / 100 * screenHeight, h, screenHeight),
      width: w,
      height: h,
    );
  }

  /// The first item that [i] touches, if any.
  HudItem? overlap(HudItem i, double w, double h) {
    final a = box(i, w, h);
    for (final o in HudItem.values) {
      if (o == i) continue;
      final b = box(o, w, h);
      final across =
          _min(a.left + a.width, b.left + b.width) - _max(a.left, b.left);
      final down =
          _min(a.top + a.height, b.top + b.height) - _max(a.top, b.top);
      if (across > 5 && down > 5) return o;
    }
    return null;
  }

  static double _min(double a, double b) => a < b ? a : b;
  static double _max(double a, double b) => a > b ? a : b;
}
