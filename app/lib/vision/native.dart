import 'package:flutter/services.dart';

import 'aim.dart';

class PhoneInfo {
  const PhoneInfo({
    this.folder = '',
    this.memory = 4096,
    this.cores = 8,
    this.model = '',
    this.system = '',
    this.calm = false,
    this.recording = false,
    this.volumeButton = true,
    this.models = const ['lite'],
  });
  final String folder, model, system;

  /// In megabytes.
  final int memory;
  final int cores;

  /// The phone asks for less movement.
  final bool calm;
  final bool recording;

  /// Whether a volume button may fire. Apple does not allow it.
  final bool volumeButton;
  final List<String> models;
}

class PhoneStats {
  const PhoneStats({
    this.memory = 0,
    this.free = 0,
    this.heat,
    this.hot = false,
  });
  final int memory, free;

  /// Battery temperature in degrees Celsius. iPhones do not share theirs.
  final double? heat;

  /// Warm enough to ask the player to rest the phone.
  final bool hot;

  String get heatText =>
      heat == null ? 'not shared' : '${heat!.toStringAsFixed(1)} °C';
}

class CameraFacts {
  const CameraFacts({
    this.across = 66,
    this.down = 52,
    this.both = false,
    this.front = false,
    this.record = false,
  });

  /// How many degrees the camera sees.
  final double across, down;

  /// Whether this phone can run both cameras at once.
  final bool both;
  final bool front, record;
}

enum BackCamera { pose, qr, none }

/// [scan] shows the front camera instead of the back one and looks for people
/// in it, for a player who scans themselves.
enum FrontCamera { off, both, only, scan }

class CameraPlan {
  const CameraPlan({
    this.back = BackCamera.pose,
    this.front = FrontCamera.off,
    this.record = false,
    this.hd = true,
    this.model = 'lite',
    this.far = false,
    this.width = 480,
    this.people = 4,
    this.gap = 70,
  });
  final BackCamera back;
  final FrontCamera front;
  final bool record, hd;

  /// "auto" starts with the small model and moves up if the phone is fast.
  final String model;

  /// Looks at the middle of the picture a second time, for people far away.
  final bool far;
  final int width, people, gap;

  Map<String, Object> toMap() => {
    'back': back.name,
    'front': front.name,
    'record': record,
    'hd': hd,
    'model': model,
    'far': far,
    'width': width,
    'people': people,
    'gap': gap,
  };
}

sealed class PhoneEvent {
  const PhoneEvent();
}

/// Everyone the camera sees.
class PeopleSeen extends PhoneEvent {
  const PeopleSeen(
    this.frame, {
    this.took = 0,
    this.age = 0,
    this.light = 1,
    this.model,
  });
  final Frame frame;

  /// Milliseconds spent detecting, and since the picture was taken.
  final int took, age;

  /// How bright the room looks, from 0 to 1.
  final double light;
  final String? model;
}

/// This phone cannot look for people. Only a new build of the app can fix it.
class CameraBroke extends PhoneEvent {
  const CameraBroke();
  static const text =
      'This phone could not start finding people. Please report it on GitHub.';
}

/// The phone agreed to film with both cameras, and then could not do it.
class BothFailed extends PhoneEvent {
  const BothFailed();
}

class CodeSeen extends PhoneEvent {
  const CodeSeen(this.text);
  final String text;
}

class FaceSeen extends PhoneEvent {
  const FaceSeen(this.jpeg);
  final Uint8List jpeg;
}

/// Where the back camera points, in degrees. [yaw] is smooth but has no north;
/// [heading] is the compass.
class AimMoved extends PhoneEvent {
  const AimMoved(this.yaw, this.pitch, this.heading);
  final double yaw, pitch, heading;
}

class PhoneMoved extends PhoneEvent {
  const PhoneMoved(this.ms, this.force);
  final int ms;
  final double force;
}

class GpsFix extends PhoneEvent {
  const GpsFix(this.lat, this.lon, this.accuracy);
  final double lat, lon, accuracy;
}

class VolumePressed extends PhoneEvent {
  const VolumePressed();
}

/// Another app or a call came to the front.
class AppPaused extends PhoneEvent {
  const AppPaused();
}

class VideoChanged extends PhoneEvent {
  const VideoChanged(this.state, {this.why});

  /// "saving", "saved" or "failed".
  final String state;
  final String? why;
}

class SavedVideo {
  const SavedVideo(this.uri, this.date, this.seconds, this.bytes);
  final String uri;
  final DateTime date;
  final int seconds, bytes;
}

/// Everything the game asks of the phone. Tests use this class as it is: it
/// has no camera and does nothing.
class Phone {
  Stream<PhoneEvent> get events => const Stream.empty();
  Future<PhoneInfo> info() async => const PhoneInfo();
  Future<PhoneStats> stats() async => const PhoneStats();

  /// Returns "granted", "denied" or "blocked".
  Future<String> permission(String name) async => 'granted';
  Future<void> openSettings() async {}
  Future<CameraFacts> camera(CameraPlan plan) async => const CameraFacts();
  Future<void> cameraStop() async {}

  /// Returns the zoom the phone really used.
  Future<double> zoom(double times) async => times;
  Future<void> sensors({required bool on, bool gps = false}) async {}
  Future<void> sound(String id, double volume, double rate) async {}
  Future<void> vibrate(int ms) async {}
  Future<void> network(bool on) async {}
  Future<void> volumeFires(bool on) async {}
  Future<void> awake(bool on) async {}
  Future<void> recordStart({required bool mic}) async {}
  Future<void> recordStop() async {}
  Future<void> overlay(Uint8List rgba, int width, int height) async {}
  Future<List<SavedVideo>> videos() async => const [];
  Future<void> openVideo(String uri) async {}
}

