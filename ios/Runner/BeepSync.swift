// iPhone side of the watch connection. The watch can change settings while the
// app is closed, so scheduling happens here and not in Dart.
import Foundation
import UserNotifications
import WatchConnectivity

final class BeepSync: NSObject, WCSessionDelegate {
  static let shared = BeepSync()

  /// Called after the watch changes the settings.
  var onChange: (() -> Void)?

  func start() {
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  func apply(_ settings: BeepSettings) {
    settings.save()
    BeepScheduler.apply(settings)
    sendToWatch(settings)
  }

  private func sendToWatch(_ settings: BeepSettings) {
    guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
    // Fails harmlessly when no watch app is installed.
    try? WCSession.default.updateApplicationContext(settings.dictionary)
  }

  /// Newer settings win.
  private func receive(_ dictionary: [String: Any]) {
    guard let settings = BeepSettings(dictionary: dictionary),
      settings.updatedAt > BeepSettings.load().updatedAt
    else { return }
    apply(settings)
    onChange?()
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async {
      self.receive(session.receivedApplicationContext)
      let current = BeepSettings.load()
      if current.updatedAt > 0 { self.sendToWatch(current) }
    }
  }

  func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    DispatchQueue.main.async { self.receive(context) }
  }

  func session(
    _ session: WCSession, didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    DispatchQueue.main.async {
      self.receive(message)
      UNUserNotificationCenter.current().getNotificationSettings { settings in
        let allowed = settings.authorizationStatus == .authorized
        replyHandler([
          "status": allowed
            ? "Updated on iPhone" : "Open the iPhone app and allow notifications"
        ])
      }
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }
}
