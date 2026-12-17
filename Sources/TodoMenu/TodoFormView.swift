import SwiftUI

struct TodoFormView: View {
    @EnvironmentObject private var store: TodoStore
    let editing: Todo?
    @Binding var expanded: Bool
    let onDone: (Todo?) -> Void

    @FocusState private var focusTitle: Bool
    @State private var title = ""
    @State private var contact = ""
    @State private var notes = ""
    @State private var deadline: Date?
    @State private var recognize = true
    @State private var reference = Date()

    private var parsed: QuickEntry { QuickEntry(title, now: reference, parse: !expanded) }
    private var entry: QuickEntry {
        if !expanded && recognize { return parsed }
        var raw = QuickEntry(title, now: reference, parse: false)
        raw.deadline = deadline
        raw.contact = contact
        return raw
    }
    private var hasMatch: Bool {
        !expanded && (parsed.deadline != nil || !parsed.contact.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: expanded ? 13 : 9) {
            if expanded {
                HStack {
                    Label(editing == nil ? "新增待办" : "编辑待办", systemImage: editing == nil ? "plus.circle" : "pencil")
                        .font(.headline)
                    Spacer()
                    Button("取消") { onDone(nil) }
                        .keyboardShortcut(.cancelAction)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                TextField(expanded ? "待办名称" : "明天下午3点 找@张三 确认文档", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .focused($focusTitle)
                    .onChange(of: title) { _, _ in reference = Date() }
                if !expanded {
                    submitButton
                    Button { onDone(nil) } label: {
                        Image(systemName: "xmark").foregroundStyle(.secondary).frame(width: 18, height: 24)
                    }
                    .keyboardShortcut(.cancelAction)
                    .buttonStyle(.plain)
                    .help("取消添加")
                }
            }

            if hasMatch {
                HStack(spacing: 8) {
                    if let date = parsed.deadline {
                        Label(Formatters.relative(date, now: reference), systemImage: "calendar")
                            .fixedSize()
                    }
                    if !parsed.contact.isEmpty {
                        Label(parsed.contact, systemImage: "person")
                            .lineLimit(1)
                    }
                    Spacer()
                    Toggle("自动识别", isOn: $recognize)
                        .toggleStyle(.checkbox).fixedSize()
                }
                .foregroundStyle(recognize ? Color.accentColor : Color.secondary)
                .font(.callout)
                if recognize {
                    Text("将保存为「\(parsed.title)」")
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            if expanded {
                HStack {
                    Toggle("截止", isOn: Binding(get: { deadline != nil }, set: {
                        deadline = $0 ? TimePreset.tomorrow.date() : nil
                    }))
                    if let selected = deadline {
                        DatePicker("截止时间", selection: Binding(
                            get: { deadline ?? selected }, set: { deadline = $0 }
                        ), displayedComponents: [.date, .hourAndMinute])
                        .datePickerStyle(.compact)
                        .labelsHidden()
                    }
                    Spacer(minLength: 0)
                    presets
                }
                TextField("对接人（选填）", text: $contact)
                TextField("明细、会议要点或原话…", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
            }

            if expanded { Divider() }
            HStack(spacing: 14) {
                if !expanded {
                    presets
                    Button { expand() } label: { Label("更多选项", systemImage: "slider.horizontal.3") }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if expanded { submitButton }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, expanded ? 16 : 11)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.76))
        .onAppear {
            if let editing {
                title = editing.title
                deadline = editing.deadline
                contact = editing.contact
                notes = editing.notes
                expanded = true
            }
            DispatchQueue.main.async { focusTitle = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.toggleNotes)) { _ in
            if SelfTest.isEnabled || Shot.isActive { expand() }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.saveForm)) { _ in
            if SelfTest.isEnabled || Shot.isActive { submit() }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.setFormTitle)) { note in
            if SelfTest.isEnabled || Shot.isActive, let value = note.object as? String { title = value }
        }
        .onReceive(NotificationCenter.default.publisher(for: SelfTest.toggleDeadline)) { _ in
            if SelfTest.isEnabled || Shot.isActive { expand(); deadline = TimePreset.tomorrow.date() }
        }
    }

    private var submitButton: some View {
        Button(editing == nil ? "添加" : "保存", action: submit)
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(entry.title.isEmpty)
    }

    private var presets: some View {
        Menu {
            ForEach(TimePreset.allCases, id: \.self) { preset in
                if preset.date() > Date() {
                    Button(preset.rawValue) { expand(); deadline = preset.date() }
                }
            }
            Button("自定义…") {
                expand()
                if deadline == nil { deadline = TimePreset.tomorrow.date() }
            }
        } label: {
            Label(expanded ? "预设" : "截止时间", systemImage: "calendar.badge.clock")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func expand() {
        guard !expanded else { return }
        let result = entry
        title = result.title
        contact = result.contact
        deadline = result.deadline
        expanded = true
    }

    private func submit() {
        let result = entry
        guard !result.title.isEmpty else { return }
        let saved: Todo?
        if let editing {
            saved = store.update(editing.id, title: result.title, notes: notes,
                                 deadline: result.deadline, contact: result.contact)
        } else {
            saved = store.add(title: result.title, notes: notes,
                              deadline: result.deadline, contact: result.contact)
        }
        if let saved { onDone(saved) }
    }
}
