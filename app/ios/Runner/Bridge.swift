import AVFoundation
import AudioToolbox
import CoreLocation
import Flutter
import UIKit

/// Everything the Dart code can ask this phone to do. Matches
/// lib/vision/native.dart and the Android version of this class.
final class Bridge: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  private let calls: FlutterMethodChannel
  private let stream: FlutterEventChannel
  private var sink: FlutterEventSink?
  private let sensors = SensorHub()
  private let sounds = SoundBox()
  private let camera: CameraEngine
  private let asker = CLLocationManager()
  private var waiting: FlutterResult?

  init(screen: FlutterViewController, window: UIWindow?) {
    calls = FlutterMethodChannel(name: "zordar/native", binaryMessenger: screen.binaryMessenger)
    stream = FlutterEventChannel(name: "zordar/events", binaryMessenger: screen.binaryMessenger)
    camera = CameraEngine(sensors: sensors)
    super.init()

    // The camera picture sits behind the game, which is see-through only where
    // a screen leaves its background empty.
    screen.isViewOpaque = false
    screen.view.backgroundColor = .clear
    let preview = camera.preview
    preview.frame = window?.bounds ?? UIScreen.main.bounds
    preview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    window?.backgroundColor = .black
    window?.insertSubview(preview, at: 0)

    let emit: ([String: Any?]) -> Void = { [weak self] event in
      DispatchQueue.main.async { self?.sink?(event) }
    }
    sensors.emit = emit
    camera.emit = emit
    asker.delegate = self
    stream.setStreamHandler(self)
    calls.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    sink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  func paused() {
    sensors.stop()
    sink?(["t": "paused"])
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "info": result(info())
    case "stats": result(stats())
    case "permission": ask(call.arguments as? String ?? "", result)
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
      result(nil)
    case "camera":
      camera.configure(CameraPlan(args)) { facts in
        DispatchQueue.main.async {
          result(facts ?? FlutterError(code: "camera", message: "The camera did not start", details: nil))
        }
      }
    case "cameraStop":
      camera.stop()
      result(nil)
    case "zoom": result(camera.zoom((call.arguments as? NSNumber)?.doubleValue ?? 1))
    case "sensors":
      if args["on"] as? Bool == true { sensors.start(gps: args["gps"] as? Bool == true) } else { sensors.stop() }
      result(nil)
    case "sound":
      sounds.play(
        args["id"] as? String ?? "",
        volume: (args["volume"] as? NSNumber)?.floatValue ?? 1,
        rate: (args["rate"] as? NSNumber)?.floatValue ?? 1)
      result(nil)
    case "vibrate":
      vibrate((call.arguments as? NSNumber)?.intValue ?? 0)
      result(nil)
    case "awake":
      UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool == true
      result(nil)
    // iPhones keep local traffic on Wi-Fi, do not let games use the volume
    // buttons, and cannot record yet.
    case "network", "volumeFires", "overlay", "recordStop", "openVideo": result(nil)
    case "videos": result([Any]())
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func info() -> [String: Any] {
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return [
      "folder": folder.path,
      "memory": Int(ProcessInfo.processInfo.physicalMemory / 1_048_576),
      "cores": ProcessInfo.processInfo.activeProcessorCount,
      "model": UIDevice.current.model,
      "system": "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
      "calm": UIAccessibility.isReduceMotionEnabled,
      "recording": false,
      "volumeButton": false,
      "models": ["Apple Vision"],
    ]
  }

  private func stats() -> [String: Any] {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let ok = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let free = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
      .volumeAvailableCapacityForImportantUsage
    let state = ProcessInfo.processInfo.thermalState
    return [
      "memory": ok == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : 0,
      "free": Int((free ?? 0) / 1_048_576),
      "hot": state == .serious || state == .critical,
    ]
  }

  private func vibrate(_ ms: Int) {
    if ms >= 100 {
      AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    } else {
      UIImpactFeedbackGenerator(style: ms < 20 ? .light : .medium).impactOccurred()
    }
  }

  // Permissions

  private func ask(_ name: String, _ result: @escaping FlutterResult) {
    switch name {
    case "camera":
      switch AVCaptureDevice.authorizationStatus(for: .video) {
      case .authorized: result("granted")
      case .notDetermined:
        AVCaptureDevice.requestAccess(for: .video) { yes in
          DispatchQueue.main.async { result(yes ? "granted" : "blocked") }
        }
      default: result("blocked")
      }
    case "location":
      if let answer = locationAnswer() {
        result(answer)
      } else {
        waiting?("denied")
        waiting = result
        asker.requestWhenInUseAuthorization()
      }
    case "gallery": result("granted")
    default: result("denied")
    }
  }

  private func locationAnswer() -> String? {
    switch asker.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse: return "granted"
    case .notDetermined: return nil
    default: return "blocked"
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    guard let answer = locationAnswer(), let result = waiting else { return }
    waiting = nil
    result(answer)
  }
}

/// Plays short sounds. Each has a few players, so quick shots can overlap.
final class SoundBox {
  private static let copies = 4
  private var players: [String: [AVAudioPlayer]] = [:]
  private var next: [String: Int] = [:]

  init() {
    // Respects the silent switch and leaves other apps' music playing.
    try? AVAudioSession.sharedInstance().setCategory(.ambient)
    let folder = FlutterDartProject.lookupKey(forAsset: "assets/sounds")
    guard let path = Bundle.main.path(forResource: folder, ofType: nil),
      let files = try? FileManager.default.contentsOfDirectory(atPath: path)
    else { return }
    for file in files where file.hasSuffix(".wav") {
      guard let data = try? Data(contentsOf: URL(fileURLWithPath: path).appendingPathComponent(file)) else { continue }
      players[String(file.dropLast(4))] = (0..<Self.copies).compactMap { _ in
        let player = try? AVAudioPlayer(data: data)
        player?.enableRate = true
        player?.prepareToPlay()
        return player
      }
    }
  }

  func play(_ id: String, volume: Float, rate: Float) {
    guard let all = players[id], !all.isEmpty else { return }
    let i = next[id, default: 0]
    next[id] = (i + 1) % all.count
    let player = all[i]
    player.currentTime = 0
    player.volume = min(max(volume, 0), 1)
    player.rate = min(max(rate, 0.5), 2)
    player.play()
  }
}
