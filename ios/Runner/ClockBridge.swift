import CoreMotion
import Flutter
import UIKit

/// The iOS side of lib/platform/clock_platform.dart. iOS has no ambient light
/// reading for apps and no way to read the Clock app's alarms, so auto
/// brightness is left to iOS's own Auto-Brightness and the next alarm is not
/// offered. Nothing here needs a permission.
class ClockBridge {
  private static let prefix = "zip.iambaney.bigblackclock"

  private let defaults = UserDefaults.standard
  private let motion = CMMotionManager()

  /// The level the clock asked for, kept so it can be put back when the app
  /// becomes active again; nil while iOS is in charge.
  private var appliedBrightness: CGFloat?

  /// The user's own brightness from before the clock set one.
  private var userBrightness: CGFloat?

  init(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "\(Self.prefix)/platform", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "capabilities":
          result([
            "ambientLight": false,
            "nextAlarm": false,
            "battery": true,
            "systemBrightness": true,
            "tilt": self.motion.isAccelerometerAvailable,
          ])
        case "setBrightness":
          self.appliedBrightness = (call.arguments as? Double).map { CGFloat($0) }
          self.applyBrightness()
          result(nil)
        case "appVersion":
          result(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString"))
        case "openUrl":
          // Safari fetches the page; this app has no networking code.
          guard let url = URL(string: call.arguments as? String ?? "") else { return result(false) }
          UIApplication.shared.open(url) { result($0) }
        // The Dart side encodes the settings as one JSON string.
        case "loadSettings":
          result(self.defaults.string(forKey: "settings"))
        case "saveSettings":
          self.defaults.set(call.arguments as? String, forKey: "settings")
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

    // The screen's brightness, which iOS's Auto-Brightness moves as the room
    // changes: the auto-mode reading.
    var brightnessObserver: NSObjectProtocol?
    FlutterEventChannel(name: "\(Self.prefix)/screen", binaryMessenger: messenger)
      .setStreamHandler(Stream(
        listen: { events in
          guard let screen = self.screen else { return events(FlutterEndOfEventStream) }
          brightnessObserver = NotificationCenter.default.addObserver(
            forName: UIScreen.brightnessDidChangeNotification, object: screen, queue: .main
          ) { _ in events(Double(screen.brightness)) }
          events(Double(screen.brightness))
        },
        cancel: {
          brightnessObserver.map(NotificationCenter.default.removeObserver)
          brightnessObserver = nil
        }))

    // Gravity along the device's own x (right edge) and y (top edge) axes, in
    // g, whatever the screen's orientation. Reading it lets the clock follow
    // the phone's tilt even with rotation lock on.
    FlutterEventChannel(name: "\(Self.prefix)/tilt", binaryMessenger: messenger)
      .setStreamHandler(Stream(
        listen: { events in
          guard self.motion.isAccelerometerAvailable else { return events(FlutterEndOfEventStream) }
          self.motion.accelerometerUpdateInterval = 0.25
          self.motion.startAccelerometerUpdates(to: .main) { data, _ in
            if let a = data?.acceleration { events([a.x, a.y]) }
          }
        },
        cancel: { self.motion.stopAccelerometerUpdates() }))

    // Only a new percentage or a charger change is sent on. iOS reports the
    // level in steps of 5%, and not at all in the Simulator.
    var batteryObservers: [NSObjectProtocol] = []
    FlutterEventChannel(name: "\(Self.prefix)/battery", binaryMessenger: messenger)
      .setStreamHandler(Stream(
        listen: { events in
          let device = UIDevice.current
          device.isBatteryMonitoringEnabled = true
          var last: (percent: Int, charging: Bool)?
          let send = {
            guard device.batteryLevel >= 0 else { return }
            let percent = Int((device.batteryLevel * 100).rounded())
            // Plugged in, as the status bar's bolt means it: a full battery,
            // or one iOS holds at 80% to protect it, still counts.
            let charging = device.batteryState == .charging || device.batteryState == .full
            if let last, last == (percent, charging) { return }
            last = (percent, charging)
            events(["percent": percent, "charging": charging])
          }
          batteryObservers = [
            UIDevice.batteryLevelDidChangeNotification, UIDevice.batteryStateDidChangeNotification,
          ].map {
            NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main) { _ in send() }
          }
          send()
        },
        cancel: {
          batteryObservers.forEach(NotificationCenter.default.removeObserver)
          batteryObservers = []
          UIDevice.current.isBatteryMonitoringEnabled = false
        }))

    // Unlike Android's window brightness, the clock's brightness is the whole
    // screen's, and iOS keeps it after the app is left until the phone is
    // locked. So the user's own level goes back whenever the app stops being
    // active (Control Center, the app switcher, leaving), and the clock's
    // returns with it.
    let center = NotificationCenter.default
    _ = center.addObserver(forName: UIScene.willDeactivateNotification, object: nil, queue: .main) { _ in
      self.restoreUserBrightness()
    }
    _ = center.addObserver(forName: UIScene.didActivateNotification, object: nil, queue: .main) { _ in
      self.applyBrightness()
    }
  }

  /// The screen this app is showing on. (UIScreen.main is deprecated.)
  private var screen: UIScreen? {
    UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }.first?.screen
  }

  private func applyBrightness() {
    guard let level = appliedBrightness, let screen else { return restoreUserBrightness() }
    if userBrightness == nil { userBrightness = screen.brightness }
    screen.brightness = level
  }

  private func restoreUserBrightness() {
    guard let level = userBrightness else { return }
    screen?.brightness = level
    userBrightness = nil
  }
}

/// An event channel's listen and cancel as two closures.
private class Stream: NSObject, FlutterStreamHandler {
  private let listen: (@escaping FlutterEventSink) -> Void
  private let cancel: () -> Void

  init(listen: @escaping (@escaping FlutterEventSink) -> Void, cancel: @escaping () -> Void) {
    self.listen = listen
    self.cancel = cancel
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    listen(events)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    cancel()
    return nil
  }
}
