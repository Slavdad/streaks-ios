import WidgetKit
import SwiftUI
import AppIntents

struct StreakEntry: TimelineEntry {
    let date: Date
    let habits: [Habit]
    var background: UIImage? = nil
    var dim: Double = 0.35
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: Date(), habits: [Habit(name: "Читать", emoji: "📚", days: [DayKey.key(Date())])])
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(StreakEntry(date: Date(), habits: HabitStorage.load(),
                               background: WidgetBackground.load(), dim: WidgetBackground.dim))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let entry = StreakEntry(date: Date(), habits: HabitStorage.load(),
                                background: WidgetBackground.load(), dim: WidgetBackground.dim)
        // Обновляем сразу после полуночи, чтобы кружки сбросились на новый день.
        let nextMidnight = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 60)
        completion(Timeline(entries: [entry], policy: .after(nextMidnight)))
    }
}

struct StreaksWidgetView: View {
    @Environment(\.widgetFamily) var family
    @Environment(\.colorScheme) var scheme
    let entry: StreakEntry

    var body: some View {
        // На картинке текст всегда светлый.
        content.environment(\.colorScheme, entry.background == nil ? scheme : .dark)
    }

    @ViewBuilder
    private var content: some View {
        let limit = family == .systemSmall ? 2 : 3
        let items = Array(entry.habits.prefix(limit))

        if items.isEmpty {
            Text("Добавьте привычку в приложении")
                .font(.footnote).multilineTextAlignment(.center)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(items) { habit in
                    let done = habit.isDone()
                    let milestone = done && Milestones.all.contains(habit.currentStreak)
                    HStack(spacing: 8) {
                        Text(milestone ? "🎉" : habit.emoji)
                        VStack(alignment: .leading, spacing: 2) {
                            if family != .systemSmall { Text(habit.name).font(.subheadline).lineLimit(1) }
                            HStack(alignment: .firstTextBaseline, spacing: 3) {
                                Text("\(habit.currentStreak)")
                                    .font(.system(size: 22, weight: .black, design: .rounded))
                                    .foregroundStyle(.orange)
                                    .contentTransition(.numericText(value: Double(habit.currentStreak)))
                                Text(daysWord(habit.currentStreak)).font(.caption2).foregroundStyle(.secondary)
                                if done {
                                    Text(milestone ? "🏆 веха!" : "🔥").font(.caption2.bold())
                                        .foregroundStyle(.orange)
                                }
                            }
                            ProgressView(value: habit.progress).tint(.orange)
                        }
                        Spacer(minLength: 0)
                        Button(intent: ToggleHabitIntent(habitID: habit.id.uuidString)) {
                            Image(systemName: habit.isDone() ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(habit.isDone() ? .orange : .secondary)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(done ? Color.orange.opacity(milestone ? 0.35 : 0.2) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 12))
                }
                Spacer(minLength: 0)
            }
        }
    }
}

@main
struct StreaksWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StreaksWidget", provider: Provider()) { entry in
            StreaksWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    if let img = entry.background {
                        ZStack {
                            Image(uiImage: img).resizable().scaledToFill()
                            Color.black.opacity(entry.dim)
                        }
                    } else {
                        Rectangle().fill(.fill.tertiary)
                    }
                }
        }
        .configurationDisplayName("Streaks")
        .description("Отмечайте привычки прямо с экрана.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
