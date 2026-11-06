import SwiftUI

/// Color pair a garbage kind is drawn with (from the design's icon set).
enum KindColor: String, Codable, CaseIterable, Identifiable {
    case mint, apricot, lavender, sky, salmon, gray

    var id: String { rawValue }

    /// Main color (the bin, the calendar ring).
    var main: Color {
        switch self {
        case .mint: Palette.mint
        case .apricot: Palette.apricot
        case .lavender: Palette.lavender
        case .sky: Color(hex: 0x81BEE8)
        case .salmon: Color(hex: 0xEE9E8B)
        case .gray: Color(hex: 0x91A1AA)
        }
    }

    /// Light background (icon circle, chips, calendar fill).
    var light: Color {
        switch self {
        case .mint: Palette.mintLight
        case .apricot: Palette.apricotLight
        case .lavender: Color(hex: 0xE6DCFA)
        case .sky: Color(hex: 0xDCEFFC)
        case .salmon: Color(hex: 0xFBE6DF)
        case .gray: Color(hex: 0xECEEF0)
        }
    }

    var name: String {
        switch self {
        case .mint: "ミント"
        case .apricot: "アプリコット"
        case .lavender: "ラベンダー"
        case .sky: "水色"
        case .salmon: "サーモン"
        case .gray: "グレー"
        }
    }
}

/// What is drawn on the bin.
enum KindMark: String, Codable, CaseIterable, Identifiable {
    case flame, recycle, bottles, plastic, paper, cross, plain

    var id: String { rawValue }

    var name: String {
        switch self {
        case .flame: "炎"
        case .recycle: "リサイクル"
        case .bottles: "びん"
        case .plastic: "プラ"
        case .paper: "紙"
        case .cross: "バツ"
        case .plain: "なし"
        }
    }
}

/// A garbage kind. The six built-ins can be renamed; users can add their own.
struct GarbageKind: Codable, Identifiable, Hashable {
    /// Built-ins keep their original ids ("burnable" …), so older saves still match.
    var id: String
    var name: String
    var mark: KindMark
    var color: KindColor
    /// Set when the user picked a photo as the icon (see `KindPhotos`); bumps on every change.
    var photoVersion: Int?

    static let builtIns = [
        GarbageKind(id: "burnable", name: "燃やすごみ", mark: .flame, color: .mint),
        GarbageKind(id: "recyclable", name: "資源ごみ", mark: .recycle, color: .apricot),
        GarbageKind(id: "bottles", name: "びん／缶", mark: .bottles, color: .lavender),
        GarbageKind(id: "plastic", name: "プラスチック", mark: .plastic, color: .sky),
        GarbageKind(id: "paper", name: "古紙", mark: .paper, color: .salmon),
        GarbageKind(id: "nonburnable", name: "不燃ごみ", mark: .cross, color: .gray),
    ]

    static let nameLimit = 10
}

enum RepeatRule: String, Codable {
    case weekly, monthly
}

/// A notification some days before a collection day, at a set time.
struct Reminder: Codable, Hashable, Identifiable {
    var id = UUID()
    /// 0 = 当日, 1 = 前日, 2 = 2日前 …
    var daysBefore: Int
    var minutes: Int

    static let maxDaysBefore = 3
    static let maxCount = 4
    static let standard = [Reminder(daysBefore: 1, minutes: 20 * 60), Reminder(daysBefore: 0, minutes: 7 * 60)]

    var dayLabel: String { Self.dayLabel(daysBefore) }

    static func dayLabel(_ daysBefore: Int) -> String {
        switch daysBefore {
        case 0: "当日"
        case 1: "前日"
        default: "\(daysBefore)日前"
        }
    }
}

extension Array where Element == Reminder {
    /// Adds a reminder at a time not used yet (up to `Reminder.maxCount`).
    mutating func addReminder() {
        guard count < Reminder.maxCount else { return }
        let candidates = Reminder.standard + [Reminder(daysBefore: 2, minutes: 20 * 60), Reminder(daysBefore: 0, minutes: 6 * 60)]
        let next = candidates.first { c in !contains { $0.daysBefore == c.daysBefore && $0.minutes == c.minutes } }
            ?? Reminder(daysBefore: 0, minutes: 7 * 60)
        append(Reminder(daysBefore: next.daysBefore, minutes: next.minutes))
        sortByFireTime()
    }

    /// Earliest first: 2日前 before 前日 before 当日, then by time.
    mutating func sortByFireTime() {
        let sorted = sorted { ($0.daysBefore, -$0.minutes) > ($1.daysBefore, -$1.minutes) }
        if sorted != self { self = sorted }
    }

    /// 前日20:00・当日7:00
    var summary: String {
        isEmpty ? "なし" : map { "\($0.dayLabel)\(DateText.clock($0.minutes))" }.joined(separator: "・")
    }
}

