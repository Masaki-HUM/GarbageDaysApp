import SwiftUI

/// Rows of reminders (day menu, time chip, remove) plus "＋ 通知を追加".
/// Used for one garbage day and for setting all of them at once.
struct ReminderListEditor: View {
    @Binding var reminders: [Reminder]
    @State private var editingTime: Reminder.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if reminders.isEmpty {
                Text("通知はありません")
                    .font(.maru(16))
                    .foregroundStyle(Palette.sub)
                    .frame(height: 44)
            }
            ForEach($reminders) { $reminder in
                row($reminder)
            }
            if reminders.count < Reminder.maxCount {
                Button { reminders.addReminder() } label: {
                    Text("＋ 通知を追加")
                        .font(.maru(16, .bold))
                        .foregroundStyle(Palette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Palette.tileLine, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        )
                }
                .buttonStyle(SoftPress())
                .padding(.top, 6)
            }
        }
        .onChange(of: reminders) { reminders.sortByFireTime() }
        .sheet(item: Binding(get: { editingTime.map(TimeSheetID.init) }, set: { editingTime = $0?.id })) { item in
            if let reminder = reminders.first(where: { $0.id == item.id }) {
                TimePickerSheet(title: "\(reminder.dayLabel)の通知", minutes: reminder.minutes) { minutes in
                    if let index = reminders.firstIndex(where: { $0.id == item.id }) {
                        reminders[index].minutes = minutes
                    }
                }
            }
        }
    }

    /// Bell, day menu (前日 ▾), time chip, remove button.
    private func row(_ reminder: Binding<Reminder>) -> some View {
        let value = reminder.wrappedValue
        return HStack(spacing: 8) {
            IconBadge(glyph: .bell, background: Palette.apricot, size: 36, iconSize: 16, lineWidth: 2.4)
            Menu {
                Picker("いつ", selection: reminder.daysBefore) {
                    ForEach(0...Reminder.maxDaysBefore, id: \.self) { Text(Reminder.dayLabel($0)).tag($0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(value.dayLabel).font(.maru(17, .bold))
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(Palette.ink)
                .frame(minHeight: 44)
                .padding(.leading, 4)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("通知する日 \(value.dayLabel)")
            Spacer()
            Button { editingTime = value.id } label: {
                Chip(DateText.clock(value.minutes), background: Palette.apricotLight, fontSize: 18)
            }
            .buttonStyle(SoftPress())
            .accessibilityLabel("\(value.dayLabel)の通知 \(DateText.clock(value.minutes))")
            .accessibilityHint("時刻を変更")
            Button {
                reminders.removeAll { $0.id == value.id }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.sub)
                    .frame(width: 32, height: 32)
                    .background(Palette.well, in: Circle())
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(SoftPress())
            .accessibilityLabel("この通知を削除")
        }
        .frame(minHeight: 48)
    }
}

private struct TimeSheetID: Identifiable {
    let id: Reminder.ID
}

/// Sets the same reminders on every garbage day (opened from Settings).
struct BulkReminderSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var reminders: [Reminder]

    init(initial: [Reminder]) {
        _reminders = State(initialValue: initial)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                VStack(spacing: 6) {
                    Text("通知をまとめて設定")
                        .font(.maru(22, .bold))
                    Text("登録済みのごみの日すべての通知を、この内容にそろえます")
                        .font(.maru(14))
                        .foregroundStyle(Palette.sub)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
                .padding(.bottom, 6)

                VStack(alignment: .leading, spacing: 0) {
                    Text("通知")
                        .font(.maru(16, .bold))
                        .padding(.bottom, 8)
                        .accessibilityAddTraits(.isHeader)
                    ReminderListEditor(reminders: $reminders)
                }
                .panel()
            }
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                store.applyRemindersToAll(reminders)
                dismiss()
            } label: {
                PrimaryButtonLabel(title: "すべてのごみの日に適用", fontSize: 20)
            }
            .buttonStyle(SoftPress())
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
            .background(Palette.ground.ignoresSafeArea(edges: .bottom))
        }
        .animation(.snappy, value: reminders)
        .presentationDetents([.medium, .large])
        .presentationCornerRadius(32)
        .presentationBackground(Palette.ground)
    }
}
