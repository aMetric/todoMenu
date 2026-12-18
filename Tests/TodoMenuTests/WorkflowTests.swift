import Foundation
import Testing
@testable import TodoMenu

private func localDate(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func withFile(_ run: (URL) throws -> Void) throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try run(dir.appendingPathComponent("todos.json"))
}

@Test func parsesChineseEntry() {
    let now = localDate(17, 10) // 周四
    let item = QuickEntry("明天下午3点 找@张三 确认接口文档", now: now)
    #expect(item.title == "找张三确认接口文档")
    #expect(item.contact == "张三")
    #expect(item.deadline == localDate(18, 15))
    #expect(QuickEntry("明天上午10点开会", now: now).deadline == localDate(18, 10))
    #expect(QuickEntry("下周一提交报销单", now: now).deadline == localDate(21, 18))
    #expect(QuickEntry("周五下班前找@小王确认设计稿", now: now).contact == "小王")
    #expect(QuickEntry("周五下班前找@小王确认设计稿", now: now).deadline == localDate(18, 18))
    #expect(QuickEntry("今天中午12点半 订餐", now: now).deadline == localDate(17, 12, 30))
    #expect(QuickEntry("30分钟后提醒我看邮件", now: now).title == "看邮件")
    #expect(QuickEntry("30分钟后提醒我看邮件", now: now).deadline == localDate(17, 10, 30))
    #expect(QuickEntry("9:30 @Alice 开会", now: now).deadline == localDate(18, 9, 30))
    #expect(QuickEntry("周四9点评审", now: now).deadline == localDate(24, 9))
    #expect(QuickEntry("下周一9点开会", now: localDate(20, 23)).deadline == localDate(21, 9))
    #expect(QuickEntry("下周一9点开会", now: localDate(21, 9)).deadline == localDate(28, 9))
}

@Test func keepsLiteralTitles() {
    let now = localDate(17, 10)
    for raw in ["测试 a@company.com", "进度 10:30", "明天25:99 开会", "明天上午88点开会", "@张三", "明天9点", "TODO"] {
        let item = QuickEntry(raw, now: now)
        #expect(item.title == raw)
        #expect(item.contact.isEmpty)
        #expect(item.deadline == nil)
    }
    let raw = "明天9点 找@张三 讨论"
    let item = QuickEntry(raw, now: now, parse: false)
    #expect(item.title == raw)
    #expect(item.contact.isEmpty)
    #expect(item.deadline == nil)
}

@Test func scopesAndStatus() {
    let now = localDate(17, 10)
    let items = [
        Todo(title: "今晚", deadline: localDate(17, 18)),
        Todo(title: "明天", deadline: localDate(18, 9)),
        Todo(title: "过期", deadline: localDate(16, 8)),
        Todo(title: "置顶", deadline: localDate(18, 10), pinned: true),
        Todo(title: "午饭", deadline: localDate(17, 12)),
        Todo(title: "闲时"),
        Todo(title: "回复", followUpAt: localDate(17, 15)),
        Todo(title: "已完成", done: true, pinned: true)
    ].sorted(by: Todo.ordered)
    #expect(items.map(\.title) == ["置顶", "过期", "午饭", "回复", "今晚", "明天", "闲时", "已完成"])
    let today = TaskSection.groups(items, scope: .today, searching: false, now: now).flatMap(\.items)
    #expect(Set(today.map(\.title)) == Set(["置顶", "过期", "午饭", "回复", "今晚"]))
    #expect(today.count == 5)
    #expect(TaskSection.groups(items, scope: .active, searching: false, now: now).flatMap(\.items).count == 7)
    #expect(TaskSection.groups(items, scope: .finished, searching: false, now: now).flatMap(\.items).count == 1)
    #expect(TaskSection.groups(items, scope: .today, searching: true, now: now).flatMap(\.items).count == 8)
    #expect(MenuDisplay.urgent.status(for: items, at: now).text == "1")
    #expect(MenuDisplay.today.status(for: items, at: now).text == "5")
    #expect(MenuDisplay.minimal.status(for: items, at: now).text.isEmpty)
    #expect(MenuDisplay.next.status(for: items.filter { $0.title != "过期" }, at: now).text.contains("午饭"))
    #expect(MenuDisplay.timer.status(for: items.filter { $0.title != "过期" }, at: now).text == "2h 0m")
}

