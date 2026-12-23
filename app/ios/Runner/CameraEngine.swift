import AVFoundation
import CoreImage
import Flutter
import UIKit
import Vision

struct CameraPlan {
  let back: String
  let front: String
  let people: Int
  let gap: Double

  init(_ m: [String: Any]) {
    back = m["back"] as? String ?? "pose"
    front = m["front"] as? String ?? "off"
    people = m["people"] as? Int ?? 4
    gap = Double(m["gap"] as? Int ?? 70) / 1000
  }
}

final class PreviewView: UIView {
  override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
  var picture: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

/// Runs the cameras, finds people and reads codes. Nothing leaves the phone
/// from here.
final class CameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate {
  let preview = PreviewView()
  var emit: ([String: Any?]) -> Void = { _ in }

  private let sensors: SensorHub
  private let setup = DispatchQueue(label: "zordar.camera")
  private let detecting = DispatchQueue(label: "zordar.people")
  private let facing = DispatchQueue(label: "zordar.face")
  private let context = CIContext()
  private var session: AVCaptureSession?
  private var backDevice: AVCaptureDevice?
  private var backOutput: AVCaptureVideoDataOutput?
  private var frontOutput: AVCaptureVideoDataOutput?
  private var plan = CameraPlan([:])
  private var lastFound = 0.0
  private var lastFace = 0.0

  init(sensors: SensorHub) {
    self.sensors = sensors
    super.init()
    preview.backgroundColor = .black
    preview.picture.videoGravity = .resizeAspectFill
  }

  func configure(_ wanted: CameraPlan, done: @escaping ([String: Any]?) -> Void) {
    let turned = orientation()
    setup.async { [self] in
      end()
      plan = wanted
      let both = wanted.front == "both" && AVCaptureMultiCamSession.isMultiCamSupported
      let session: AVCaptureSession = both ? AVCaptureMultiCamSession() : AVCaptureSession()
      session.beginConfiguration()
      if !both, session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
      var facts: [String: Any] = [
        "both": AVCaptureMultiCamSession.isMultiCamSupported, "front": false, "record": false,
      ]
      var ok = true
      if wanted.back != "none" {
        ok = addBack(to: session, both: both, turned: turned, facts: &facts)
      }
      if ok, both || wanted.front == "only" {
        facts["front"] = addFront(to: session, both: both, turned: turned)
      }
      session.commitConfiguration()
      guard ok else { return done(nil) }
      self.session = session
      session.startRunning()
      done(facts)
    }
  }

  func stop() {
    setup.async { [self] in end() }
  }

  private func end() {
    session?.stopRunning()
    session = nil
    backDevice = nil
    backOutput = nil
    frontOutput = nil
    DispatchQueue.main.async { [preview] in preview.picture.session = nil }
  }

  private func orientation() -> AVCaptureVideoOrientation {
    preview.window?.windowScene?.interfaceOrientation == .landscapeLeft ? .landscapeLeft : .landscapeRight
  }

  /// Two cameras at once need a picture size that supports it.
  private func smallFormat(_ device: AVCaptureDevice) {
    let fits = device.formats.filter {
      let size = CMVideoFormatDescriptionGetDimensions($0.formatDescription)
      return $0.isMultiCamSupported && size.width * 3 == size.height * 4 && size.width >= 640
    }
    let best = fits.min {
      CMVideoFormatDescriptionGetDimensions($0.formatDescription).width
        < CMVideoFormatDescriptionGetDimensions($1.formatDescription).width
    }
    guard let best, (try? device.lockForConfiguration()) != nil else { return }
    device.activeFormat = best
    device.unlockForConfiguration()
  }

  private func input(_ position: AVCaptureDevice.Position, both: Bool) -> AVCaptureDeviceInput? {
    guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
      let input = try? AVCaptureDeviceInput(device: device)
    else { return nil }
    if both { smallFormat(device) }
    return input
  }

  private func videoOutput(_ queue: DispatchQueue) -> AVCaptureVideoDataOutput {
    let output = AVCaptureVideoDataOutput()
    output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    output.alwaysDiscardsLateVideoFrames = true
    output.setSampleBufferDelegate(self, queue: queue)
    return output
  }

