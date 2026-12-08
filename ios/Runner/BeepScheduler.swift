// Schedules the iPhone's notifications. Same rules as lib/beep_plan.dart.
// iOS forwards these to a paired Apple Watch when the iPhone is locked.
import Foundation
import UserNotifications

enum BeepScheduler {
  /// iOS keeps at most 64 pending notifications.
  static let limit = 64

  static let soundFiles = [
    "beep": "beep_single",
    "doubleBeep": "beep_double",
    "chime": "chime",
    "vibrate": "silent",
  ]

  static func apply(_ settings: BeepSettings) {
    let center = UNUserNotificationCenter.current()
    center.removeAllPendingNotificationRequests()
    guard settings.enabled else { return }
    for request in requests(for: settings, now: Date()) {
      center.add(request)
    }
  }

  static func test(sound: String) {
    let content = UNMutableNotificationContent()
    content.title = "Beep"
    content.body = "Test"
    content.sound = notificationSound(sound)
    UNUserNotificationCenter.current().add(
      UNNotificationRequest(identifier: "test", content: content, trigger: nil))
  }

  private static func notificationSound(_ sound: String) -> UNNotificationSound {
    let file = soundFiles[sound] ?? "beep_single"
    return UNNotificationSound(named: UNNotificationSoundName("\(file).wav"))
  }

  private static func requests(for s: BeepSettings, now: Date) -> [UNNotificationRequest] {
    let active = s.activeHoursEnabled
    let start = active ? s.startMinute : 0
    let length = active ? (s.endMinute - s.startMinute + 1440) % 1440 : 0
    let last = length == 0 ? 1439 : length
    let offsets = Array(stride(from: 0, through: last, by: s.intervalMinutes))
    let days: Set<Int> = active ? s.days : [1, 2, 3, 4, 5, 6, 7]
    if days.isEmpty { return [] }

    func request(_ id: Int, _ date: DateComponents, repeats: Bool, isLast: Bool = false)
      -> UNNotificationRequest
    {
      let content = UNMutableNotificationContent()
      content.title = "Beep"
      content.body =
        isLast
        ? "Last scheduled beep. Open the app to continue."
        : "Every \(s.intervalMinutes) min"
      content.sound = notificationSound(s.sound)
      let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: repeats)
      return UNNotificationRequest(identifier: String(id), content: content, trigger: trigger)
    }

    let everyDay = days.count == 7
    let count = everyDay ? offsets.count : offsets.count * days.count
    if count <= limit {
      var result: [UNNotificationRequest] = []
      for day in everyDay ? [0] : days.sorted() {
        for offset in offsets {
          let total = start + offset
          let minute = total % 1440
          let weekday = day == 0 ? 0 : (day - 1 + total / 1440) % 7 + 1
          var date = DateComponents()
          date.hour = minute / 60
          date.minute = minute % 60
          // Apple counts 1 = Sunday.
          if weekday != 0 { date.weekday = weekday % 7 + 1 }
          result.append(request(weekday * 1440 + minute, date, repeats: true))
        }
      }
      return result
    }

    // Too many to repeat: schedule the next `limit` one-off beeps.
    let calendar = Calendar(identifier: .gregorian)
    var dates: [Date] = []
    var add = -1
    while dates.count < limit {
      defer { add += 1 }
      guard let day = calendar.date(byAdding: .day, value: add, to: calendar.startOfDay(for: now))
      else { break }
      let isoWeekday = (calendar.component(.weekday, from: day) + 5) % 7 + 1
      if !days.contains(isoWeekday) { continue }
      for offset in offsets where dates.count < limit {
        let total = start + offset
        guard let nextDay = calendar.date(byAdding: .day, value: total / 1440, to: day),
          let at = calendar.date(
            bySettingHour: total % 1440 / 60, minute: total % 60, second: 0, of: nextDay),
          at > now
        else { continue }
        dates.append(at)
      }
    }
    return dates.enumerated().map { index, at in
      request(
        Int(at.timeIntervalSince1970 / 60),
        calendar.dateComponents([.year, .month, .day, .hour, .minute], from: at),
        repeats: false,
        isLast: index == dates.count - 1)
    }
  }
}