@Test func overviewDatesIncludeChineseWeekday() {
    let now = localDate(17, 10) // 周四
    #expect(Formatters.relative(localDate(17, 18), now: now, showsWeekday: true) == "今天 周四 18:00")
    #expect(Formatters.relative(localDate(18, 9), now: now, showsWeekday: true) == "明天 周五 09:00")
    #expect(Formatters.relative(localDate(16, 8), now: now, showsWeekday: true) == "昨天 周三 08:00")
    #expect(Formatters.relative(localDate(24, 9), now: now, showsWeekday: true) == "12-24 周四 09:00")
    #expect(Formatters.relative(localDate(18, 9), now: now) == "明天 09:00")
    #expect(Formatters.relative(localDate(24, 9), now: now) == "12-24 09:00")
}

@Test func undoRestoresOneItemOnly() throws {
    try withFile { url in
        let store = TodoStore(fileURL: url)
        let a = try #require(store.add(title: "A", notes: "", deadline: nil, contact: ""))
        store.togglePin(a.id)
        store.followUp(a.id, at: localDate(17, 11))
        store.snooze(a.id, at: localDate(17, 12))
        store.toggleDone(a.id, now: localDate(17, 10))
        #expect(store.todos[0].completedAt == localDate(17, 10))
        #expect(store.todos[0].pinned == false)
        #expect(store.todos[0].followUpAt == nil)
        #expect(store.todos[0].snoozedUntil == nil)
        let b = try #require(store.add(title: "B", notes: "", deadline: nil, contact: ""))
        store.undo()
        #expect(store.todos.count == 2)
        #expect(store.todos[0].pinned)
        #expect(store.todos[0].followUpAt == localDate(17, 11))
        #expect(store.todos[0].snoozedUntil == localDate(17, 12))
        store.delete(a.id)
        store.update(b.id, title: "B2", notes: "", deadline: nil, contact: "")
        store.undo()
        let reloaded = TodoStore(fileURL: url)
        #expect(reloaded.todos.count == 2)
        #expect(reloaded.todos.first(where: { $0.id == b.id })?.title == "B2")
        #expect(reloaded.todos.first(where: { $0.id == a.id })?.followUpAt == localDate(17, 11))
        store.toggleDone(a.id)
        store.toggleDone(b.id)
        store.undo()
        #expect(store.todos.first(where: { $0.id == a.id })?.done == true)
        #expect(store.todos.first(where: { $0.id == b.id })?.done == false)
    }
}

@Test func reminderLifecycle() throws {
    try withFile { url in
        let store = TodoStore(fileURL: url)
        let now = localDate(17, 10)
        let a = try #require(store.add(title: "核对", notes: "", deadline: localDate(18, 9), contact: "小王"))
        let scheduler = ReminderScheduler()
        scheduler.isMock = true
        store.followUp(a.id, at: localDate(17, 11))
        store.snooze(a.id, at: localDate(17, 12))
        scheduler.sync(todos: store.todos, now: now)
        #expect(scheduler.scheduledForTest.count == 3)
        #expect(store.todos[0].nextAction == localDate(17, 11))
        #expect(store.todos[0].deadline == localDate(18, 9))
        store.followUp(a.id, at: localDate(17, 9))
        scheduler.sync(todos: store.todos, now: now)
        scheduler.sync(todos: store.todos, now: now)
        #expect(scheduler.recordedAll.filter { $0.date == nil && $0.title.contains("小王") }.count == 1)
        store.followUp(a.id, at: nil)
        scheduler.sync(todos: store.todos, now: now)
        #expect(scheduler.scheduledForTest.count == 2)
        store.toggleDone(a.id)
        scheduler.sync(todos: store.todos, now: now)
        #expect(scheduler.scheduledForTest.isEmpty)
        store.undo()
        store.delete(a.id)
        scheduler.sync(todos: store.todos, now: now)
        #expect(scheduler.scheduledForTest.isEmpty)
    }
}

@Test func weeklyReportSkipsUnknownDatesAndPreviousSunday() {
    let items = [
        Todo(title: "周日", done: true, completedAt: localDate(13, 23)),
        Todo(title: "本周项目", done: true, completedAt: localDate(14, 0)),
        Todo(title: "旧数据", done: true),
        Todo(title: "未完成")
    ]
    let report = TaskSection.report(items, now: localDate(17, 9))
    #expect(report.contains("- 本周项目"))
    #expect(!report.contains("- 周日"))
    #expect(!report.contains("旧数据"))
    #expect(!report.contains("未完成"))
}