  private func addBack(
    to session: AVCaptureSession, both: Bool, turned: AVCaptureVideoOrientation, facts: inout [String: Any]
  ) -> Bool {
    // A player who scans themselves uses the front camera in its place.
    let position: AVCaptureDevice.Position = plan.front == "scan" ? .front : .back
    guard let input = input(position, both: both), session.canAddInput(input) else { return false }
    session.addInputWithNoConnections(input)
    guard let port = input.ports(for: .video, sourceDeviceType: input.device.deviceType, sourceDevicePosition: position).first
    else { return false }
    backDevice = input.device

    let layer = preview.picture
    DispatchQueue.main.sync { layer.setSessionWithNoConnection(session) }
    let shown = AVCaptureConnection(inputPort: port, videoPreviewLayer: layer)
    if session.canAddConnection(shown) {
      shown.videoOrientation = turned
      session.addConnection(shown)
    }

    if plan.back == "qr" {
      let codes = AVCaptureMetadataOutput()
      guard session.canAddOutput(codes) else { return false }
      session.addOutputWithNoConnections(codes)
      let link = AVCaptureConnection(inputPorts: input.ports.filter { $0.mediaType == .metadataObject }, output: codes)
      if session.canAddConnection(link) { session.addConnection(link) }
      codes.setMetadataObjectsDelegate(self, queue: detecting)
      if codes.availableMetadataObjectTypes.contains(.qr) { codes.metadataObjectTypes = [.qr] }
    } else {
      let output = videoOutput(detecting)
      guard session.canAddOutput(output) else { return false }
      session.addOutputWithNoConnections(output)
      let link = AVCaptureConnection(inputPorts: [port], output: output)
      guard session.canAddConnection(link) else { return false }
      link.videoOrientation = turned
      session.addConnection(link)
      backOutput = output
    }

    let across = Double(input.device.activeFormat.videoFieldOfView)
    if across > 0 {
      facts["across"] = across
      facts["down"] = 2 * atan(tan(across * .pi / 360) * 3 / 4) * 180 / .pi
    }
    return true
  }

  private func addFront(to session: AVCaptureSession, both: Bool, turned: AVCaptureVideoOrientation) -> Bool {
    guard let input = input(.front, both: both), session.canAddInput(input) else { return false }
    session.addInputWithNoConnections(input)
    let output = videoOutput(facing)
    guard session.canAddOutput(output),
      let port = input.ports(for: .video, sourceDeviceType: input.device.deviceType, sourceDevicePosition: .front).first
    else { return false }
    session.addOutputWithNoConnections(output)
    let link = AVCaptureConnection(inputPorts: [port], output: output)
    guard session.canAddConnection(link) else { return false }
    link.videoOrientation = turned
    link.automaticallyAdjustsVideoMirroring = false
    link.isVideoMirrored = true
    session.addConnection(link)
    frontOutput = output
    return true
  }

  /// Returns the zoom the phone really used.
  func zoom(_ times: Double) -> Double {
    guard let device = backDevice, (try? device.lockForConfiguration()) != nil else { return 1 }
    defer { device.unlockForConfiguration() }
    let used = min(max(times, 1), Double(device.activeFormat.videoMaxZoomFactor))
    device.videoZoomFactor = CGFloat(used)
    return used
  }

  func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
    guard let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
    if output === backOutput {
      findPeople(pixels, taken: CMSampleBufferGetPresentationTimeStamp(buffer).seconds)
    } else if output === frontOutput {
      sendFace(pixels)
    }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection
  ) {
    for case let code as AVMetadataMachineReadableCodeObject in objects {
      if let text = code.stringValue { emit(["t": "code", "text": text]) }
    }
  }

  // Finding people

  /// Nose, eyes, ears, shoulders, elbows, wrists, hips, knees and ankles.
  private static let joints: [VNHumanBodyPoseObservation.JointName] = [
    .nose, .leftEye, .rightEye, .leftEar, .rightEar, .leftShoulder, .rightShoulder, .leftElbow, .rightElbow,
    .leftWrist, .rightWrist, .leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle,
  ]

  private func findPeople(_ pixels: CVPixelBuffer, taken: Double) {
    let began = CACurrentMediaTime()
    if began - lastFound < plan.gap { return }
    lastFound = began
    let request = VNDetectHumanBodyPoseRequest()
    try? VNImageRequestHandler(cvPixelBuffer: pixels, options: [:]).perform([request])
    let aim = sensors.at(taken)
    let picture = Pixels(pixels)
    defer { picture.close() }
    let people = (request.results ?? []).prefix(plan.people).map { person -> [String: Any] in
      let found = (try? person.recognizedPoints(.all)) ?? [:]
      let points = Self.joints.flatMap { name -> [Double] in
        guard let p = found[name] else { return [0, 0, 0] }
        // Vision counts from the bottom of the picture.
        return [Double(p.location.x), 1 - Double(p.location.y), Double(p.confidence)]
      }
      return ["points": points, "outfit": Outfit.describe(picture, points)]
    }
    let done = CACurrentMediaTime()
    emit([
      "t": "people",
      "people": Array(people),
      "yaw": aim?.yaw,
      "pitch": aim?.pitch,
      "light": picture.brightness(),
      "aspect": Double(picture.width) / Double(picture.height),
      "took": Int((done - began) * 1000),
      "age": Int((done - taken) * 1000),
    ])
  }