struct GarbageSchedule: Codable, Identifiable, Hashable {
    var id = UUID()
    var kindID: String
    var rule: RepeatRule = .weekly
    /// Calendar weekdays (1 = 日 … 7 = 土), kept in 月 → 日 order.
    var weekdays: [Int]
    /// 第n週 for monthly schedules, ascending (e.g. [1, 3] = 第1・第3).
    var ordinals: [Int] = [1]
    /// Put out by this time on the day (minutes from midnight).
    var deadlineMinutes = 8 * 60
    /// Kept in the order they fire.
    var reminders = Reminder.standard

    /// 月 → 日, as Calendar weekdays.
    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    init(kindID: String, rule: RepeatRule = .weekly, weekdays: [Int], ordinals: [Int] = [1]) {
        self.kindID = kindID
        self.rule = rule
        self.weekdays = Self.sortedWeekdays(weekdays)
        self.ordinals = ordinals
    }

    func occurs(on date: Date) -> Bool {
        let c = DateText.calendar.dateComponents([.weekday, .day], from: date)
        guard let weekday = c.weekday, weekdays.contains(weekday), let day = c.day else { return false }
        return rule == .weekly || ordinals.contains((day - 1) / 7 + 1)
    }

    var summary: String {
        let days = weekdays.map(DateText.weekdayName).joined(separator: "・") + "曜日"
        guard rule == .monthly else { return "毎週\(days)" }
        return "毎月 " + ordinals.map { "第\($0)" }.joined(separator: "・") + " " + days
    }

    /// Adds or removes a weekday, always keeping at least one.
    mutating func toggleWeekday(_ weekday: Int) {
        weekdays = Self.sortedWeekdays(Self.toggled(weekday, in: weekdays))
    }

    /// Adds or removes a week, always keeping at least one.
    mutating func toggleOrdinal(_ n: Int) {
        ordinals = Self.toggled(n, in: ordinals).sorted()
    }

    private static func toggled(_ value: Int, in list: [Int]) -> [Int] {
        guard list.contains(value) else { return list + [value] }
        return list.count > 1 ? list.filter { $0 != value } : list
    }

    private static func sortedWeekdays(_ days: [Int]) -> [Int] {
        weekdayOrder.filter(days.contains)
    }

    private enum CodingKeys: String, CodingKey {
        case id, rule, weekdays, ordinals, deadlineMinutes, reminders
        case kindID = "type"
        case weekday, ordinal // saved by the single-choice version
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kindID = try c.decode(String.self, forKey: .kindID)
        rule = try c.decode(RepeatRule.self, forKey: .rule)
        if let saved = try c.decodeIfPresent([Int].self, forKey: .weekdays), !saved.isEmpty {
            weekdays = Self.sortedWeekdays(saved)
        } else {
            weekdays = [try c.decode(Int.self, forKey: .weekday)]
        }
        if let saved = try c.decodeIfPresent([Int].self, forKey: .ordinals), !saved.isEmpty {
            ordinals = saved.sorted()
        } else {
            ordinals = [try c.decodeIfPresent(Int.self, forKey: .ordinal) ?? 1]
        }
        deadlineMinutes = try c.decodeIfPresent(Int.self, forKey: .deadlineMinutes) ?? 8 * 60
        reminders = try c.decodeIfPresent([Reminder].self, forKey: .reminders) ?? Reminder.standard
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(kindID, forKey: .kindID)
        try c.encode(rule, forKey: .rule)
        try c.encode(weekdays, forKey: .weekdays)
        try c.encode(ordinals, forKey: .ordinals)
        try c.encode(deadlineMinutes, forKey: .deadlineMinutes)
        try c.encode(reminders, forKey: .reminders)
    }
}

struct DoneRecord: Codable, Hashable {
    var day: String
    var kindID: String
    var recordedAt: Date

    private enum CodingKeys: String, CodingKey {
        case day, recordedAt
        case kindID = "type"
    }
}

struct AppState: Codable {
    var kinds = GarbageKind.builtIns
    var schedules: [GarbageSchedule]
    var records: [DoneRecord] = []
    var notificationsOn = true
    var region = ""
    var nickname = ""

    /// First-launch schedule, matching the design's example week.
    static let starter = AppState(schedules: [
        GarbageSchedule(kindID: "burnable", weekdays: [4]),
        GarbageSchedule(kindID: "recyclable", weekdays: [6]),
        GarbageSchedule(kindID: "nonburnable", rule: .monthly, weekdays: [2], ordinals: [2]),
    ])

    func kind(_ id: String) -> GarbageKind {
        kinds.first { $0.id == id } ?? GarbageKind(id: id, name: "ごみ", mark: .plain, color: .gray)
    }

    func isInUse(_ kind: GarbageKind) -> Bool {
        schedules.contains { $0.kindID == kind.id }
    }

    /// Kinds collected on `date`, in the user's kind order.
    func scheduledKinds(on date: Date) -> [GarbageKind] {
        let ids = Set(schedules.filter { $0.occurs(on: date) }.map(\.kindID))
        return kinds.filter { ids.contains($0.id) }
    }

    /// The earliest put-out time among `kinds`' schedules on `date`.
    func deadline(on date: Date, for kinds: [GarbageKind]) -> Int? {
        let ids = Set(kinds.map(\.id))
        return schedules
            .filter { ids.contains($0.kindID) && $0.occurs(on: date) }
            .map(\.deadlineMinutes)
            .min()
    }