class NativePhone extends Phone {
  static const _calls = MethodChannel('zordar/native');
  static const _stream = EventChannel('zordar/events');

  @override
  late final Stream<PhoneEvent> events = _stream
      .receiveBroadcastStream()
      .map((e) => _event(e as Map))
      .where((e) => e != null)
      .cast<PhoneEvent>();

  static double _d(Object? v) => (v! as num).toDouble();

  static PhoneEvent? _event(Map<Object?, Object?> e) => switch (e['t']) {
    'people' => PeopleSeen(
      Frame(
        people: [
          for (final p in e['people']! as List)
            if (((p as Map)['points'] as List).cast<double>() case final points)
              Person(points, [
                ...(p['outfit'] as List).cast<double>(),
                ...bodyShape(points, _d(e['aspect'])),
              ]),
        ],
        yaw: (e['yaw'] as num?)?.toDouble(),
        pitch: (e['pitch'] as num?)?.toDouble(),
        aspect: _d(e['aspect']),
      ),
      took: e['took']! as int,
      age: e['age']! as int,
      light: _d(e['light']),
      model: e['model'] as String?,
    ),
    'broken' => const CameraBroke(),
    'bothFailed' => const BothFailed(),
    'code' => CodeSeen(e['text']! as String),
    'face' => FaceSeen(e['jpeg']! as Uint8List),
    'aim' => AimMoved(_d(e['yaw']), _d(e['pitch']), _d(e['heading'])),
    'move' => PhoneMoved(e['ms']! as int, _d(e['a'])),
    'gps' => GpsFix(_d(e['lat']), _d(e['lon']), _d(e['acc'])),
    'volume' => const VolumePressed(),
    'paused' => const AppPaused(),
    'recorded' => VideoChanged(e['state']! as String, why: e['why'] as String?),
    _ => null,
  };

  Future<Map<Object?, Object?>> _map(String method, [Object? args]) async =>
      await _calls.invokeMethod<Map<Object?, Object?>>(method, args) ??
      const {};

  Future<void> _do(String method, [Object? args]) =>
      _calls.invokeMethod<void>(method, args);

  @override
  Future<PhoneInfo> info() async {
    final m = await _map('info');
    return PhoneInfo(
      folder: m['folder']! as String,
      memory: m['memory']! as int,
      cores: m['cores']! as int,
      model: m['model']! as String,
      system: m['system']! as String,
      calm: m['calm']! as bool,
      recording: m['recording']! as bool,
      volumeButton: m['volumeButton'] as bool? ?? true,
      models: (m['models']! as List).cast<String>(),
    );
  }

  @override
  Future<PhoneStats> stats() async {
    final m = await _map('stats');
    final heat = (m['heat'] as num?)?.toDouble();
    return PhoneStats(
      memory: (m['memory']! as num).toInt(),
      free: (m['free']! as num).toInt(),
      heat: heat,
      hot: m['hot'] as bool? ?? (heat ?? 0) >= 44,
    );
  }

  @override
  Future<String> permission(String name) async =>
      await _calls.invokeMethod<String>('permission', name) ?? 'denied';
  @override
  Future<void> openSettings() => _do('openSettings');

  @override
  Future<CameraFacts> camera(CameraPlan plan) async {
    final m = await _map('camera', plan.toMap());
    return CameraFacts(
      across: (m['across'] as num?)?.toDouble() ?? 66,
      down: (m['down'] as num?)?.toDouble() ?? 52,
      both: m['both'] == true,
      front: m['front'] == true,
      record: m['record'] == true,
    );
  }

  @override
  Future<double> zoom(double times) async =>
      await _calls.invokeMethod<double>('zoom', times) ?? 1;
  @override
  Future<void> cameraStop() => _do('cameraStop');
  @override
  Future<void> sensors({required bool on, bool gps = false}) =>
      _do('sensors', {'on': on, 'gps': gps});
  @override
  Future<void> sound(String id, double volume, double rate) =>
      _do('sound', {'id': id, 'volume': volume, 'rate': rate});
  @override
  Future<void> vibrate(int ms) => _do('vibrate', ms);
  @override
  Future<void> network(bool on) => _do('network', on);
  @override
  Future<void> volumeFires(bool on) => _do('volumeFires', on);
  @override
  Future<void> awake(bool on) => _do('awake', on);
  @override
  Future<void> recordStart({required bool mic}) =>
      _do('recordStart', {'mic': mic});
  @override
  Future<void> recordStop() => _do('recordStop');
  @override
  Future<void> overlay(Uint8List rgba, int width, int height) =>
      _do('overlay', {'rgba': rgba, 'width': width, 'height': height});

  @override
  Future<List<SavedVideo>> videos() async {
    final all = await _calls.invokeMethod<List<Object?>>('videos') ?? const [];
    return [
      for (final v in all.cast<Map<Object?, Object?>>())
        SavedVideo(
          v['uri']! as String,
          DateTime.fromMillisecondsSinceEpoch(v['date']! as int),
          (v['length']! as num).toInt(),
          (v['size']! as num).toInt(),
        ),
    ];
  }

  @override
  Future<void> openVideo(String uri) => _do('openVideo', uri);
}