  private func sendFace(_ pixels: CVPixelBuffer) {
    let now = CACurrentMediaTime()
    if now - lastFace < 0.11 { return }
    lastFace = now
    let whole = CIImage(cvPixelBuffer: pixels)
    let small = whole.transformed(
      by: CGAffineTransform(scaleX: 160 / whole.extent.width, y: 120 / whole.extent.height))
    guard let picture = context.createCGImage(small, from: CGRect(x: 0, y: 0, width: 160, height: 120)),
      let jpeg = UIImage(cgImage: picture).jpegData(compressionQuality: 0.55)
    else { return }
    emit(["t": "face", "jpeg": FlutterStandardTypedData(bytes: jpeg)])
  }
}

/// Reads single colours from a camera picture.
final class Pixels {
  let width: Int
  let height: Int
  private let buffer: CVPixelBuffer
  private let base: UnsafePointer<UInt8>?
  private let row: Int

  init(_ buffer: CVPixelBuffer) {
    self.buffer = buffer
    CVPixelBufferLockBaseAddress(buffer, .readOnly)
    width = CVPixelBufferGetWidth(buffer)
    height = CVPixelBufferGetHeight(buffer)
    row = CVPixelBufferGetBytesPerRow(buffer)
    base = CVPixelBufferGetBaseAddress(buffer).map { UnsafePointer($0.assumingMemoryBound(to: UInt8.self)) }
  }

  func close() { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

  /// Red, green and blue from 0 to 1.
  func at(_ x: Int, _ y: Int) -> (Double, Double, Double)? {
    guard let base, x >= 0, y >= 0, x < width, y < height else { return nil }
    let p = base + y * row + x * 4
    return (Double(p[2]) / 255, Double(p[1]) / 255, Double(p[0]) / 255)
  }

  /// How bright the room looks, from 0 to 1.
  func brightness() -> Double {
    var sum = 0.0
    for r in 1...8 {
      for c in 1...8 {
        if let (red, green, blue) = at(width * c / 9, height * r / 9) { sum += red * 0.3 + green * 0.6 + blue * 0.1 }
      }
    }
    return sum / 64
  }
}

/// The same colour description of clothes as Outfit.kt on Android, so that the
/// two kinds of phone can recognise each other's players.
enum Outfit {
  private static let bins = 12

  static func describe(_ image: Pixels, _ k: [Double]) -> [Double] {
    var out = [Double](repeating: 0, count: bins * 2)
    func seen(_ i: Int) -> Bool { k[i * 3 + 2] > 0.4 }
    func mix(_ a: Int, _ b: Int, _ t: Double) -> (Double, Double) {
      (k[a * 3] + (k[b * 3] - k[a * 3]) * t, k[a * 3 + 1] + (k[b * 3 + 1] - k[a * 3 + 1]) * t)
    }
    if seen(5), seen(6), seen(11), seen(12) {
      for r in 1...9 {
        for c in 1...7 {
          let left = mix(5, 11, Double(r) / 10)
          let right = mix(6, 12, Double(r) / 10)
          let across = 0.1 + Double(c) / 10
          add(image, left.0 + (right.0 - left.0) * across, left.1 + (right.1 - left.1) * across, &out, 0)
        }
      }
    }
    for (from, to) in [(11, 13), (12, 14), (13, 15), (14, 16)] where seen(from) && seen(to) {
      for step in 1...8 {
        let p = mix(from, to, Double(step) / 9)
        add(image, p.0, p.1, &out, bins)
      }
    }
    for from in [0, bins] {
      let sum = out[from..<from + bins].reduce(0, +)
      if sum > 0 { for i in from..<from + bins { out[i] = min(max(out[i] / sum, 0), 1) } }
    }
    return out
  }

  private static func add(_ image: Pixels, _ x: Double, _ y: Double, _ out: inout [Double], _ from: Int) {
    guard let (r, g, b) = image.at(Int(x * Double(image.width)), Int(y * Double(image.height))) else { return }
    let most = max(r, g, b)
    let range = most - min(r, g, b)
    let saturation = most == 0 ? 0 : range / most
    var hue = 0.0
    if range > 0 {
      if most == r {
        hue = 60 * ((g - b) / range).truncatingRemainder(dividingBy: 6)
      } else if most == g {
        hue = 60 * ((b - r) / range + 2)
      } else {
        hue = 60 * ((r - g) / range + 4)
      }
      if hue < 0 { hue += 360 }
    }
    func part(_ v: Double) -> Double { min(max(v, 0), 1) }
    let colourful = part((saturation - 0.15) / 0.2) * part((most - 0.12) / 0.15)
    let place = hue / 40
    let first = Int(place) % 9
    let next = place - Double(Int(place))
    out[from + first] += colourful * (1 - next)
    out[from + (first + 1) % 9] += colourful * next
    let plain = 1 - colourful
    let dark = part((0.4 - most) / 0.2)
    let light = part((most - 0.6) / 0.2)
    out[from + 9] += plain * dark
    out[from + 10] += plain * (1 - dark - light)
    out[from + 11] += plain * light
  }
}
