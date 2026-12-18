import Foundation

/// 一条待办事项
struct Todo: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String      // 名称（必填）
    var notes: String      // 明细（选填，多行：如会议要点、领导原话）
    var deadline: Date?    // 截止时间（可空）
    var contact: String    // 对接人（可空）
    var createdAt: Date    // 新增时间（系统自动记录）
    var done: Bool         // 是否已完成
    var pinned: Bool       // 是否置顶

    var completedAt: Date?
    var followUpAt: Date?
    var snoozedUntil: Date?

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        deadline: Date? = nil,
        contact: String = "",
        createdAt: Date = Date(),
        done: Bool = false,
        pinned: Bool = false,
        completedAt: Date? = nil,
        followUpAt: Date? = nil,
        snoozedUntil: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.deadline = deadline
        self.contact = contact
        self.createdAt = createdAt
        self.done = done
        self.pinned = !done && pinned
        self.completedAt = done ? completedAt : nil
        self.followUpAt = done ? nil : followUpAt
        self.snoozedUntil = done ? nil : snoozedUntil
    }

    // MARK: - 兼容旧数据文件

    /// 旧数据缺少 notes / pinned 等后加字段时使用缺省值，
    /// 保证旧 todos.json 直接可用（version 仍为 1，新增字段向后兼容）。
    private enum CodingKeys: String, CodingKey {
        case id, title, notes, deadline, contact, createdAt, done, pinned, completedAt, followUpAt, snoozedUntil
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        deadline = try c.decodeIfPresent(Date.self, forKey: .deadline)
        contact = try c.decodeIfPresent(String.self, forKey: .contact) ?? ""
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        done = try c.decode(Bool.self, forKey: .done)
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        followUpAt = try c.decodeIfPresent(Date.self, forKey: .followUpAt)
        snoozedUntil = try c.decodeIfPresent(Date.self, forKey: .snoozedUntil)
        if done {
            pinned = false
            followUpAt = nil
            snoozedUntil = nil
        }
    }

    // 跟进与截止独立排期，先到的时间决定列表和菜单栏的紧急度。
    var nextAction: Date? {
        [deadline, followUpAt].compactMap { $0 }.min()
    }

    func rank(now: Date = Date()) -> Int {
        if done { return 4 }
        guard let date = nextAction else { return 3 }
        if date < now { return 0 }
        if Calendar.current.isDate(date, inSameDayAs: now) { return 1 }
        return 2
    }

    func isToday(_ now: Date) -> Bool {
        !done && (pinned || rank(now: now) < 2)
    }

    static func ordered(_ a: Todo, _ b: Todo) -> Bool {
        if a.done != b.done { return !a.done }
        if a.done {
            let lhs = a.completedAt ?? .distantPast
            let rhs = b.completedAt ?? .distantPast
            if lhs != rhs { return lhs > rhs }
        } else {
            if a.pinned != b.pinned { return a.pinned }
            let lhs = a.nextAction ?? .distantFuture
            let rhs = b.nextAction ?? .distantFuture
            if lhs != rhs { return lhs < rhs }
        }
        if a.createdAt != b.createdAt { return a.createdAt > b.createdAt }
        return a.id.uuidString < b.id.uuidString
    }
}

/// 统一的日期格式
enum Formatters {
    static func relative(_ date: Date, now: Date, showsWeekday: Bool = false) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "zh_CN")))
        let weekday = showsWeekday ? shortWeekday.string(from: date) + " " : ""
        switch days {
        case 0: return showsWeekday ? "今天 " + weekday + time : time
        case 1: return "明天 " + weekday + time
        case -1: return "昨天 " + weekday + time
        default: return showsWeekday ? shortDateTimeWithWeekday.string(from: date) : shortDateTime.string(from: date)
        }
    }

    private static let shortWeekday: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    /// “全部”视图的日期：12-24 周四 09:00
    private static let shortDateTimeWithWeekday: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd EEE HH:mm"
        return f
    }()

    /// 行内短格式：10-20 18:00
    static let shortDateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    /// 悬停详情完整格式：2025-10-20 18:00
    static let fullDateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()
}
