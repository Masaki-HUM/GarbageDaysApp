import SwiftUI

struct CalendarView: View {
    @Environment(AppStore.self) private var store
    @State private var month = DateText.startOfMonth(.now)
    @State private var selected = DateText.calendar.startOfDay(for: .now)

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    CircleNavButton(glyph: .chevronLeft, label: "前の月") { shiftMonth(-1) }
                    Spacer()
                    Text(DateText.monthTitle(month))
                        .font(.maru(24, .bold))
                        .contentTransition(.numericText())
                    Spacer()
                    CircleNavButton(glyph: .chevronRight, label: "次の月") { shiftMonth(1) }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)

                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(DateText.weekdaySymbols, id: \.self) { Text($0) }
                }
                .font(.maru(13, .bold))
                .foregroundStyle(Palette.sub)
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .accessibilityHidden(true)

                LazyVGrid(columns: columns, spacing: 0) {
                    let leading = DateText.weekday(month) - 1
                    ForEach(0..<leading, id: \.self) { _ in Color.clear.frame(height: 48) }
                    ForEach(DateText.days(inMonthOf: month), id: \.self) { day in
                        DayCell(day: day, isSelected: DateText.calendar.isDate(day, inSameDayAs: selected)) {
                            selected = day
                        }
                    }
                }
                .padding(.horizontal, 20)

                HStack(spacing: 18) {
                    legend("予定日") {
                        Circle().fill(Palette.mintLight).overlay(Circle().strokeBorder(Palette.mint, lineWidth: 2))
                    }
                    legend("出せた日") { Circle().fill(Palette.coral) }
                }
                .font(.maru(13))
                .foregroundStyle(Palette.sub)
                .padding(.horizontal, 24)
                .padding(.top, 6)

                DayDetail(day: selected)
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                MonthRecord(month: month)
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
            }
            .foregroundStyle(Palette.ink)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func legend(_ title: String, @ViewBuilder dot: () -> some View) -> some View {
        HStack(spacing: 6) {
            dot().frame(width: 16, height: 16)
            Text(title)
        }
    }

    private func shiftMonth(_ delta: Int) {
        withAnimation(.snappy) {
            month = DateText.calendar.date(byAdding: .month, value: delta, to: month)!
            let today = DateText.calendar.startOfDay(for: .now)
            selected = DateText.calendar.isDate(today, equalTo: month, toGranularity: .month) ? today : month
        }
    }
}

private struct DayCell: View {
    @Environment(AppStore.self) private var store
    let day: Date
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let state = store.state
        let kinds = state.scheduledKinds(on: day)
        let doneIDs = Set(state.records(on: day).map(\.kindID))
        let allDone = !doneIDs.isEmpty && kinds.allSatisfy { doneIDs.contains($0.id) }
        let number = DateText.calendar.component(.day, from: day)

        Button(action: action) {
            ZStack {
                if allDone {
                    Circle().fill(Palette.coral)
                    LineIcon(glyph: .check, size: 24, lineWidth: 3.2)
                } else if let kind = kinds.first {
                    Circle().fill(kind.color.light)
                    Circle().strokeBorder(kind.color.main, lineWidth: 2)
                    Text("\(number)").font(.maru(16, .bold))
                } else {
                    Text("\(number)").font(.maru(16))
                }
            }
            .frame(width: 40, height: 40)
            .overlay {
                if isSelected {
                    Circle().stroke(Palette.ink, lineWidth: 2).frame(width: 48, height: 48)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(kinds: kinds, allDone: allDone))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func accessibilityText(kinds: [GarbageKind], allDone: Bool) -> String {
        var parts = [DateText.full(day)]
        parts += kinds.map(\.name)
        if allDone { parts.append("出せた") }
        return parts.joined(separator: "、")
    }
}

/// The white panel under the grid for the selected day.
private struct DayDetail: View {
    @Environment(AppStore.self) private var store
    let day: Date

    var body: some View {
        let state = store.state
        let scheduled = Set(state.scheduledKinds(on: day).map(\.id))
        let kinds = state.kinds.filter { scheduled.contains($0.id) || state.record($0, on: day) != nil }
        let isFuture = DateText.daysBetween(.now, day) > 0

        VStack(alignment: .leading, spacing: 8) {
            Text(DateText.full(day))
                .font(.maru(14))
                .foregroundStyle(Palette.sub)
            if kinds.isEmpty {
                Text("ごみの日ではありません")
                    .font(.maru(17, .bold))
                    .padding(.vertical, 4)
            }
            ForEach(kinds) { kind in
                HStack(spacing: 14) {
                    GarbageIcon(kind: kind, size: 56)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(kind.name)
                            .font(.maru(20, .bold))
                        status(kind, record: state.record(kind, on: day), isFuture: isFuture)
                    }
                }
            }
        }
        .panel()
    }

    @ViewBuilder
    private func status(_ kind: GarbageKind, record: DoneRecord?, isFuture: Bool) -> some View {
        if let record {
            HStack(spacing: 8) {
                Chip(background: Palette.coralLight) {
                    LineIcon(glyph: .check, size: 16, lineWidth: 3.4)
                    Text("出せた！ \(DateText.friendlyClock(record.recordedAt))に記録")
                }
                Button("取り消す") {
                    withAnimation(.snappy) { store.undo([kind], on: day) }
                }
                .font(.maru(13, .bold))
                .foregroundStyle(Palette.sub)
                .frame(minHeight: 44)
            }
        } else if isFuture {
            Chip("予定", background: kind.color.light)
        } else {
            Button {
                withAnimation(.snappy) { store.markDone([kind], on: day) }
            } label: {
                Chip(background: Palette.well) {
                    LineIcon(glyph: .check, size: 16, lineWidth: 3.4)
                    Text("出した！を記録")
                }
            }
            .buttonStyle(SoftPress())
        }
    }
}

/// Lavender card: how many of this month's days were done.
private struct MonthRecord: View {
    @Environment(AppStore.self) private var store
    let month: Date

    var body: some View {
        let summary = store.state.monthSummary(for: month)
        let isThisMonth = DateText.calendar.isDate(month, equalTo: .now, toGranularity: .month)
        let monthNumber = DateText.calendar.component(.month, from: month)

        HStack(alignment: .center, spacing: 14) {
            IconBadge(glyph: .star, background: Palette.lavender)
            VStack(alignment: .leading, spacing: 2) {
                Text(isThisMonth ? "今月の記録" : "\(monthNumber)月の記録")
                    .font(.maru(17, .bold))
                Text("\(summary.done)回 出せた！　予定は全部で\(summary.planned)回")
                    .font(.maru(14))
                if summary.planned > 0 {
                    FlowLayout(spacing: 5) {
                        ForEach(0..<summary.planned, id: \.self) { index in
                            Circle()
                                .fill(index < summary.done ? Palette.lavender : .clear)
                                .overlay(Circle().strokeBorder(Palette.lavender, lineWidth: 2))
                                .frame(width: 14, height: 14)
                        }
                    }
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Palette.lavenderLight, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}
