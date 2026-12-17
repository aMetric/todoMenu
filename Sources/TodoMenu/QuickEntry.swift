import Foundation

/// 只解析开头的时间和一个独立的 @对接人，原始输入保留在编辑框供用户确认。
struct QuickEntry: Equatable {
    var title: String
    var contact = ""
    var deadline: Date?

    private static let relative = try! NSRegularExpression(
        pattern: #"^([1-9][0-9]{0,3})\s*(分钟|小时|天)后\s*(?:提醒我)?"#
    )
    private static let absolute = try! NSRegularExpression(
        pattern: #"^(今天|明天|后天|下?周[一二三四五六日天])?\s*(凌晨|早上|上午|中午|下午|傍晚|晚上)?\s*(?:(下班前?)|([0-9]{1,2})(?:[:：]([0-9]{2})(?![0-9])|点(半|[0-9]{1,2}分?)?(?![0-9])))(?:\s*提醒我)?"#
    )
    private static let dayOnly = try! NSRegularExpression(
        pattern: #"^(今天|明天|后天|下?周[一二三四五六日天])(?!(?:\s*)(?:[0-9]|凌晨|早上|上午|中午|下午|傍晚|晚上))\s*(?:提醒我)?"#
    )
    private static let mention = try! NSRegularExpression(
        pattern: #"(^|\s|找|问|给|和|跟|向|与|请|催)[@＠]([\p{L}\p{N}_-]{1,30}?)(?=$|[\s，。,:：、]|确认|对接|沟通|讨论|提交|发送|回复|核对|开会)"#
    )

    init(_ raw: String, now: Date, calendar: Calendar = .current, parse: Bool = true) {
        let input = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        title = input
        guard parse else { return }
        if let (date, length) = Self.time(in: input, now: now, calendar: calendar) {
            deadline = date
            title = (input as NSString).substring(from: length)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let text = title as NSString
        if let m = Self.mention.firstMatch(in: title, range: NSRange(location: 0, length: text.length)) {
            contact = text.substring(with: m.range(at: 2))
            let prefix = text.substring(with: m.range(at: 1))
            let suffix = text.substring(from: NSMaxRange(m.range)).trimmingCharacters(in: .whitespaces)
            let before = text.substring(to: m.range.location)
            let inline = !prefix.trimmingCharacters(in: .whitespaces).isEmpty
            let replacement = inline ? prefix + contact : (before.isEmpty || suffix.isEmpty ? "" : " ")
            title = (before + replacement + suffix).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        // 只有日期或名字时，原文就是任务，不能悄悄保存一条空标题。
        if title.isEmpty {
            title = input
            contact = ""
            deadline = nil
        }
    }

    private static func time(in input: String, now: Date, calendar: Calendar) -> (Date, Int)? {
        let text = input as NSString
        let range = NSRange(location: 0, length: text.length)
        if let match = relative.firstMatch(in: input, range: range),
           let amount = Int(text.substring(with: match.range(at: 1))) {
            let unit = text.substring(with: match.range(at: 2))
            let component: Calendar.Component = unit == "天" ? .day : unit == "小时" ? .hour : .minute
            guard let date = calendar.date(byAdding: component, value: amount, to: now) else { return nil }
            return (date, match.range.length)
        }
        guard let m = absolute.firstMatch(in: input, range: range)
                ?? dayOnly.firstMatch(in: input, range: range) else { return nil }
        func group(_ n: Int) -> String {
            guard n < m.numberOfRanges else { return "" }
            let r = m.range(at: n)
            return r.location == NSNotFound ? "" : text.substring(with: r)
        }
        let day = group(1), period = group(2)
        var hour = Int(group(4)) ?? 18
        let minute = group(6) == "半" ? 30 : Int((group(5) + group(6)).replacingOccurrences(of: "分", with: "")) ?? 0
        guard hour < 24, minute < 60 else { return nil }
        if ["下午", "晚上", "傍晚"].contains(period), hour < 12 { hour += 12 }
        if period == "中午", hour < 6 { hour += 12 }
        if ["凌晨", "上午", "早上"].contains(period), hour == 12 { hour = 0 }

        var offset = day == "明天" ? 1 : day == "后天" ? 2 : 0
        if day.contains("周"), let weekday = day.last {
            let target = Array("一二三四五六日").firstIndex(of: weekday) ?? 6
            let today = (calendar.component(.weekday, from: now) + 5) % 7
            offset = target - today
            if day.hasPrefix("下") || offset < 0 { offset += 7 }
        }
        guard let base = calendar.date(byAdding: .day, value: offset, to: now),
              var date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base) else { return nil }
        if date <= now, day.isEmpty || day.hasPrefix("周") {
            date = calendar.date(byAdding: .day, value: day.isEmpty ? 1 : 7, to: date) ?? date
        }
        return (date, m.range.length)
    }
}

enum TimePreset: String, CaseIterable {
    case later = "1 小时后"
    case evening = "今天 18:00"
    case tomorrow = "明天 9:00"
    case monday = "下周一 9:00"

    func date(from now: Date = Date(), calendar: Calendar = .current) -> Date {
        if self == .later { return now.addingTimeInterval(3600) }
        let offset: Int
        switch self {
        case .evening: offset = 0
        case .monday: offset = 7 - (calendar.component(.weekday, from: now) + 5) % 7
        default: offset = 1
        }
        let base = calendar.date(byAdding: .day, value: offset, to: now) ?? now
        return calendar.date(bySettingHour: self == .evening ? 18 : 9, minute: 0, second: 0, of: base) ?? base
    }
}
