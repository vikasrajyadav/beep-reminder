// Apple Watch remote control (watchOS 10+). The iPhone does the scheduling; its
// beeps reach the watch through iOS notification forwarding.
// Add this file and ios/Runner/BeepSettings.swift to the watch target.
import SwiftUI
import WatchConnectivity

@main
struct BeepWatchApp: App {
  @StateObject private var model = WatchModel()

  var body: some Scene {
    WindowGroup {
      ContentView(model: model)
    }
  }
}

final class WatchModel: NSObject, ObservableObject, WCSessionDelegate {
  @Published var settings = BeepSettings.load()
  @Published var status = ""

  override init() {
    super.init()
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  /// A two-way binding that saves and sends every change.
  func binding<Value>(_ keyPath: WritableKeyPath<BeepSettings, Value>) -> Binding<Value> {
    Binding(
      get: { self.settings[keyPath: keyPath] },
      set: { value in self.change { $0[keyPath: keyPath] = value } })
  }

  func change(_ edit: (inout BeepSettings) -> Void) {
    var next = settings
    edit(&next)
    next.updatedAt = Int64(Date().timeIntervalSince1970 * 1000)
    next.save()
    settings = next
    send(next)
  }

  private func send(_ settings: BeepSettings) {
    let session = WCSession.default
    guard session.activationState == .activated else { return }
    // Kept by the system until the iPhone app can read it.
    try? session.updateApplicationContext(settings.dictionary)
    let offline = "iPhone not reachable. Open the iPhone app to apply."
    guard session.isReachable else {
      status = offline
      return
    }
    status = "Sending..."
    // A message also wakes the iPhone app in the background.
    session.sendMessage(
      settings.dictionary,
      replyHandler: { reply in
        DispatchQueue.main.async { self.status = reply["status"] as? String ?? "" }
      },
      errorHandler: { _ in
        DispatchQueue.main.async { self.status = offline }
      })
  }

  private func receive(_ dictionary: [String: Any]) {
    DispatchQueue.main.async {
      guard let next = BeepSettings(dictionary: dictionary),
        next.updatedAt > self.settings.updatedAt
      else { return }
      next.save()
      self.settings = next
    }
  }

  func session(
    _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    receive(session.receivedApplicationContext)
  }

  func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    receive(context)
  }
}

struct ContentView: View {
  @ObservedObject var model: WatchModel

  private let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
  private let sounds = [
    ("beep", "Beep"), ("doubleBeep", "Double beep"),
    ("chime", "Chime"), ("vibrate", "Vibrate only"),
  ]

  private var intervals: [Int] {
    // Include a custom value chosen on the phone.
    Set([5, 10, 15, 20, 30, 45, 60, 90, 120, model.settings.intervalMinutes]).sorted()
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Button(model.settings.enabled ? "Stop" : "Start") {
            model.change { $0.enabled.toggle() }
          }
          .tint(model.settings.enabled ? .red : .green)
          if !model.status.isEmpty {
            Text(model.status).font(.footnote).foregroundStyle(.secondary)
          }
        }
        Picker("Beep every", selection: model.binding(\.intervalMinutes)) {
          ForEach(intervals, id: \.self) { Text("\($0) min") }
        }
        Picker("Sound", selection: model.binding(\.sound)) {
          ForEach(sounds, id: \.0) { Text($0.1).tag($0.0) }
        }
        Toggle("Active hours", isOn: model.binding(\.activeHoursEnabled))
        if model.settings.activeHoursEnabled {
          DatePicker("From", selection: time(\.startMinute), displayedComponents: .hourAndMinute)
          DatePicker("To", selection: time(\.endMinute), displayedComponents: .hourAndMinute)
          Section("Days") {
            ForEach(1...7, id: \.self) { day in
              Toggle(dayNames[day - 1], isOn: dayBinding(day))
            }
          }
        }
      }
      .navigationTitle("Beep")
    }
  }

  private func time(_ keyPath: WritableKeyPath<BeepSettings, Int>) -> Binding<Date> {
    Binding(
      get: {
        let minute = model.settings[keyPath: keyPath]
        return Calendar.current.date(
          bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
      },
      set: { date in
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        model.change { $0[keyPath: keyPath] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0) }
      })
  }

  private func dayBinding(_ day: Int) -> Binding<Bool> {
    Binding(
      get: { model.settings.days.contains(day) },
      set: { on in
        model.change {
          if on { $0.days.insert(day) } else { $0.days.remove(day) }
        }
      })
  }
}
