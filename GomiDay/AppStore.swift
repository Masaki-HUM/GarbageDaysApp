import SwiftUI
import UserNotifications
import WidgetKit

@MainActor @Observable
final class AppStore {
    private(set) var state: AppState

    init() {
        SharedStorage.migrateFromStandardDefaults()
        KindPhotos.migrateToSharedFolder()
        if let saved = SharedStorage.loadState() {
            state = saved
        } else {
            state = .starter
            SharedStorage.save(state)
        }
    }

    /// Every change goes through here: it saves, refreshes the reminders and the widget.
    func update(_ change: (inout AppState) -> Void) {
        change(&state)
        SharedStorage.save(state)
        Reminders.reschedule(for: state)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func markDone(_ kinds: [GarbageKind], on date: Date, at now: Date = .now) {
        let key = DateText.key(date)
        update { state in
            for kind in kinds where state.record(kind, on: date) == nil {
                state.records.append(DoneRecord(day: key, kindID: kind.id, recordedAt: now))
            }
        }
    }

    func undo(_ kinds: [GarbageKind], on date: Date) {
        let key = DateText.key(date)
        let ids = Set(kinds.map(\.id))
        update { $0.records.removeAll { $0.day == key && ids.contains($0.kindID) } }
    }

    func upsertKind(_ kind: GarbageKind) {
        update { state in
            if let index = state.kinds.firstIndex(where: { $0.id == kind.id }) {
                state.kinds[index] = kind
            } else {
                state.kinds.append(kind)
            }
        }
    }

    /// Only for kinds no schedule uses; their past records go with them.
    func deleteKind(_ id: String) {
        update { state in
            guard !state.schedules.contains(where: { $0.kindID == id }) else { return }
            state.kinds.removeAll { $0.id == id }
            state.records.removeAll { $0.kindID == id }
            KindPhotos.delete(for: id)
        }
    }

    func upsert(_ schedule: GarbageSchedule) {
        update { state in
            if let index = state.schedules.firstIndex(where: { $0.id == schedule.id }) {
                state.schedules[index] = schedule
            } else {
                state.schedules.append(schedule)
            }
        }
    }

    /// Gives every garbage day its own copy of `reminders`.
    func applyRemindersToAll(_ reminders: [Reminder]) {
        update { state in
            for index in state.schedules.indices {
                state.schedules[index].reminders = reminders.map { Reminder(daysBefore: $0.daysBefore, minutes: $0.minutes) }
            }
        }
    }

    func deleteSchedule(_ id: UUID) {
        update { $0.schedules.removeAll { $0.id == id } }
    }
}

/// Local notifications from each garbage day's reminders. Rebuilt for the next four weeks whenever
/// the data changes or the app comes to the foreground (iOS keeps at most 64 pending).
enum Reminders {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    static func reschedule(for state: AppState, now: Date = .now) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard state.notificationsOn else { return }

        // One notification per moment: garbage days that share a reminder time are combined.
        struct Pending {
            var fire: Date
            var day: Date
            var daysBefore: Int
            var kindIDs: Set<String> = []
        }
        var pending: [String: Pending] = [:]

        for offset in 0...(28 + Reminder.maxDaysBefore) {
            let day = DateText.addingDays(offset, to: now)
            for schedule in state.schedules where schedule.occurs(on: day) {
                for reminder in schedule.reminders {
                    let fire = DateText.calendar.date(byAdding: .minute, value: reminder.minutes,
                                                      to: DateText.addingDays(-reminder.daysBefore, to: day))!
                    guard fire > now else { continue }
                    let key = "\(DateText.key(day))-\(fire.timeIntervalSince1970)"
                    pending[key, default: Pending(fire: fire, day: day, daysBefore: reminder.daysBefore)]
                        .kindIDs.insert(schedule.kindID)
                }
            }
        }

        for (key, item) in pending.sorted(by: { $0.value.fire < $1.value.fire }).prefix(60) {
            let kinds = state.kinds.filter { item.kindIDs.contains($0.id) }
            let names = kinds.map(\.name).joined(separator: "・")
            let when = switch item.daysBefore {
            case 0: "今日"
            case 1: "明日"
            case 2: "あさって"
            default: "\(item.daysBefore)日後"
            }
            var body = "出せたら「出した！」をタップしよう"
            if let deadline = state.deadline(on: item.day, for: kinds) {
                body = item.daysBefore == 0
                    ? "\(DateText.friendlyClock(deadline))までに出そう"
                    : "\(DateText.full(item.day)) \(DateText.friendlyClock(deadline))までに出そう"
            }
            center.add(request(id: "gomi-\(key)", at: item.fire, title: "\(when)は\(names)の日", body: body))
        }
    }

    private static func request(id: String, at date: Date, title: String, body: String) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let parts = DateText.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        return UNNotificationRequest(identifier: id, content: content,
                                     trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
    }
}
