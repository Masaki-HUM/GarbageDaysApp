import SwiftUI

struct RegisterView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: GarbageSchedule
    @State private var pickingDeadline = false
    @State private var confirmingDelete = false
    @State private var kindSheet: KindSheet?
    private let isEditing: Bool

    init(editing: GarbageSchedule?) {
        isEditing = editing != nil
        _draft = State(initialValue: editing ?? GarbageSchedule(kindID: "", weekdays: [DateText.weekday(.now)]))
    }

    private var hasKind: Bool {
        store.state.kinds.contains { $0.id == draft.kindID }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                header

                section("ごみの種類") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(store.state.kinds) { kind in
                            ChoiceTile(isOn: draft.kindID == kind.id) {
                                draft.kindID = kind.id
                            } content: {
                                GarbageIcon(kind: kind, size: 48)
                                Text(kind.name)
                                    .font(.maru(13, .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .padding(.horizontal, 4)
                            }
                            .contextMenu {
                                Button("名前・アイコンを編集") { kindSheet = .edit(kind) }
                            }
                        }
                        Button { kindSheet = .new } label: {
                            VStack(spacing: 2) {
                                Text("＋")
                                    .font(.maru(24, .bold))
                                    .frame(width: 48, height: 48)
                                    .background(Palette.well, in: Circle())
                                Text("種類を追加").font(.maru(13, .bold))
                            }
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Palette.tileLine, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            )
                        }
                        .buttonStyle(SoftPress())
                    }
                }
                .padding(.top, 4)

                section("繰り返し") {
                    Segmented(selection: $draft.rule)
                    sectionTitle("曜日").padding(.top, 14)
                    HStack {
                        ForEach(GarbageSchedule.weekdayOrder, id: \.self) { weekday in
                            DayChoice(title: DateText.weekdayName(weekday), isOn: draft.weekdays.contains(weekday), width: 44) {
                                draft.toggleWeekday(weekday)
                            }
                            if weekday != 1 { Spacer(minLength: 0) }
                        }
                    }
                    if draft.rule == .monthly {
                        sectionTitle("第何週").padding(.top, 14)
                        HStack(spacing: 8) {
                            ForEach(1...4, id: \.self) { n in
                                DayChoice(title: "第\(n)", isOn: draft.ordinals.contains(n), width: nil) {
                                    draft.toggleOrdinal(n)
                                }
                            }
                        }
                    }
                }

                section("出す時間") {
                    Button { pickingDeadline = true } label: {
                        HStack(spacing: 12) {
                            IconBadge(glyph: .clock, background: Palette.mint, size: 36, iconSize: 18, lineWidth: 2.4)
                            Text("この時間までに出す").font(.maru(17, .bold))
                            Spacer()
                            Chip(DateText.clock(draft.deadlineMinutes), background: Palette.mintLight, fontSize: 18)
                        }
                        .frame(height: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SoftPress())
                    .accessibilityLabel("出す時間 \(DateText.clock(draft.deadlineMinutes))まで")
                    .accessibilityHint("時刻を変更")
                }

                section("通知") {
                    ReminderListEditor(reminders: $draft.reminders)
                }

                if isEditing {
                    Button("このごみの日を削除") { confirmingDelete = true }
                        .font(.maru(16, .bold))
                        .foregroundStyle(Palette.sub)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .padding(.top, 6)
                }
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Palette.ground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                store.upsert(draft)
                dismiss()
            } label: {
                PrimaryButtonLabel(title: isEditing ? "保存する" : "登録する")
                    .opacity(hasKind ? 1 : 0.4)
            }
            .buttonStyle(SoftPress())
            .disabled(!hasKind)
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(Palette.ground.ignoresSafeArea(edges: .bottom))
        }
        .toolbar(.hidden, for: .navigationBar)
        .animation(.snappy, value: draft)
        .sheet(isPresented: $pickingDeadline) {
            TimePickerSheet(title: "出す時間", minutes: draft.deadlineMinutes) { draft.deadlineMinutes = $0 }
        }
        .sheet(item: $kindSheet) { sheet in
            KindEditorSheet(editing: sheet.kind) { saved in draft.kindID = saved.id }
        }
        .onAppear {
            if !hasKind, let first = store.state.kinds.first { draft.kindID = first.id }
        }
        .confirmationDialog("\(store.state.kind(draft.kindID).name)（\(draft.summary)）を削除しますか？",
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("削除する", role: .destructive) {
                store.deleteSchedule(draft.id)
                dismiss()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            CircleNavButton(glyph: .chevronLeft, label: "戻る") { dismiss() }
            VStack(alignment: .leading, spacing: 0) {
                Text(isEditing ? "ごみの日を編集" : "ごみの日を登録")
                    .font(.maru(26, .bold))
                Text("出す日と通知をえらびましょう")
                    .font(.maru(14))
                    .foregroundStyle(Palette.sub)
            }
        }
        .padding(.top, 20)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.maru(16, .bold))
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(title)
            content()
        }
        .panel()
    }
}

private struct Segmented: View {
    @Binding var selection: RepeatRule

    var body: some View {
        HStack(spacing: 0) {
            option("毎週", .weekly)
            option("毎月", .monthly)
        }
        .padding(4)
        .frame(height: 52)
        .background(Palette.well, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func option(_ title: String, _ rule: RepeatRule) -> some View {
        let on = selection == rule
        return Button { selection = rule } label: {
            Text(title)
                .font(.maru(17, on ? .bold : .medium))
                .foregroundStyle(on ? Palette.ink : Palette.sub)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(on ? Palette.mint : .clear, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Round weekday button (`.dy`); capsule when given no fixed width.
private struct DayChoice: View {
    let title: String
    let isOn: Bool
    let width: CGFloat?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.maru(17, .bold))
                .foregroundStyle(Palette.ink)
                .frame(width: width, height: 44)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .background(isOn ? Palette.mint : Palette.ground, in: Capsule())
                .overlay(Capsule().strokeBorder(isOn ? .clear : Palette.tileLine, lineWidth: 1.5))
                .background(Capsule().stroke(isOn ? Palette.mintLight : .clear, lineWidth: 6))
        }
        .buttonStyle(SoftPress())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
