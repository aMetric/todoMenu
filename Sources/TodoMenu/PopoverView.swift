import AppKit
import SwiftUI

struct PopoverView: View {
    @EnvironmentObject private var store: TodoStore
    @State private var scope: TaskScope = .today
    @State private var searchText = ""
    @State private var searching = false
    @FocusState private var searchFocused: Bool
    @State private var adding = false
    @State private var expanded = false
    @AppStorage("todoMenu.compactRows") private var compactRows = false
    @AppStorage("todoMenu.showPins") private var showPins = true
    @State private var editing: Todo?
    @State private var waiting: Todo?
    @State private var followDate = Date()
    @State private var now = Shot.isActive ? Shot.referenceDate : Date()
    @State private var copied = false
    @State private var revealedID: UUID?
    private var rowHeight: CGFloat { compactRows ? 40 : 49 }
    private let headerHeight: CGFloat = 26
    private var showingList: Bool { editing == nil && !expanded }
    @State private var shortcut = GlobalHotKey.selection
    @AppStorage(MenuDisplay.key) private var display: MenuDisplay = .urgent

    private var inList: Bool { !adding && editing == nil && waiting == nil }
    private var hasQuery: Bool { !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            if let message = store.errorMessage {
                HStack {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                    Spacer()
                    Button { store.errorMessage = nil } label: { Image(systemName: "xmark") }
                        .buttonStyle(.plain)
                }
                .padding(12)
                .background(Color.orange.opacity(0.14))
            }
            if let waiting {
                followEditor(waiting)
            } else {
                if showingList {
                    header
                    Divider()
                }
                if adding || editing != nil {
                    TodoFormView(editing: editing, expanded: $expanded) { saved in
                        if let saved { reveal(saved) }
                        closeForm()
                    }
                    if showingList { Divider() }
                }
                if showingList {
                    list
                    Divider()
                    footer
                }
            }
        }
        .frame(width: 364)
        .background(Color(nsColor: .controlBackgroundColor))
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .popoverSizeDidChange, object: nil)
            }
        }
        .onAppear { refreshClock() }
        .onReceive(NotificationCenter.default.publisher(for: .clockChanged)) { _ in refreshClock() }
        .onReceive(NotificationCenter.default.publisher(for: .revealTodo)) { notification in
            if inList, let item = notification.object as? Todo { reveal(item) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openAddForm)) { _ in
            if inList { beginAdd() }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.openForm)) { _ in
            if SelfTest.isEnabled || Shot.isActive { beginAdd() }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.closeForm)) { _ in
            if SelfTest.isEnabled || Shot.isActive { closeForm() }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.editFirstRow)) { note in
            if SelfTest.isEnabled || Shot.isActive { editing = note.object as? Todo }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.showAll)) { _ in
            if SelfTest.isEnabled || Shot.isActive { scope = .active }
        }
    }

    private func beginAdd() {
        searching = false
        searchText = ""
        adding = true
    }

    private func closeForm() {
        adding = false
        editing = nil
        expanded = false
    }

    private func refreshClock() {
        now = Shot.isActive ? Shot.referenceDate : Date()
    }

    private func reveal(_ item: Todo) {
        refreshClock()
        searching = false
        searchText = ""
        revealedID = item.id
        if item.done { scope = .finished }
        else if scope != .active { scope = item.isToday(now) ? .today : .active }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if searching {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索全部名称、明细和对接人", text: $searchText)
                    .textFieldStyle(.plain).focused($searchFocused)
                Button {
                    searchText = ""
                    searching = false
                } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .keyboardShortcut(.cancelAction)
            } else {
                Picker("待办视图", selection: $scope) {
                    ForEach(TaskScope.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 194)
                Spacer()
                Button {
                    searching = true
                    DispatchQueue.main.async { searchFocused = true }
                } label: {
                    Image(systemName: "magnifyingglass").font(.system(size: 15)).foregroundStyle(.secondary)
                }
                .help("搜索全部事项 ⌘F")
                .keyboardShortcut("f")
                .disabled(adding)
            }
            Button { beginAdd() } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 25, height: 25).background(.tint, in: Circle())
            }
            .help("快速添加 ⌘N")
            .keyboardShortcut("n")
            .disabled(adding)
        }
        .padding(.horizontal, 16)
        .frame(height: 55)
        .buttonStyle(.plain)
    }

    @ViewBuilder private var list: some View {
        // 捕获同一次刷新的时间，延迟创建的行和分组共用同一个参考值。
        let reference = now
        let groups = TaskSection.groups(store.filtered(searchText), scope: scope, searching: hasQuery, now: reference)
        if groups.isEmpty {
            emptyState
        } else {
            let height = groups.reduce(CGFloat(12)) { sum, group in
                sum + (group.showsHeader ? headerHeight : 0) + rowHeight * CGFloat(group.items.count)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(groups) { group in
                            if group.showsHeader {
                                HStack(spacing: 7) {
                                    Text(group.id).fontWeight(.semibold)
                                    Text("\(group.items.count)").monospacedDigit()
                                    Rectangle().fill(.quaternary).frame(height: 1)
                                }
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.top, 5)
                                .frame(height: headerHeight)
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(.isHeader)
                            }
                            ForEach(group.items) { todo in
                                TodoRowView(todo: todo, now: reference, showPin: showPins, showsWeekday: scope == .active, onEdit: { editing = $0 },
                                            onFollowUp: setFollowUp, onCustomDate: { target in
                                    followDate = target.followUpAt.flatMap { $0 > now ? $0 : nil } ?? TimePreset.tomorrow.date()
                                    waiting = target
                                })
                                .frame(height: rowHeight)
                                .disabled(adding)
                                .id(todo.id)
                                .background(todo.id == revealedID ? Color.accentColor.opacity(0.09) : .clear,
                                            in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 9)
                }
                .frame(height: min(height, 348))
                .onAppear { scrollToSaved(proxy) }
                .onChange(of: revealedID) { _, _ in scrollToSaved(proxy) }
            }
            .id(scope)
        }
    }

    private func scrollToSaved(_ proxy: ScrollViewProxy) {
        guard let target = revealedID else { return }
        DispatchQueue.main.async { proxy.scrollTo(target, anchor: .center) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if revealedID == target { revealedID = nil }
        }
    }

    private var emptyState: some View {
        let other = scope == .today && store.todos.contains { !$0.done }
        return VStack(spacing: 9) {
            Image(systemName: hasQuery ? "magnifyingglass" : "checkmark.circle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
            Text(hasQuery ? "没有找到匹配的事项" : scope == .finished ? "暂无完成记录"
                 : scope == .today ? "今天没有待处理的事项" : "没有待办了")
                .font(.headline)
            if other && !hasQuery {
                Button("查看全部待办") { scope = .active }.buttonStyle(.link)
            } else if !searching && scope != .finished {
                Text("按 ⌘N 快速添加一条待办").font(.callout).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 166)
    }

    private func setFollowUp(_ item: Todo, _ date: Date?) {
        store.followUp(item.id, at: date)
        if let updated = store.todos.first(where: { $0.id == item.id }) { reveal(updated) }
    }

    private func followEditor(_ item: Todo) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("等待回复", systemImage: "bubble.left.and.bubble.right").font(.headline)
            Text(item.title).lineLimit(2)
            DatePicker("跟进时间", selection: $followDate, in: now..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.compact)
            HStack {
                Spacer()
                Button("取消") { waiting = nil }.keyboardShortcut(.cancelAction)
                Button("安排跟进") { setFollowUp(item, followDate); waiting = nil }
                    .keyboardShortcut(.defaultAction)
                    .disabled(followDate <= now)
            }
        }.padding(16)
    }

    private var footer: some View {
        let finished = store.todos.filter { $0.completedAt.map { Calendar.current.isDate($0, inSameDayAs: now) } == true }.count
        let active = store.todos.filter { !$0.done }.count
        return HStack(spacing: 8) {
            if let action = store.undoAction {
                Text(action.label).lineLimit(1).truncationMode(.middle)
                Button("撤销") { store.undo() }.foregroundStyle(.tint).keyboardShortcut("z").fixedSize()
            } else if scope == .finished && !searching {
                let report = TaskSection.report(store.todos, now: now)
                Button {
                    NSPasteboard.general.clearContents()
                    copied = NSPasteboard.general.setString(report, forType: .string)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                } label: {
                    Label(copied ? "已复制" : "复制本周工作记录", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .disabled(report.isEmpty)
            } else {
                Label("今天完成 \(finished) 项", systemImage: "checkmark.circle")
                Text("·")
                Text("待办 \(active) 项")
            }
            Spacer()
            settings
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.system(size: 12))
        .frame(height: 40)
        .padding(.horizontal, 16)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.76))
    }

    private var settings: some View {
        Menu {
            Toggle("紧凑行距", isOn: $compactRows)
            Toggle("显示置顶图钉", isOn: $showPins)
            Divider()
            Picker("菜单栏显示", selection: $display) {
                ForEach(MenuDisplay.allCases, id: \.self) { style in Text(style.rawValue).tag(style) }
            }.pickerStyle(.menu)
            Picker("全局快速添加", selection: $shortcut) {
                ForEach(HotKeyChoice.allCases, id: \.self) { option in Text(option.rawValue).tag(option) }
            }.pickerStyle(.menu)
            Toggle("登录时启动", isOn: Binding(get: { LaunchAtLogin.isEnabled }, set: { _ in _ = LaunchAtLogin.toggle() }))
            Divider()
            Button("退出 TodoMenu") { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "gearshape").font(.system(size: 14))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("设置与退出")
        .onChange(of: display) { _, _ in NotificationCenter.default.post(name: .displayChanged, object: nil) }
        .onChange(of: shortcut) { _, choice in
            GlobalHotKey.selection = choice
            if !GlobalHotKey.shared.syncRegistration(), choice != .off && !SelfTest.isEnabled && !Shot.isActive {
                store.errorMessage = "快捷键被占用，请在设置中选择其他组合。"
                shortcut = .off
            }
        }
    }
}
