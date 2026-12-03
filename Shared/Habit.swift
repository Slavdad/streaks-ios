import Foundation
import WidgetKit
import AppIntents

/// AltStore при подписи переименовывает App Group и подставляет новое имя в ALTAppGroups.
/// Поэтому имя берём из Info.plist, а константа остаётся запасной.
let appGroupID: String =
    (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String])?.first
    ?? "group.com.streaksfree.app"

struct Habit: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var emoji: String
    /// Даты отметок в формате yyyy-MM-dd. Стрик считается из них, а не хранится числом.
    var days: Set<String> = []
    /// Как часто нужно отмечать. Меняется в любой момент, стрик пересчитывается по датам.
    var schedule = Schedule()

    enum CodingKeys: String, CodingKey { case id, name, emoji, days, schedule }
}

/// Периодичность: каждый день, по дням недели или раз в N дней.
struct Schedule: Codable, Equatable {
    enum Kind: String, Codable { case daily, weekdays, everyN }
    var kind: Kind = .daily
    /// Номера дней как в Calendar: 1 — воскресенье, 2 — понедельник … 7 — суббота.
    var weekdays: Set<Int> = [2, 4, 6]
    var interval: Int = 2

    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]
    static let weekdayNames = [2: "Пн", 3: "Вт", 4: "Ср", 5: "Чт", 6: "Пт", 7: "Сб", 1: "Вс"]
}

extension Habit {
    /// Старые сохранения без поля schedule читаются как «каждый день».
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        emoji = try c.decode(String.self, forKey: .emoji)
        days = try c.decodeIfPresent(Set<String>.self, forKey: .days) ?? []
        schedule = try c.decodeIfPresent(Schedule.self, forKey: .schedule) ?? Schedule()
    }
}

enum DayKey {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
    static func key(_ date: Date) -> String { formatter.string(from: date) }
}

extension Habit {
    func isDone(on date: Date = Date()) -> Bool { days.contains(DayKey.key(date)) }

    private var sortedDates: [Date] {
        days.compactMap { DayKey.formatter.date(from: $0) }.sorted()
    }

    /// Цепочка не рвётся между датами a и b (a раньше b), если не пропущено ничего обязательное.
    /// Для сегодняшнего дня без отметки b = сегодня: пока срок не вышел, стрик жив.
    private func continues(_ a: Date, _ b: Date) -> Bool {
        let cal = Calendar.current
        let gap = cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
        switch schedule.kind {
        case .daily:
            return gap <= 1
        case .everyN:
            return gap <= max(schedule.interval, 1)
        case .weekdays:
            if gap <= 1 { return true }
            if schedule.weekdays.isEmpty { return false }
            for i in 1..<gap {
                guard let d = cal.date(byAdding: .day, value: i, to: a) else { continue }
                if schedule.weekdays.contains(cal.component(.weekday, from: d)) { return false }
            }
            return true
        }
    }

    /// Текущая серия отметок. Не рвётся, пока вы укладываетесь в периодичность.
    var currentStreak: Int {
        let dates = sortedDates
        guard let last = dates.last, continues(last, Date()) else { return 0 }
        var n = 1
        var i = dates.count - 1
        while i > 0, continues(dates[i - 1], dates[i]) {
            n += 1
            i -= 1
        }
        return n
    }

    var bestStreak: Int {
        var best = 0, cur = 0
        var prev: Date?
        for d in sortedDates {
            if let p = prev, continues(p, d) { cur += 1 } else { cur = 1 }
            best = max(best, cur)
            prev = d
        }
        return best
    }

    /// Подпись под числом: «дней» для ежедневных, «раз» для остальных.
    func unit(_ n: Int) -> String {
        schedule.kind == .daily ? daysWord(n) : timesWord(n)
    }

    var scheduleText: String {
        switch schedule.kind {
        case .daily: return "Каждый день"
        case .everyN: return "Раз в \(schedule.interval) \(daysWord(schedule.interval))"
        case .weekdays:
            let names = Schedule.weekdayOrder.filter { schedule.weekdays.contains($0) }
                .compactMap { Schedule.weekdayNames[$0] }
            return names.isEmpty ? "Каждый день" : names.joined(separator: " ")
        }
    }
}

/// «1 раз», «2 раза», «5 раз».
func timesWord(_ n: Int) -> String {
    let m100 = n % 100, m10 = n % 10
    if (11...14).contains(m100) { return "раз" }
    switch m10 {
    case 2, 3, 4: return "раза"
    default: return "раз"
    }
}

/// Вехи стрика: к ним показывается прогресс.
enum Milestones {
    static let all = [3, 7, 14, 30, 60, 100, 200, 365, 500, 1000]
}

/// «1 день», «2 дня», «5 дней».
func daysWord(_ n: Int) -> String {
    let m100 = n % 100, m10 = n % 10
    if (11...14).contains(m100) { return "дней" }
    switch m10 {
    case 1: return "день"
    case 2, 3, 4: return "дня"
    default: return "дней"
    }
}

extension Habit {
    var totalDays: Int { days.count }

    var nextMilestone: Int {
        Milestones.all.first { $0 > currentStreak } ?? ((currentStreak / 1000) + 1) * 1000
    }
    var previousMilestone: Int { Milestones.all.last { $0 <= currentStreak } ?? 0 }
    var daysToNext: Int { nextMilestone - currentStreak }

    /// 0...1: доля пути от прошлой вехи до следующей.
    var progress: Double {
        let span = nextMilestone - previousMilestone
        return span > 0 ? Double(currentStreak - previousMilestone) / Double(span) : 1
    }

    var level: String {
        switch currentStreak {
        case 0: return "Старт"
        case 1..<3: return "Разгон"
        case 3..<7: return "Втягиваюсь"
        case 7..<14: return "Неделя"
        case 14..<30: return "Привычка"
        case 30..<60: return "Месяц"
        case 60..<100: return "Железная воля"
        case 100..<365: return "Сотня"
        default: return "Легенда"
        }
    }
}

enum HabitStorage {
    static var defaults: UserDefaults { UserDefaults(suiteName: appGroupID) ?? .standard }

    static func load() -> [Habit] {
        guard let data = defaults.data(forKey: "habits"),
              let habits = try? JSONDecoder().decode([Habit].self, from: data) else { return [] }
        return habits
    }

    static func save(_ habits: [Habit]) {
        if let data = try? JSONEncoder().encode(habits) {
            defaults.set(data, forKey: "habits")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func toggle(id: UUID, date: Date = Date()) {
        var habits = load()
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        let key = DayKey.key(date)
        if habits[i].days.contains(key) { habits[i].days.remove(key) } else { habits[i].days.insert(key) }
        save(habits)
    }
}

/// Кнопка в виджете: отмечает привычку, не открывая приложение.
struct ToggleHabitIntent: AppIntent {
    static let title: LocalizedStringResource = "Отметить привычку"

    @Parameter(title: "ID привычки")
    var habitID: String

    init() {}
    init(habitID: String) { self.habitID = habitID }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: habitID) { HabitStorage.toggle(id: id) }
        return .result()
    }
}
