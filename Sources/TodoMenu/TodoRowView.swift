import SwiftUI

struct TodoRowView: View {
    @EnvironmentObject private var store: TodoStore
    let todo: Todo
    let now: Date
    let showPin: Bool
    let showsWeekday: Bool
    let onEdit: (Todo) -> Void
    let onFollowUp: (Todo, Date?) -> Void
    let onCustomDate: (Todo) -> Void

    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme

    private var displayTime: Date? { todo.done ? todo.completedAt : todo.nextAction }
    private var overdue: Bool { !todo.done && todo.rank(now: now) == 0 }
    private var overdueColor: Color {
        scheme == .dark ? Color(red: 1, green: 0.53, blue: 0.49) : Color(red: 0.76, green: 0.21, blue: 0.19)
    }

    var body: some View {
        HStack(spacing: 6) {
            Button { store.toggleDone(todo.id) } label: {
                Image(systemName: todo.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(todo.done ? Color.green : Color.secondary.opacity(0.78))
                    .frame(width: 28, height: 32)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(todo.done ? "恢复待办" : "标记完成")
            .help(todo.done ? "恢复待办" : "标记完成")

            Button { onEdit(todo) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(todo.title)
                            .font(.system(size: 14, weight: .medium))
                            .strikethrough(todo.done)
                            .foregroundStyle(todo.done ? .secondary : .primary)
                            .lineLimit(1)
                        if todo.pinned && showPin {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.tint)
                                .accessibilityLabel("置顶")
                        }
                    }
                    if !todo.done, let info = detail {
                        HStack(spacing: 4) {
                            Image(systemName: todo.followUpAt != nil ? "bubble.left" : "bell")
                                .font(.system(size: 10))
                            Text(info).lineLimit(1)
                        }
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 33, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint("编辑待办")
            .help(tooltip)

            if let date = displayTime {
                HStack(spacing: 4) {
                    if overdue {
                        Image(systemName: "exclamationmark.circle").font(.system(size: 11))
                            .accessibilityLabel("已逾期")
                    }
                    Text(Formatters.relative(date, now: now, showsWeekday: showsWeekday))
                        .font(.system(size: 12).monospacedDigit())
                }
                .foregroundStyle(overdue ? overdueColor : Color.secondary)
                .fixedSize()
                .help(tooltip)
            }
            // 始终保留菜单的宽度，鼠标移入时只改变可见性。
            Menu { actions } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 22, height: 28)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .foregroundStyle(.secondary)
            .opacity(hovering ? 1 : 0)
            .accessibilityLabel("更多操作")
            .help("更多操作")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .background(hovering ? Color.primary.opacity(0.045) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .onHover { hovering = $0 && enabled }
        .contextMenu { actions }
    }

    // 右侧只显示最近的行动时间，另一项排期保留在副标题和完整详情里。
    private var detail: String? {
        if let follow = todo.followUpAt {
            let name = todo.contact.isEmpty ? "等待回复" : "等\(todo.contact)回复"
            if follow == todo.nextAction {
                if let deadline = todo.deadline {
                    return "跟进 · \(Formatters.relative(deadline, now: now, showsWeekday: showsWeekday)) 截止"
                }
                return "\(name) · 跟进"
            }
            return "\(name) · \(Formatters.relative(follow, now: now, showsWeekday: showsWeekday)) 跟进"
        }
        if let snooze = todo.snoozedUntil, snooze > now {
            return "\(Formatters.relative(snooze, now: now, showsWeekday: showsWeekday)) 再提醒"
        }
        return nil
    }

    @ViewBuilder private var reminders: some View {
        if todo.followUpAt != nil {
            Button("已收到回复，继续处理") { onFollowUp(todo, nil) }
        }
        Menu(todo.followUpAt == nil ? "等待回复" : "更改跟进时间") {
            Button("2 小时后跟进") { onFollowUp(todo, Date().addingTimeInterval(7200)) }
            Button("明天 9:00 跟进") { onFollowUp(todo, TimePreset.tomorrow.date()) }
            Button("自定义时间…") { onCustomDate(todo) }
        }
        Menu("稍后提醒") {
            Button("10 分钟后") { store.snooze(todo.id, at: Date().addingTimeInterval(600)) }
            Button("1 小时后") { store.snooze(todo.id, at: TimePreset.later.date()) }
            Button("明天 9:00") { store.snooze(todo.id, at: TimePreset.tomorrow.date()) }
            if let snooze = todo.snoozedUntil, snooze > now {
                Button("取消稍后提醒") { store.snooze(todo.id, at: nil) }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        Button(todo.done ? "恢复待办" : "标记完成") { store.toggleDone(todo.id) }
        Button("编辑…") { onEdit(todo) }
        if !todo.done {
            Button(todo.pinned ? "取消置顶" : "置顶") { store.togglePin(todo.id) }
            Divider()
            reminders
        }
        Divider()
        Button("删除", role: .destructive) { store.delete(todo.id) }
    }

    private var tooltip: String {
        var lines = [todo.title]
        if !todo.notes.isEmpty { lines.append(todo.notes) }
        if !todo.contact.isEmpty { lines.append("对接人：\(todo.contact)") }
        let formatter = Formatters.fullDateTime
        if let date = todo.deadline { lines.append("截止：\(formatter.string(from: date))") }
        if let date = todo.followUpAt { lines.append("跟进：\(formatter.string(from: date))") }
        if let date = todo.snoozedUntil, date > now { lines.append("再提醒：\(formatter.string(from: date))") }
        if let date = todo.completedAt { lines.append("完成：\(formatter.string(from: date))") }
        lines.append("创建：\(formatter.string(from: todo.createdAt))")
        return lines.joined(separator: "\n")
    }
}
