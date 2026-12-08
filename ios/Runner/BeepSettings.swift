// Shared by the iPhone app and the watch app (tick both targets in Xcode).
// The keys match lib/beep_settings.dart.
import Foundation

struct BeepSettings {
  var enabled = false
  var intervalMinutes = 15
  var activeHoursEnabled = true
  var startMinute = 9 * 60
  var endMinute = 18 * 60
  /// 1 = Monday ... 7 = Sunday.
  var days: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
  var sound = "beep"
  /// Milliseconds since 1970. Int64 because Int is 32-bit on many watches.
  var updatedAt: Int64 = 0

  private static let key = "beepSettings"

  init() {}

  init?(dictionary: [String: Any]) {
    guard let enabled = dictionary["enabled"] as? Bool,
      let intervalMinutes = dictionary["intervalMinutes"] as? Int, intervalMinutes > 0,
      let activeHoursEnabled = dictionary["activeHoursEnabled"] as? Bool,
      let startMinute = dictionary["startMinute"] as? Int,
      let endMinute = dictionary["endMinute"] as? Int,
      let days = dictionary["days"] as? [Int],
      let sound = dictionary["sound"] as? String,
      let updatedAt = dictionary["updatedAt"] as? NSNumber
    else { return nil }
    self.enabled = enabled
    self.intervalMinutes = intervalMinutes
    self.activeHoursEnabled = activeHoursEnabled
    self.startMinute = startMinute
    self.endMinute = endMinute
    self.days = Set(days)
    self.sound = sound
    self.updatedAt = updatedAt.int64Value
  }

  var dictionary: [String: Any] {
    [
      "enabled": enabled,
      "intervalMinutes": intervalMinutes,
      "activeHoursEnabled": activeHoursEnabled,
      "startMinute": startMinute,
      "endMinute": endMinute,
      "days": days.sorted(),
      "sound": sound,
      "updatedAt": NSNumber(value: updatedAt),
    ]
  }

  static func load() -> BeepSettings {
    UserDefaults.standard.dictionary(forKey: key).flatMap(BeepSettings.init(dictionary:))
      ?? BeepSettings()
  }

  func save() {
    UserDefaults.standard.set(dictionary, forKey: Self.key)
  }
}
