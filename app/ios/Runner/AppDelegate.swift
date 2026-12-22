import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var bridge: Bridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let ready = super.application(application, didFinishLaunchingWithOptions: launchOptions)
    if let screen = window?.rootViewController as? FlutterViewController {
      bridge = Bridge(screen: screen, window: window)
    }
    return ready
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    bridge?.paused()
    super.applicationDidEnterBackground(application)
  }
}
