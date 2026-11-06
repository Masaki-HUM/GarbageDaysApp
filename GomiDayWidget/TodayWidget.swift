import SwiftUI
import WidgetKit

@main
struct GomiDayWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
    }
}

/// Home screen and lock screen widget: which garbage goes out today, and what comes next.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        // The kind id is from the first version (tomorrow's garbage); kept so placed widgets keep working.
        StaticConfiguration(kind: "TomorrowGarbage", provider: TodayProvider()) { entry in
            TodayWidgetRoot(entry: entry)
        }
        .configurationDisplayName("今日のごみ")
        .description("今日出すごみの種類と、その後の予定を表示します。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryInline, .accessoryCircular, .accessoryRectangular])
    }
}

/// Home screen sizes get the app's cream card; lock screen sizes the system's own background.
struct TodayWidgetRoot: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .accessoryInline, .accessoryCircular, .accessoryRectangular:
            LockScreenWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        default:
            TodayWidgetView(entry: entry)
                .containerBackground(Palette.ground, for: .widget)
        }
    }
}

struct TodayEntry: TimelineEntry {
    let date: Date
    /// nil until the app has saved anything.
    let state: AppState?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, state: .starter)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let state = SharedStorage.loadState()
        completion(TodayEntry(date: .now, state: context.isPreview && state == nil ? .starter : state))
    }

    /// "Today" changes at midnight, so there is one entry per day ahead.
    /// The app also asks for a reload whenever its data changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let state = SharedStorage.loadState()
        let now = Date.now
        let entries = [TodayEntry(date: now, state: state)]
            + (1...3).map { TodayEntry(date: DateText.addingDays($0, to: now), state: state) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    private var today: Date { DateText.calendar.startOfDay(for: entry.date) }

    var body: some View {
        Group {
            if let state = entry.state, !state.schedules.isEmpty {
                if family == .systemMedium {
                    HStack(spacing: 14) {
                        todaySummary(state)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Rectangle().fill(Palette.line).frame(width: 1)
                        upcoming(state)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    todaySummary(state)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                VStack(spacing: 6) {
                    SmileBin(size: 52, showsCheck: false)
                    Text("アプリでごみの日を登録しよう")
                        .font(.maru(13, .bold))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .foregroundStyle(Palette.ink)
    }

    /// 今日 11月8日（日） / icon / 燃やすごみ / 朝8:00までに出す
    @ViewBuilder
    private func todaySummary(_ state: AppState) -> some View {
        let kinds = state.scheduledKinds(on: today)
        let remaining = kinds.filter { state.record($0, on: today) == nil }
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("今日")
                    .font(.maru(13, .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Palette.mintLight, in: Capsule())
                Text(DateText.full(today))
                    .font(.maru(12))
                    .foregroundStyle(Palette.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 2)
            if kinds.isEmpty {
                SmileBin(size: 48, showsCheck: false)
                Text("ごみ出しなし")
                    .font(.maru(17, .bold))
                if let next = state.upcoming(after: today, limit: 1).first {
                    Text("次は\(DateText.weekdayName(DateText.weekday(next.date)))曜 \(next.kind.name)")
                        .font(.maru(12))
                        .foregroundStyle(Palette.sub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            } else if remaining.isEmpty {
                SmileBin(size: 48)
                Text("出せた！えらい")
                    .font(.maru(17, .bold))
                Text(kinds.map(\.name).joined(separator: "・"))
                    .font(.maru(12))
                    .foregroundStyle(Palette.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                HStack(spacing: -10) {
                    ForEach(remaining.prefix(3)) { GarbageIcon(kind: $0, size: remaining.count == 1 ? 56 : 44) }
                }
                Text(remaining.map(\.name).joined(separator: "・"))
                    .font(.maru(17, .bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if let deadline = state.deadline(on: today, for: remaining) {
                    Text("\(DateText.friendlyClock(deadline))までに出す")
                        .font(.maru(12))
                        .foregroundStyle(Palette.sub)
                }
            }
        }
    }

    /// The next few collection days after today (medium size).
    @ViewBuilder
    private func upcoming(_ state: AppState) -> some View {
        let items = state.upcoming(after: today, limit: 3)
        VStack(alignment: .leading, spacing: 6) {
            Text("これからの予定")
                .font(.maru(12, .bold))
                .foregroundStyle(Palette.sub)
            if items.isEmpty {
                Text("予定はありません")
                    .font(.maru(13))
                    .foregroundStyle(Palette.sub)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 8) {
                    GarbageIcon(kind: item.kind, size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.kind.name)
                            .font(.maru(13, .bold))
                            .lineLimit(1)
                        Text(DateText.full(item.date))
                            .font(.maru(11))
                            .foregroundStyle(Palette.sub)
                            .lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, state: .starter)
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, state: .starter)
}
