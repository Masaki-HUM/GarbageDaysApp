import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(greeting(at: now))
                            .font(.maru(26, .bold))
                        Text(DateText.full(now))
                            .font(.maru(16))
                            .foregroundStyle(Palette.sub)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    TodayCard(today: now)
                        .padding(.horizontal, 20)
                        .padding(.top, 18)

                    let upcoming = store.state.upcoming(after: now, limit: 2)
                    if !upcoming.isEmpty {
                        Text("これからの予定")
                            .font(.maru(18, .bold))
                            .padding(.horizontal, 24)
                            .padding(.top, 24)
                            .padding(.bottom, 12)
                        VStack(spacing: 10) {
                            ForEach(upcoming, id: \.kind.id) { item in
                                UpcomingRow(date: item.date, kind: item.kind, now: now)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
                .foregroundStyle(Palette.ink)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func greeting(at date: Date) -> String {
        let hour = DateText.calendar.component(.hour, from: date)
        let hello = switch hour {
        case 4..<11: "おはよう"
        case 11..<18: "こんにちは"
        default: "こんばんは"
        }
        let name = store.state.nickname.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? hello : "\(hello)、\(name)さん"
    }
}

/// The big mint card: today's garbage and the 出した！ button.
private struct TodayCard: View {
    @Environment(AppStore.self) private var store
    let today: Date

    var body: some View {
        let state = store.state
        let kinds = state.scheduledKinds(on: today)
        let remaining = kinds.filter { state.record($0, on: today) == nil }

        VStack(spacing: 8) {
            if kinds.isEmpty {
                noGarbage
            } else if remaining.isEmpty {
                allDone(kinds)
            } else {
                due(remaining)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 20)
        .background(Palette.mintLight, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .sensoryFeedback(.success, trigger: remaining.count) { old, new in new < old }
    }

    @ViewBuilder
    private func due(_ kinds: [GarbageKind]) -> some View {
        HStack(spacing: -12) {
            ForEach(kinds.prefix(3)) { GarbageIcon(kind: $0, size: kinds.count == 1 ? 120 : 96) }
        }
        Text("今日は\(names(kinds))の日")
            .font(.maru(24, .bold))
        if let deadline = store.state.deadline(on: today, for: kinds) {
            HStack(spacing: 8) {
                IconBadge(glyph: .bell, background: Palette.apricot, size: 28, iconSize: 16, lineWidth: 2.4)
                Text("\(DateText.friendlyClock(deadline))までに出そう")
                    .font(.maru(16))
            }
        }
        Button {
            withAnimation(.snappy) { store.markDone(kinds, on: today) }
        } label: {
            PrimaryButtonLabel(title: "出した！", showsCheck: true, height: 72, fontSize: 24)
        }
        .buttonStyle(SoftPress())
        .padding(.top, 12)
    }

    @ViewBuilder
    private func allDone(_ kinds: [GarbageKind]) -> some View {
        SmileBin(size: 120)
        Text("出せた！えらい")
            .font(.maru(24, .bold))
        if let at = kinds.compactMap({ store.state.record($0, on: today)?.recordedAt }).max() {
            Text("\(names(kinds))・\(DateText.friendlyClock(at))に記録")
                .font(.maru(16))
        }
        Button {
            withAnimation(.snappy) { store.undo(kinds, on: today) }
        } label: {
            Text("取り消す")
                .font(.maru(16, .bold))
                .foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Palette.card.opacity(0.7), in: Capsule())
        }
        .buttonStyle(SoftPress())
        .padding(.top, 12)
    }

    @ViewBuilder
    private var noGarbage: some View {
        SmileBin(size: 120, showsCheck: false)
        if store.state.schedules.isEmpty {
            Text("ごみの日を登録しよう")
                .font(.maru(24, .bold))
            Text("地域のルールに合わせて設定できます")
                .font(.maru(16))
            NavigationLink(value: Route.newSchedule) {
                PrimaryButtonLabel(title: "＋ ごみの日を登録", height: 64, fontSize: 20)
            }
            .buttonStyle(SoftPress())
            .padding(.top, 12)
        } else {
            Text("今日はごみ出しなし")
                .font(.maru(24, .bold))
            if let next = store.state.upcoming(after: today, limit: 1).first {
                Text("次は\(DateText.relativeDay(next.date, from: today))の\(next.kind.name)")
                    .font(.maru(16))
            }
        }
    }

    private func names(_ kinds: [GarbageKind]) -> String {
        kinds.map(\.name).joined(separator: "・")
    }
}

private struct UpcomingRow: View {
    let date: Date
    let kind: GarbageKind
    let now: Date

    var body: some View {
        let days = DateText.daysBetween(now, date)
        HStack(spacing: 14) {
            GarbageIcon(kind: kind, size: 52)
            VStack(alignment: .leading, spacing: 0) {
                Text(kind.name)
                    .font(.maru(18, .bold))
                Text(DateText.relativeDay(date, from: now))
                    .font(.maru(14))
                    .foregroundStyle(Palette.sub)
            }
            Spacer(minLength: 8)
            Chip(days == 1 ? "明日" : "あと\(days)日", background: kind.color.light)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Palette.line, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}
