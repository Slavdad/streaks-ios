import SwiftUI

@main
struct StreaksApp: App {
    @StateObject private var store = HabitViewModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .onChange(of: phase) { _, new in
                    if new == .active { store.reload() } // виджет мог изменить данные
                }
        }
    }
}

final class HabitViewModel: ObservableObject {
    @Published var habits: [Habit] = HabitStorage.load()
    @Published var celebration: Celebration?

    func reload() { habits = HabitStorage.load() }

    func add(name: String, emoji: String, schedule: Schedule = Schedule()) {
        habits.append(Habit(name: name, emoji: emoji.isEmpty ? "🔥" : emoji, schedule: schedule))
        HabitStorage.save(habits)
    }

    /// Меняет название, эмодзи и периодичность. Отметки остаются как были.
    func update(id: UUID, name: String, emoji: String, schedule: Schedule) {
        guard let i = habits.firstIndex(where: { $0.id == id }) else { return }
        habits[i].name = name
        habits[i].emoji = emoji.isEmpty ? "🔥" : emoji
        habits[i].schedule = schedule
        HabitStorage.save(habits)
    }

    func toggle(_ habit: Habit) {
        let wasDone = habit.isDone()
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            HabitStorage.toggle(id: habit.id)
            reload()
        }
        guard !wasDone, let updated = habits.first(where: { $0.id == habit.id }) else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred() // отмену отметки не празднуем
            return
        }
        let c = Celebration.make(streak: updated.currentStreak, unit: updated.unit(updated.currentStreak))
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        if c.milestone { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        withAnimation { celebration = c }
    }

    func delete(at offsets: IndexSet) {
        habits.remove(atOffsets: offsets)
        HabitStorage.save(habits)
    }

    func exportJSON() -> String {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(habits) else { return "[]" }
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    @discardableResult
    func importJSON(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let items = try? JSONDecoder().decode([Habit].self, from: data) else { return false }
        habits = items
        HabitStorage.save(habits)
        return true
    }
}
