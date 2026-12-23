import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'match/match_engine.dart';
import 'net/typed_code.dart';
import 'rules/game_rules.dart';
import 'ui/hud_layout.dart';

enum Graphics { automatic, low, medium, high }

/// One line in Scores.
class PastMatch {
  const PastMatch({
    required this.when,
    required this.mode,
    required this.won,
    required this.kills,
    required this.deaths,
    required this.accuracy,
    required this.damage,
  });

  PastMatch.fromJson(Json j)
    : when = DateTime.fromMillisecondsSinceEpoch(j['when'] as int),
      mode = GameMode.values.byName(j['mode'] as String),
      won = j['won'] as bool?,
      kills = j['kills'] as int,
      deaths = j['deaths'] as int,
      accuracy = j['accuracy'] as int,
      damage = j['damage'] as int;

  final DateTime when;
  final GameMode mode;

  /// Null for a draw.
  final bool? won;
  final int kills, deaths, accuracy, damage;

  Json toJson() => {
    'when': when.millisecondsSinceEpoch,
    'mode': mode.name,
    'won': won,
    'kills': kills,
    'deaths': deaths,
    'accuracy': accuracy,
    'damage': damage,
  };
}

/// Everything saved on this phone, in one small file. It is never uploaded.
class Store extends ChangeNotifier {
  Store(this.rules, this._file) {
    layouts = [for (var i = 0; i < rules.layouts; i++) HudLayout.fresh()];
    settings = MatchSettings(
      mode: GameMode.squad,
      minutes: rules.recommendedMinutes,
      scoreLimit: rules.scoreLimitOn ? rules.scoreLimit : null,
    );
  }

  final GameRules rules;
  final File? _file;

  bool ready = false;
  String name = '';
  int colour = 0;
  List<Gun> kit = [Gun.rifle, Gun.smg];
  late MatchSettings settings;
  late List<HudLayout> layouts;
  int layout = 0;
  int volume = 80;
  Graphics graphics = Graphics.automatic;
  bool faceSharing = false;
  bool calm = false;
  bool blood = true;
  bool volumeFires = false;
  bool micInVideos = false;
  bool fullModel = false;
  bool leftHanded = false;
  int practiceBest = 0;
  List<PastMatch> matches = [];

  /// The secrets of matches hosted on this phone, so that no code comes again.
  /// They open nothing any more.
  final Set<int> _usedSecrets = {};

  /// A secret for one match, never used before on this phone.
  int newMatchSecret([int Function() pick = TypedCode.newSecret]) {
    var s = pick();
    while (_usedSecrets.contains(s)) {
      s = pick();
    }
    change(() => _usedSecrets.add(s));
    return s;
  }

  HudLayout get hud => layouts[layout];

  Future<void> load() async {
    try {
      final f = _file;
      if (f != null && await f.exists()) _read(await f.readAsString());
    } catch (_) {
      // A damaged file must not stop the game. It starts fresh instead.
    }
    notifyListeners();
  }

  void _read(String text) {
    final j = jsonDecode(text) as Json;
    ready = j['ready'] == true;
    name = j['name'] as String? ?? '';
    colour = (j['colour'] as int? ?? 0).clamp(0, 4);
    final guns = [
      for (final g in j['kit'] as List? ?? const [])
        ...Gun.values.where((v) => v.name == g),
    ];
    if (guns.toSet().length == 2) kit = guns;
    volume = (j['volume'] as int? ?? 80).clamp(0, 100);
    graphics = Graphics.values.firstWhere(
      (g) => g.name == j['graphics'],
      orElse: () => Graphics.automatic,
    );
    faceSharing = j['faceSharing'] == true;
    calm = j['calm'] == true;
    blood = j['blood'] != false;
    volumeFires = j['volumeFires'] == true;
    micInVideos = j['micInVideos'] == true;
    fullModel = j['fullModel'] == true;
    leftHanded = j['leftHanded'] == true;
    practiceBest = j['practiceBest'] as int? ?? 0;
    final saved = j['layouts'] as List? ?? const [];
    layouts = [
      for (var i = 0; i < rules.layouts; i++)
        HudLayout.fromJson(i < saved.length ? saved[i] : null, rules),
    ];
    layout = (j['layout'] as int? ?? 0).clamp(0, rules.layouts - 1);
    if (j['settings'] is Map) {
      settings = MatchSettings.fromJson(j['settings'] as Json);
    }
    _usedSecrets.addAll((j['usedCodes'] as List? ?? const []).cast<int>());
    matches = [
      for (final m in j['matches'] as List? ?? const [])
        PastMatch.fromJson(m as Json),
    ];
  }

  Json toJson() => {
    'ready': ready,
    'name': name,
    'colour': colour,
    'kit': [for (final g in kit) g.name],
    'volume': volume,
    'graphics': graphics.name,
    'faceSharing': faceSharing,
    'calm': calm,
    'blood': blood,
    'volumeFires': volumeFires,
    'micInVideos': micInVideos,
    'fullModel': fullModel,
    'leftHanded': leftHanded,
    'practiceBest': practiceBest,
    'layouts': [for (final l in layouts) l.toJson()],
    'layout': layout,
    'settings': settings.toJson(),
    'usedCodes': [..._usedSecrets],
    'matches': [for (final m in matches) m.toJson()],
  };

  Timer? _soon;

  /// Applies a change now, and saves it a moment later.
  void change(void Function() f) {
    f();
    notifyListeners();
    if (_file == null) return;
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 300), save);
  }

  Future<void> _saving = Future.value();

  /// Saves everything now. Two saves never run at once, because both write the
  /// same file beside the old one.
  Future<void> save() {
    _soon?.cancel();
    return _saving = _saving.catchError((_) {}).then((_) => _write());
  }

  Future<void> _write() async {
    final f = _file;
    if (f == null) return;
    // Written beside the old file first, so a crash cannot leave half a file.
    final next = File('${f.path}.new');
    await next.writeAsString(jsonEncode(toJson()), flush: true);
    await next.rename(f.path);
  }

  void addMatch(PastMatch m) =>
      change(() => matches = [m, ...matches.take(49)]);

  /// Swaps the two sides of every layout.
  void swapHands() {
    leftHanded = !leftHanded;
    for (final l in layouts) {
      l.mirror();
    }
  }

  /// Chooses a second gun by tapping: the newest choice goes in the hand.
  void pickGun(Gun g) =>
      change(() => kit = kit.contains(g) ? kit.reversed.toList() : [g, kit[0]]);
}
