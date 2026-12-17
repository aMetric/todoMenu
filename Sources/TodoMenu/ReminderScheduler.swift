import Foundation
import UserNotifications

/// 三种排期分别有稳定的 ID。编辑会替换原请求，完成或删除会清理所有相关请求。
final class ReminderScheduler {
    static let shared = ReminderScheduler()
    static let todoPrefix = "todo."
    static let snoozePrefix = "snooze."
    static let followPrefix = "follow."
    static let complete = "complete"
    static let later = "later"
    static let resume = "resume"
    private static let notifiedKey = "todoMenu.overdueNotified"

    var isMock = false
    private var generation = 0
    private var notified = Set<String>()
    private(set) var scheduledForTest: [(id: String, date: Date?, title: String)] = []
    private(set) var recordedAll: [(id: String, date: Date?, title: String)] = []

    func requestAuthorization(then ready: @escaping (Bool) -> Void) {
        guard !isMock else { ready(true); return }
        let center = UNUserNotificationCenter.current()
        let done = UNNotificationAction(identifier: Self.complete, title: "标记完成")
        let later = UNNotificationAction(identifier: Self.later, title: "10 分钟后提醒")
        let resume = UNNotificationAction(identifier: Self.resume, title: "继续处理")
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "task", actions: [done, later], intentIdentifiers: []),
            UNNotificationCategory(identifier: "follow", actions: [done, later, resume], intentIdentifiers: [])
        ])
        notified = Set(UserDefaults.standard.stringArray(forKey: Self.notifiedKey) ?? [])
        center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
            DispatchQueue.main.async { ready(allowed) }
        }
    }

    func resetForTest() {
        recordedAll.removeAll()
        scheduledForTest.removeAll()
        notified.removeAll()
    }

    private struct Alert {
        let todo: Todo
        let prefix: String
        let time: Date
        var id: String { prefix + todo.id.uuidString }
        var key: String {
            (prefix == todoPrefix ? todo.id.uuidString : id) + "|\(Int(time.timeIntervalSince1970))"
        }
        var title: String {
            switch prefix {
            case followPrefix: return "跟进\(todo.contact.isEmpty ? "" : " " + todo.contact)：\(todo.title)"
            case snoozePrefix: return "稍后提醒：\(todo.title)"
            default: return (time <= Date() ? "逾期：" : "到点：") + todo.title
            }
        }
        var body: String {
            var lines: [String] = []
            if let deadline = todo.deadline {
                lines.append("截止：\(Formatters.fullDateTime.string(from: deadline))")
            }
            if !todo.contact.isEmpty { lines.append("对接人：\(todo.contact)") }
            if let line = todo.notes.split(separator: "\n").first { lines.append(String(line)) }
            return lines.joined(separator: "\n")
        }
    }

    private static func alerts(for todo: Todo) -> [Alert] {
        guard !todo.done else { return [] }
        return [
            todo.deadline.map { Alert(todo: todo, prefix: todoPrefix, time: $0) },
            todo.followUpAt.map { Alert(todo: todo, prefix: followPrefix, time: $0) },
            todo.snoozedUntil.map { Alert(todo: todo, prefix: snoozePrefix, time: $0) }
        ].compactMap { $0 }
    }

    /// 通知中心可能留有上次改期前的通知，旧按钮不能再修改新排期。
    static func isCurrent(_ todo: Todo, identifier: String, key: String) -> Bool {
        alerts(for: todo).contains { $0.id == identifier && $0.key == key }
    }

    func sync(todos: [Todo], now: Date = Date()) {
        let alerts = todos.flatMap(Self.alerts)
        if isMock {
            scheduledForTest.removeAll()
            for alert in alerts {
                let late = alert.time <= now
                if late && !notified.insert(alert.key).inserted { continue }
                let record = (alert.id, late ? nil : alert.time, alert.title)
                scheduledForTest.append(record)
                recordedAll.append(record)
            }
            return
        }

        generation += 1
        let current = generation
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            DispatchQueue.main.async {
                guard self.generation == current else { return }
                let planned = Set(alerts.map(\.id))
                // v0.4 的一次性提醒只存在系统队列，继续保留尚未完成且没有重新安排的请求。
                let legacy = Set(todos.filter { !$0.done && $0.snoozedUntil == nil }.map {
                    Self.snoozePrefix + $0.id.uuidString
                })
                let obsolete = pending.map(\.identifier).filter { id in
                    if let marker = id.firstIndex(of: "|"), legacy.contains(String(id[..<marker])) { return false }
                    return [Self.todoPrefix, Self.followPrefix, Self.snoozePrefix].contains { id.hasPrefix($0) }
                        && !planned.contains(id)
                }
                center.removePendingNotificationRequests(withIdentifiers: obsolete)
                let queue = Dictionary(uniqueKeysWithValues: pending.map { ($0.identifier, $0) })
                for alert in alerts {
                    let queued = queue[alert.id]
                    self.schedule(alert, replacing: queued, in: center)
                }
            }
        }
    }

    private func schedule(_ alert: Alert, replacing pending: UNNotificationRequest?,
                          in center: UNUserNotificationCenter) {
        let delay = alert.time.timeIntervalSinceNow
        let key = alert.key
        if delay <= 0, notified.contains(key) {
            if let pending, pending.content.userInfo["key"] as? String != key {
                center.removePendingNotificationRequests(withIdentifiers: [alert.id])
            }
            return
        }
        if let old = pending?.content, old.userInfo["key"] as? String == key,
           old.title == alert.title, old.body == alert.body { return }
        let content = UNMutableNotificationContent()
        content.title = alert.title
        content.body = alert.body
        content.sound = .default
        content.categoryIdentifier = alert.prefix == Self.followPrefix ? "follow" : "task"
        content.userInfo = ["id": alert.todo.id.uuidString, "key": key]
        let trigger = delay > 0 ? UNTimeIntervalNotificationTrigger(timeInterval: max(delay, 1), repeats: false) : nil
        let request = UNNotificationRequest(identifier: alert.id, content: content, trigger: trigger)
        // 已经交给系统的定时通知不应在到期后的下一次编辑时再次补发。
        notified.insert(key)
        center.add(request) { error in
            DispatchQueue.main.async {
                if error != nil { self.notified.remove(key) }
                UserDefaults.standard.set(Array(self.notified), forKey: Self.notifiedKey)
            }
        }
    }
}