    func records(on date: Date) -> [DoneRecord] {
        let key = DateText.key(date)
        return records.filter { $0.day == key }
    }

    func record(_ kind: GarbageKind, on date: Date) -> DoneRecord? {
        let key = DateText.key(date)
        return records.first { $0.day == key && $0.kindID == kind.id }
    }

    func upcoming(after date: Date, limit: Int) -> [(date: Date, kind: GarbageKind)] {
        var result: [(date: Date, kind: GarbageKind)] = []
        for offset in 1...62 {
            let day = DateText.addingDays(offset, to: date)
            for kind in scheduledKinds(on: day) {
                result.append((day, kind))
                if result.count == limit { return result }
            }
        }
        return result
    }

    func monthSummary(for month: Date) -> (done: Int, planned: Int) {
        var done = 0, planned = 0
        for day in DateText.days(inMonthOf: month) {
            for kind in scheduledKinds(on: day) {
                planned += 1
                if record(kind, on: day) != nil { done += 1 }
            }
        }
        return (done, planned)
    }
}

extension AppState {
    /// Shared times saved before they became per garbage day.
    private enum LegacyKeys: String, CodingKey {
        case eveMinutes, morningMinutes, deadlineMinutes
    }

    /// Tolerates saves from older versions (e.g. no `kinds` yet).
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppState(schedules: [])
        kinds = try c.decodeIfPresent([GarbageKind].self, forKey: .kinds) ?? defaults.kinds
        schedules = try c.decodeIfPresent([GarbageSchedule].self, forKey: .schedules) ?? []
        records = try c.decodeIfPresent([DoneRecord].self, forKey: .records) ?? []
        notificationsOn = try c.decodeIfPresent(Bool.self, forKey: .notificationsOn) ?? defaults.notificationsOn
        region = try c.decodeIfPresent(String.self, forKey: .region) ?? ""
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""

        let legacy = try decoder.container(keyedBy: LegacyKeys.self)
        if legacy.contains(.eveMinutes) || legacy.contains(.morningMinutes) || legacy.contains(.deadlineMinutes) {
            let eve = try legacy.decodeIfPresent(Int.self, forKey: .eveMinutes) ?? 20 * 60
            let morning = try legacy.decodeIfPresent(Int.self, forKey: .morningMinutes) ?? 7 * 60
            let deadline = try legacy.decodeIfPresent(Int.self, forKey: .deadlineMinutes) ?? 8 * 60
            for index in schedules.indices {
                schedules[index].reminders = [Reminder(daysBefore: 1, minutes: eve), Reminder(daysBefore: 0, minutes: morning)]
                schedules[index].deadlineMinutes = deadline
            }
        }
    }
}

enum DateText {
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "ja_JP")
        c.firstWeekday = 1
        return c
    }()

    static let weekdaySymbols = ["日", "月", "火", "水", "木", "金", "土"]

    static func weekday(_ date: Date) -> Int { calendar.component(.weekday, from: date) }
    static func weekdayName(_ weekday: Int) -> String { weekdaySymbols[(weekday + 6) % 7] }

    static func monthDay(_ date: Date) -> String {
        let c = calendar.dateComponents([.month, .day], from: date)
        return "\(c.month!)月\(c.day!)日"
    }

    /// 11月4日（水）
    static func full(_ date: Date) -> String {
        "\(monthDay(date))（\(weekdayName(weekday(date)))）"
    }

    static func monthTitle(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return "\(c.year!)年\(c.month!)月"
    }

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    /// 7:00 / 20:00
    static func clock(_ minutes: Int) -> String {
        "\(minutes / 60):" + String(format: "%02d", minutes % 60)
    }

    static func clock(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return clock(c.hour! * 60 + c.minute!)
    }

    /// 朝7:36 in the morning, plain 15:02 otherwise.
    static func friendlyClock(_ minutes: Int) -> String {
        (4 * 60..<11 * 60).contains(minutes) ? "朝\(clock(minutes))" : clock(minutes)
    }

    static func friendlyClock(_ date: Date) -> String {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        return friendlyClock(c.hour! * 60 + c.minute!)
    }

    static func startOfMonth(_ date: Date) -> Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: date))!
    }

    static func addingDays(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: date))!
    }

    static func days(inMonthOf date: Date) -> [Date] {
        let first = startOfMonth(date)
        let count = calendar.range(of: .day, in: .month, for: first)!.count
        return (0..<count).map { addingDays($0, to: first) }
    }

    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day!
    }

    /// 金曜日・11月6日 / 来週月曜日・11月9日
    static func relativeDay(_ date: Date, from now: Date) -> String {
        let weekday = "\(weekdayName(weekday(date)))曜日"
        let nextWeek = calendar.date(byAdding: .weekOfYear, value: 1, to: now)!
        let prefix = calendar.isDate(date, equalTo: nextWeek, toGranularity: .weekOfYear) ? "来週" : ""
        return "\(prefix)\(weekday)・\(monthDay(date))"
    }
}
