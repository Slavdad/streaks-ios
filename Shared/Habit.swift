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

    /// Текущий стрик: подряд идущие дни до сегодня. Если сегодня ещё не отмечено, считаем от вчера.
    var currentStreak: Int {
        let cal = Calendar.current
        var d = Date()
        if !days.contains(DayKey.key(d)) {
            d = cal.date(byAdding: .day, value: -1, to: d)!
        }
        var n = 0
        while days.contains(DayKey.key(d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d)!
        }
        return n
    }

    var bestStreak: Int {
        let cal = Calendar(identifier: .gregorian)
        let dates = days.compactMap { DayKey.formatter.date(from: $0) }.sorted()
        var best = 0, cur = 0
        var prev: Date?
        for d in dates {
            if let p = prev, cal.date(byAdding: .day, value: 1, to: p) == d { cur += 1 } else { cur = 1 }
            best = max(best, cur)
            prev = d
        }
        return best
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
