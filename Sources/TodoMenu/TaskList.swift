import Foundation

enum TaskScope: String, CaseIterable {
    case today = "今天"
    case active = "全部"
    case finished = "已完成"
}

struct TaskSection: Identifiable {
    let id: String
    var showsHeader: Bool { id != "置顶" }
    var items: [Todo]

    static func groups(_ items: [Todo], scope: TaskScope, searching: Bool, now: Date) -> [TaskSection] {
        let calendar = Calendar.current
        var result: [TaskSection] = []
        func group(for item: Todo) -> String {
            if item.done {
                guard let completed = item.completedAt else { return "更早完成" }
                let day = calendar.startOfDay(for: completed)
                let distance = calendar.dateComponents([.day], from: day, to: calendar.startOfDay(for: now)).day
                let label = distance == 0 ? "今天完成" : distance == 1 ? "昨天完成"
                    : completed.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))
                return label
            }
            if item.pinned { return "置顶" }
            // 截止和跟进按同一条时间线呈现，不打断今天的先后顺序。
            switch item.rank(now: now) {
            case 0: return "已逾期"
            case 1: return "今天"
            case 2: return "接下来"
            default: return "未排期"
            }
        }

        for item in items {
            if !searching {
                switch scope {
                case .today where !item.isToday(now): continue
                case .active where item.done: continue
                case .finished where !item.done: continue
                default: break
                }
            }
            let title = group(for: item)
            if let index = result.lastIndex(where: { $0.id == title }) {
                result[index].items.append(item)
            } else {
                result.append(TaskSection(id: title, items: [item]))
            }
        }
        return result
    }

    /// 周一至周日，以实际完成时间归档。旧数据没有完成时间，不计入本周。
    static func report(_ todos: [Todo], now: Date) -> String {
        var cal = Calendar.current
        cal.firstWeekday = 2
        guard let week = cal.dateInterval(of: .weekOfYear, for: now) else { return "" }
        let items = todos.filter { todo in
            guard todo.done, let date = todo.completedAt else { return false }
            return date >= week.start && date <= now
        }.sorted(by: Todo.ordered)
        guard !items.isEmpty else { return "" }
        let days = Dictionary(grouping: items) { cal.startOfDay(for: $0.completedAt!) }
        var lines = ["## 本周完成（\(items.count) 项）"]
        for day in days.keys.sorted(by: >) {
            let date = day.formatted(.dateTime.month().day().weekday().locale(Locale(identifier: "zh_CN")))
            lines.append("\n### \(date)")
            for todo in days[day] ?? [] { lines.append("- \(todo.title)") }
        }
        return lines.joined(separator: "\n")
    }
}

enum MenuDisplay: String, CaseIterable {
    case urgent = "仅提示逾期"
    case minimal = "仅图标"
    case today = "今日数量"
    case next = "下一项标题"
    case timer = "倒计时"
    static let key = "todoMenu.menuDisplay"

    func status(for todos: [Todo], at now: Date) -> (icon: String, text: String) {
        let active = todos.filter { !$0.done }
        let overdue = active.filter { $0.rank(now: now) == 0 }.count
        let normal = ("checkmark.circle", "")
        let urgent = ("exclamationmark.circle.fill", "\(overdue)")
        switch self {
        case .minimal: return normal
        case .urgent: return overdue > 0 ? urgent : normal
        case .today:
            return ("checkmark.circle", String(active.filter { $0.isToday(now) }.count))
        case .next, .timer:
            if overdue > 0 { return urgent }
            guard let next = active.filter({ $0.nextAction != nil }).min(by: {
                ($0.nextAction ?? .distantFuture) < ($1.nextAction ?? .distantFuture)
            }), let time = next.nextAction else { return normal }
            if self == .next {
                let title = String(next.title.prefix(12)) + (next.title.count > 12 ? "…" : "")
                return ("clock", "\(Formatters.relative(time, now: now)) \(title)")
            }
            let mins = Int(ceil(time.timeIntervalSince(now) / 60))
            let countdown = mins < 60 ? "\(max(1, mins))m" : "\(mins / 60)h \(mins % 60)m"
            return ("clock", countdown)
        }
    }
}
