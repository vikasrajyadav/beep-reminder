import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var channel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    installSounds()
    UNUserNotificationCenter.current().delegate = self
    BeepSync.shared.onChange = { [weak self] in
      self?.channel?.invokeMethod("changed", arguments: nil)
    }
    BeepSync.shared.start()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "beep/ios", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "load":
        let settings = BeepSettings.load()
        result(settings.updatedAt > 0 ? settings.dictionary : nil)
      case "apply":
        guard let dictionary = call.arguments as? [String: Any],
          let settings = BeepSettings(dictionary: dictionary)
        else {
          result(FlutterError(code: "bad_settings", message: "Unreadable settings", details: nil))
          return
        }
        // Don't overwrite a newer change that just arrived from the watch.
        if settings.updatedAt >= BeepSettings.load().updatedAt {
          BeepSync.shared.apply(settings)
        }
        result(nil)
      case "requestPermission":
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) {
          granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case "test":
        BeepScheduler.test(sound: call.arguments as? String ?? "beep")
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  /// Show beeps while the app is open too.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }

  /// iOS looks up notification sounds in Library/Sounds, so copy them there
  /// from the Flutter assets.
  private func installSounds() {
    let files = FileManager.default
    let folder = files.urls(for: .libraryDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Sounds")
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    for name in BeepScheduler.soundFiles.values {
      let key = FlutterDartProject.lookupKey(forAsset: "assets/sounds/\(name).wav")
      guard let source = Bundle.main.path(forResource: key, ofType: nil) else { continue }
      let target = folder.appendingPathComponent("\(name).wav")
      try? files.removeItem(at: target)
      try? files.copyItem(atPath: source, toPath: target.path)
    }
  }
}
