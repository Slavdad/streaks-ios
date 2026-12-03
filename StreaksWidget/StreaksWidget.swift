import WidgetKit
import SwiftUI
import AppIntents

struct StreakEntry: TimelineEntry {
    let date: Date
    let habits: [Habit]
    var background: UIImage? = nil
    var dim: Double = 0.0
    var focus: Double = 0.85
}

/// Картинка на весь виджет; focus двигает обрезку по горизонтали, чтобы нужный объект остался в кадре.
struct FocusedImage: View {
    let image: UIImage
    let focus: Double

    var body: some View {
        GeometryReader { geo in
            let scale = max(geo.size.width / image.size.width, geo.size.height / image.size.height)
            let w = image.size.width * scale
            let h = image.size.height * scale
            Image(uiImage: image)
                .resizable()
                .frame(width: w, height: h)
                .offset(x: -(w - geo.size.width) * focus, y: -(h - geo.size.height) / 2)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .clipped()
        }
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        StreakEntry(date: Date(), habits: [Habit(name: "Читать", emoji: "📚", days: [DayKey.key(Date())])])
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(StreakEntry(date: Date(), habits: HabitStorage.load(),
                               background: WidgetBackground.load(), dim: WidgetBackground.dim,
                                focus: WidgetBackground.focus))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let entry = StreakEntry(date: Date(), habits: HabitStorage.load(),
                                background: WidgetBackground.load(), dim: WidgetBackground.dim,
                                focus: WidgetBackground.focus)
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
        } else if entry.background != nil {
            photoLayout(items: items)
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
                                Text(habit.unit(habit.currentStreak)).font(.caption2).foregroundStyle(.secondary)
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

    /// Вариант «Число в углу»: минимум текста, картинка остаётся видна.
    /// Нажатие на число или на привычку внизу отмечает день.
    private func photoLayout(items: [Habit]) -> some View {
        let main = items[0]
        let others = Array(items.dropFirst().prefix(2))
        let small = family == .systemSmall
        return VStack(alignment: .leading, spacing: 0) {
            Button(intent: ToggleHabitIntent(habitID: main.id.uuidString)) {
                HStack(spacing: 4) {
                    Image(systemName: main.isDone() ? "flame.fill" : "flame")
                        .font(.system(size: small ? 22 : 26))
                        .foregroundStyle(main.isDone() ? Color.orange : Color.white.opacity(0.9))
                        .contentTransition(.symbolEffect(.replace))
                    Text("\(main.currentStreak)")
                        .font(.system(size: small ? 38 : 46, weight: .black, design: .rounded))
                        .contentTransition(.numericText(value: Double(main.currentStreak)))
                    if !small {
                        Text("\(main.unit(main.currentStreak)) · \(main.name)")
                            .font(.footnote).padding(.leading, 2)
                    }
                }
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            if small {
                Text(main.name).font(.caption)
            } else {
                HStack(spacing: 14) {
                    ForEach(others) { h in
                        Button(intent: ToggleHabitIntent(habitID: h.id.uuidString)) {
                            HStack(spacing: 4) {
                                Text("\(h.name) \(h.currentStreak)")
                                if h.isDone() { Image(systemName: "checkmark.circle.fill").foregroundStyle(.orange) }
                            }
                            .font(.footnote)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.7), radius: 3, y: 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
                            FocusedImage(image: img, focus: entry.focus)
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
