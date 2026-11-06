import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var editingText: TextSetting?
    @State private var textValue = ""
    @State private var kindSheet: KindSheet?
    @State private var editingAllReminders = false

    var body: some View {
        let state = store.state
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("設定")
                    .font(.maru(26, .bold))
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                Text("登録済みのごみの日")
                    .font(.maru(16, .bold))
                    .foregroundStyle(Palette.sub)
                    .padding(.horizontal, 24)
                    .padding(.top, 18)
                    .padding(.bottom, 10)

                VStack(spacing: 0) {
                    if state.schedules.isEmpty {
                        Text("まだ登録がありません")
                            .font(.maru(16))
                            .foregroundStyle(Palette.sub)
                            .padding(16)
                    }
                    ForEach(Array(state.schedules.enumerated()), id: \.element.id) { index, schedule in
                        if index > 0 { separator }
                        NavigationLink(value: Route.editSchedule(schedule.id)) {
                            let kind = state.kind(schedule.kindID)
                            row {
                                GarbageIcon(kind: kind, size: 48)
                            } text: {
                                Text(kind.name).font(.maru(18, .bold))
                                Text(schedule.summary).font(.maru(14)).foregroundStyle(Palette.sub)
                            } trailing: {
                                chevron
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .panel(padding: 0)
                .padding(.horizontal, 16)

                NavigationLink(value: Route.newSchedule) {
                    Text("＋ ごみの日を追加")
                        .font(.maru(18, .bold))
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(Palette.mintLight, in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.mint, lineWidth: 2))
                }
                .buttonStyle(SoftPress())
                .padding(.horizontal, 16)
                .padding(.top, 14)

                Text("ごみの種類")
                    .font(.maru(16, .bold))
                    .foregroundStyle(Palette.sub)
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 10)

                VStack(spacing: 0) {
                    ForEach(state.kinds) { kind in
                        Button { kindSheet = .edit(kind) } label: {
                            row {
                                GarbageIcon(kind: kind, size: 48)
                            } text: {
                                Text(kind.name).font(.maru(18, .bold))
                                Text(usage(of: kind)).font(.maru(14)).foregroundStyle(Palette.sub)
                            } trailing: {
                                chevron
                            }
                        }
                        .buttonStyle(.plain)
                        separator
                    }
                    Button { kindSheet = .new } label: {
                        row {
                            Text("＋")
                                .font(.maru(22, .bold))
                                .frame(width: 48, height: 48)
                                .background(Palette.well, in: Circle())
                        } text: {
                            Text("種類を追加").font(.maru(18, .bold))
                        } trailing: {
                            EmptyView()
                        }
                    }
                    .buttonStyle(.plain)
                }
                .panel(padding: 0)
                .padding(.horizontal, 16)

                VStack(spacing: 0) {
                    row {
                        IconBadge(glyph: .bell, background: Palette.apricot)
                    } text: {
                        Text("通知").font(.maru(18, .bold))
                        Text(state.notificationsOn ? "時刻はごみの日ごとに設定" : "オフ")
                            .font(.maru(14))
                            .foregroundStyle(Palette.sub)
                    } trailing: {
                        Toggle("通知", isOn: notificationsBinding)
                            .toggleStyle(PillSwitchStyle())
                    }
                    if state.notificationsOn && !state.schedules.isEmpty {
                        separator
                        Button { editingAllReminders = true } label: {
                            row {
                                IconBadge(glyph: .clock, background: Palette.apricotLight)
                            } text: {
                                Text("時刻をまとめて設定").font(.maru(18, .bold))
                                Text("すべてのごみの日の通知をそろえる").font(.maru(14)).foregroundStyle(Palette.sub)
                            } trailing: {
                                chevron
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    separator
                    textRow(.region, glyph: .pin, background: Palette.lavender, value: state.region)
                    separator
                    textRow(.nickname, glyph: .person, background: Palette.mint, value: state.nickname)
                }
                .panel(padding: 0)
                .padding(.horizontal, 16)
                .padding(.top, 20)
            }
            .foregroundStyle(Palette.ink)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sheet(item: $kindSheet) { sheet in
            KindEditorSheet(editing: sheet.kind)
        }
        .sheet(isPresented: $editingAllReminders) {
            BulkReminderSheet(initial: store.state.schedules.first?.reminders ?? Reminder.standard)
        }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "screen") {
            case "kind": kindSheet = .new
            case "kindEdit", "crop": kindSheet = store.state.kinds.first.map(KindSheet.edit)
            case "bulk": editingAllReminders = true
            default: break
            }
        }
        #endif
        .alert(editingText?.title ?? "", isPresented: Binding(get: { editingText != nil }, set: { if !$0 { editingText = nil } })) {
            TextField(editingText?.placeholder ?? "", text: $textValue)
            Button("キャンセル", role: .cancel) {}
            Button("保存") {
                let value = textValue.trimmingCharacters(in: .whitespaces)
                let field = editingText
                store.update { state in
                    switch field {
                    case .region: state.region = value
                    case .nickname: state.nickname = value
                    case nil: break
                    }
                }
            }
        }
    }

    private func usage(of kind: GarbageKind) -> String {
        let count = store.state.schedules.filter { $0.kindID == kind.id }.count
        return count == 0 ? "未使用" : "ごみの日 \(count)件で使用中"
    }

    private var notificationsBinding: Binding<Bool> {
        Binding {
            store.state.notificationsOn
        } set: { on in
            store.update { $0.notificationsOn = on }
            if on { Task { _ = await Reminders.requestAuthorization() } }
        }
    }

    private var separator: some View {
        Rectangle().fill(Palette.line).frame(height: 1)
    }

    private var chevron: some View {
        LineIcon(glyph: .chevronRight, size: 20, lineWidth: 2.4, color: Palette.sub)
    }

    private func row(@ViewBuilder leading: () -> some View,
                     @ViewBuilder text: () -> some View,
                     @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 14) {
            leading()
            VStack(alignment: .leading, spacing: 0) { text() }
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }

    private func textRow(_ field: TextSetting, glyph: LineGlyph, background: Color, value: String) -> some View {
        Button {
            textValue = value
            editingText = field
        } label: {
            row {
                IconBadge(glyph: glyph, background: background)
            } text: {
                Text(field.title).font(.maru(14)).foregroundStyle(Palette.sub)
                Text(value.isEmpty ? "未設定" : value).font(.maru(18, .bold))
            } trailing: {
                chevron
            }
        }
        .buttonStyle(.plain)
    }
}

private enum TextSetting {
    case region, nickname

    var title: String { self == .region ? "地域名" : "ニックネーム" }
    var placeholder: String { self == .region ? "例：東京都○○区" : "例：たなか" }
}
