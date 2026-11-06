import SwiftUI
import WidgetKit

/// What today looks like, worked out once for the lock screen sizes.
struct TodayStatus {
    enum Kind {
        case notSetUp
        case none(next: (date: Date, kind: GarbageKind)?)
        case due(names: String, deadline: Int?)
        case done(names: String)
    }

    let kind: Kind

    init(state: AppState?, date: Date) {
        guard let state, !state.schedules.isEmpty else {
            kind = .notSetUp
            return
        }
        let today = DateText.calendar.startOfDay(for: date)
        let kinds = state.scheduledKinds(on: today)
        let remaining = kinds.filter { state.record($0, on: today) == nil }
        if kinds.isEmpty {
            kind = .none(next: state.upcoming(after: today, limit: 1).first)
        } else if remaining.isEmpty {
            kind = .done(names: kinds.map(\.name).joined(separator: "・"))
        } else {
            kind = .due(names: remaining.map(\.name).joined(separator: "・"),
                        deadline: state.deadline(on: today, for: remaining))
        }
    }
}

/// Lock screen widgets: one line, a circle, or a small rectangle.
/// The lock screen tints everything one color, so these use symbols instead of the colored icons.
struct LockScreenWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    private var status: TodayStatus { TodayStatus(state: entry.state, date: entry.date) }

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        default: rectangular
        }
    }

    /// Next to the clock: 燃やすごみ 8:30まで
    private var inline: some View {
        switch status.kind {
        case .notSetUp:
            Label("ごみの日を登録しよう", systemImage: "trash")
        case .none:
            Label("今日はごみ出しなし", systemImage: "trash.slash")
        case .due(let names, let deadline):
            Label(deadline.map { "\(names) \(DateText.clock($0))まで" } ?? names, systemImage: "trash")
        case .done:
            Label("ごみ出し完了", systemImage: "checkmark.circle")
        }
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                switch status.kind {
                case .notSetUp:
                    Image(systemName: "trash")
                        .font(.system(size: 20, weight: .semibold))
                case .none:
                    Text("今日")
                        .font(.maru(10))
                    Text("なし")
                        .font(.maru(16, .bold))
                case .due(let names, let deadline):
                    Image(systemName: "trash.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text(names)
                        .font(.maru(11, .bold))
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                        .multilineTextAlignment(.center)
                    if let deadline {
                        Text(DateText.clock(deadline))
                            .font(.maru(10))
                    }
                case .done:
                    Image(systemName: "checkmark")
                        .font(.system(size: 20, weight: .bold))
                    Text("出せた")
                        .font(.maru(11, .bold))
                }
            }
            .padding(5)
        }
        .widgetAccentable()
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("今日のごみ", systemImage: "trash")
                .font(.maru(12, .bold))
                .widgetAccentable()
            switch status.kind {
            case .notSetUp:
                Text("アプリでごみの日を登録しよう")
                    .font(.maru(13, .bold))
                    .lineLimit(2)
            case .none(let next):
                Text("ごみ出しなし")
                    .font(.maru(17, .bold))
                if let next {
                    Text("次は\(DateText.weekdayName(DateText.weekday(next.date)))曜 \(next.kind.name)")
                        .font(.maru(13))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            case .due(let names, let deadline):
                Text(names)
                    .font(.maru(17, .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let deadline {
                    Text("\(DateText.friendlyClock(deadline))までに出す")
                        .font(.maru(13))
                }
            case .done(let names):
                Text("出せた！えらい")
                    .font(.maru(17, .bold))
                Text(names)
                    .font(.maru(13))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview(as: .accessoryRectangular) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, state: .starter)
}

#Preview(as: .accessoryCircular) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, state: .starter)
}

#Preview(as: .accessoryInline) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, state: .starter)
}
