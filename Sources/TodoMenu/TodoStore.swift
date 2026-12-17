import Foundation
import Combine

/// 写入成功后再发布变更，避免界面、磁盘和通知三者不同步。
final class TodoStore: NSObject, ObservableObject {
    @Published private(set) var todos: [Todo] = []
    @Published private(set) var undoAction: UndoAction?
    @Published var errorMessage: String?

    struct UndoAction {
        let previous: Todo
        let deleted: Bool
        var label: String {
            let verb = deleted ? "已删除" : previous.done ? "已恢复" : "已完成"
            return "\(verb)「\(previous.title)」"
        }
    }

    private let fileURL: URL
    private(set) var canWrite = true
    private var backupBeforeWrite = false
    private var expiration: DispatchWorkItem?
    private static let currentVersion = 2

    private struct TodoFile: Codable {
        var version: Int
        var todos: [Todo]
    }

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!.appendingPathComponent("TodoMenu/todos.json")
        super.init()
        load()
    }

    func filtered(_ query: String) -> [Todo] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return todos.filter { todo in
            q.isEmpty || [todo.title, todo.notes, todo.contact].contains { $0.localizedCaseInsensitiveContains(q) }
        }.sorted(by: Todo.ordered)
    }

    @discardableResult
    func add(title: String, notes: String, deadline: Date?, contact: String) -> Todo? {
        let todo = Todo(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                        notes: notes, deadline: deadline,
                        contact: contact.trimmingCharacters(in: .whitespacesAndNewlines))
        return save(todos + [todo]) ? todo : nil
    }

    @discardableResult
    func update(_ id: UUID, title: String, notes: String, deadline: Date?, contact: String) -> Todo? {
        change(id) { todo in
            todo.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
            todo.notes = notes
            todo.deadline = deadline
            todo.contact = contact.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    func snooze(_ id: UUID, at date: Date?) {
        change(id) { $0.snoozedUntil = date }
    }

    func followUp(_ id: UUID, at date: Date?) {
        change(id) { $0.followUpAt = date }
    }

    func toggleDone(_ id: UUID, now: Date = Date()) {
        change(id, undoable: true) { todo in
            todo.done.toggle()
            todo.completedAt = todo.done ? now : nil
            todo.pinned = false
            todo.followUpAt = nil
            todo.snoozedUntil = nil
        }
    }

    func togglePin(_ id: UUID) {
        change(id) { $0.pinned.toggle() }
    }

    @discardableResult
    private func change(_ id: UUID, undoable: Bool = false, _ modify: (inout Todo) -> Void) -> Todo? {
        guard let i = todos.firstIndex(where: { $0.id == id }) else { return nil }
        let previous = todos[i]
        var next = todos
        modify(&next[i])
        if next[i].done {
            next[i].pinned = false
            next[i].followUpAt = nil
            next[i].snoozedUntil = nil
        }
        guard save(next) else { return nil }
        if undoable {
            offerUndo(previous, deleted: false)
        } else if undoAction?.previous.id == id {
            expireUndo()
        }
        return next[i]
    }

    func delete(_ id: UUID) {
        guard let previous = todos.first(where: { $0.id == id }),
              save(todos.filter { $0.id != id }) else { return }
        offerUndo(previous, deleted: true)
    }

    private func offerUndo(_ previous: Todo, deleted: Bool) {
        expiration?.cancel()
        undoAction = UndoAction(previous: previous, deleted: deleted)
        let work = DispatchWorkItem { [weak self] in self?.expireUndo() }
        expiration = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: work)
    }

    func expireUndo() {
        expiration?.cancel()
        expiration = nil
        undoAction = nil
    }

    func undo() {
        guard let action = undoAction else { return }
        var next = todos
        if action.deleted {
            next.append(action.previous)
        } else if let index = next.firstIndex(where: { $0.id == action.previous.id }) {
            next[index] = action.previous
        }
        if save(next) { expireUndo() }
    }

    private func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            let data = try Data(contentsOf: fileURL)
            let file = try decoder.decode(TodoFile.self, from: data)
            guard file.version <= Self.currentVersion else {
                canWrite = false
                errorMessage = "数据由更新版本创建，请升级后打开。"
                return
            }
            backupBeforeWrite = file.version < Self.currentVersion
            todos = file.todos
        } catch CocoaError.fileReadNoSuchFile {
            return
        } catch is DecodingError {
            let backup = fileURL.appendingPathExtension("bak-\(Int(Date().timeIntervalSince1970))")
            do {
                try FileManager.default.moveItem(at: fileURL, to: backup)
                errorMessage = "数据格式异常，已备份为 \(backup.lastPathComponent)"
            } catch {
                canWrite = false
                errorMessage = "原文件无法读取或备份，已暂停写入。"
            }
        } catch {
            canWrite = false
            errorMessage = "读取失败，已暂停写入。\(error.localizedDescription)"
        }
    }

    private func save(_ next: [Todo]) -> Bool {
        guard canWrite else {
            errorMessage = "无法写入，请检查数据文件后重启应用。"
            return false
        }
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(TodoFile(version: Self.currentVersion, todos: next))
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            if backupBeforeWrite {
                let backup = fileURL.appendingPathExtension("v1.bak")
                if !FileManager.default.fileExists(atPath: backup.path) {
                    try FileManager.default.copyItem(at: fileURL, to: backup)
                }
                backupBeforeWrite = false
            }
            try data.write(to: fileURL, options: .atomic)
            todos = next
            errorMessage = nil
            NotificationCenter.default.post(name: .todosDidChange, object: self)
            return true
        } catch {
            errorMessage = "未保存。\(error.localizedDescription)"
            return false
        }
    }
}
