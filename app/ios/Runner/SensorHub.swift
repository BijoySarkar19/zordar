import CoreLocation
import CoreMotion
import Foundation

/// Which way the back camera points, how the phone moves, and GPS outdoors.
final class SensorHub: NSObject, CLLocationManagerDelegate {
  var emit: ([String: Any?]) -> Void = { _ in }

  private let motion = CMMotionManager()
  private let places = CLLocationManager()
  private let queue = OperationQueue()
  private let lock = NSLock()
  private var history: [(time: Double, yaw: Double, pitch: Double)] = []

  override init() {
    super.init()
    queue.maxConcurrentOperationCount = 1
    places.delegate = self
  }

  func start(gps: Bool) {
    stop()
    if motion.isDeviceMotionAvailable {
      motion.deviceMotionUpdateInterval = 1.0 / 60
      let north = CMMotionManager.availableAttitudeReferenceFrames().contains(.xMagneticNorthZVertical)
      motion.startDeviceMotionUpdates(
        using: north ? .xMagneticNorthZVertical : .xArbitraryZVertical, to: queue
      ) { [weak self] data, _ in
        if let data { self?.moved(data) }
      }
    }
    if gps {
      places.desiredAccuracy = kCLLocationAccuracyBest
      places.startUpdatingLocation()
    }
  }

  func stop() {
    motion.stopDeviceMotionUpdates()
    places.stopUpdatingLocation()
    lock.lock()
    history.removeAll()
    lock.unlock()
  }

  private func moved(_ data: CMDeviceMotion) {
    // The back camera looks along -z. The frame is x north, y west, z up.
    let m = data.attitude.rotationMatrix
    let north = -m.m31
    let east = m.m32
    let up = min(max(-m.m33, -1), 1)
    let yaw = (atan2(east, north) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    let pitch = asin(up) * 180 / .pi
    lock.lock()
    history.append((data.timestamp, yaw, pitch))
    if history.count > 100 { history.removeFirst() }
    lock.unlock()
    let a = data.userAcceleration
    let force = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot() * 9.81
    emit(["t": "aim", "yaw": yaw, "pitch": pitch, "heading": yaw])
    emit(["t": "move", "ms": Int(data.timestamp * 1000), "a": force])
  }

  /// Where the phone pointed at this time, in seconds since it started.
  func at(_ time: Double) -> (yaw: Double, pitch: Double)? {
    lock.lock()
    defer { lock.unlock() }
    return history.min { abs($0.time - time) < abs($1.time - time) }.map { ($0.yaw, $0.pitch) }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard let l = locations.last, l.horizontalAccuracy >= 0 else { return }
    emit([
      "t": "gps", "lat": l.coordinate.latitude, "lon": l.coordinate.longitude, "acc": l.horizontalAccuracy,
    ])
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    // The map works without it, less accurately.
  }
}