@Test func readAndWriteFailuresDoNotReplaceData() throws {
    try withFile { url in
        let bytes = Data(#"{"version":10,"todos":[]}"#.utf8)
        try bytes.write(to: url)
        let store = TodoStore(fileURL: url)
        #expect(store.errorMessage != nil)
        #expect(store.add(title: "A", notes: "", deadline: nil, contact: "") == nil)
        let unchanged = try Data(contentsOf: url)
        #expect(unchanged == bytes)
        let blocked = TodoStore(fileURL: url.appendingPathComponent("child"))
        #expect(blocked.add(title: "B", notes: "", deadline: nil, contact: "") == nil)
        #expect(blocked.todos.isEmpty)
        #expect(blocked.errorMessage != nil)
    }
}

@Test func upgradesLegacyFileWithoutChangingOriginalBackup() throws {
    try withFile { url in
        let original = Data("""
        {"version":1,"todos":[{
            "id":"11111111-1111-1111-1111-111111111111","title":"之前的任务",
            "createdAt":"2026-10-15T08:00:00Z","done":true,"pinned":true
        }]}
        """.utf8)
        try original.write(to: url)
        let store = TodoStore(fileURL: url)
        let task = try #require(store.todos.first)
        #expect(task.done && !task.pinned)
        #expect(task.completedAt == nil)
        let backup = url.appendingPathExtension("v1.bak")
        #expect(!FileManager.default.fileExists(atPath: backup.path))
        store.toggleDone(task.id)
        store.followUp(task.id, at: localDate(19, 12))
        let copied = try Data(contentsOf: backup)
        #expect(copied == original)
        let upgraded = TodoStore(fileURL: url)
        #expect(upgraded.todos.first?.followUpAt == localDate(19, 12))
        #expect(upgraded.todos.first?.title == "之前的任务")
    }
}

@Test func ignoresOutdatedNotificationButtons() {
    let time = localDate(17, 9)
    var task = Todo(title: "评审", followUpAt: time)
    let id = ReminderScheduler.followPrefix + task.id.uuidString
    let key = id + "|\(Int(time.timeIntervalSince1970))"
    #expect(ReminderScheduler.isCurrent(task, identifier: id, key: key))
    task.followUpAt = localDate(17, 13)
    #expect(!ReminderScheduler.isCurrent(task, identifier: id, key: key))
    task.followUpAt = nil
    #expect(!ReminderScheduler.isCurrent(task, identifier: id, key: key))
    task.followUpAt = time
    task.done = true
    #expect(!ReminderScheduler.isCurrent(task, identifier: id, key: key))
}

@Test func lightweightListMergesFollowUpsWithoutLosingChronology() {
    let now = localDate(17, 10)
    let items = [
        Todo(title: "下午截止", deadline: localDate(17, 16)),
        Todo(title: "午后跟进", deadline: localDate(18, 10), followUpAt: localDate(17, 13)),
        Todo(title: "明天置顶", deadline: localDate(18, 10), pinned: true),
        Todo(title: "上午截止", deadline: localDate(17, 11), followUpAt: localDate(17, 18)),
        Todo(title: "已过跟进时间", followUpAt: localDate(17, 8)),
        Todo(title: "已过截止时间", deadline: localDate(16, 16)),
        Todo(title: "明天跟进", followUpAt: localDate(18, 11)),
        Todo(title: "未排期")
    ].sorted(by: Todo.ordered)
    let today = TaskSection.groups(items, scope: .today, searching: false, now: now)
    #expect(today.filter(\.showsHeader).map(\.id) == ["已逾期", "今天"])
    #expect(today.flatMap(\.items).map(\.title) == ["明天置顶", "已过截止时间", "已过跟进时间", "上午截止", "午后跟进", "下午截止"])
    let all = TaskSection.groups(items, scope: .active, searching: false, now: now)
    #expect(all.filter(\.showsHeader).map(\.id) == ["已逾期", "今天", "接下来", "未排期"])
    #expect(all.flatMap(\.items) == items)
}
