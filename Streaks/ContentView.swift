import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: HabitViewModel
    @State private var showAdd = false
    @State private var showBackup = false

    var body: some View {
        NavigationStack {
            Group {
                if store.habits.isEmpty {
                    ContentUnavailableView("Пока пусто", systemImage: "flame",
                                           description: Text("Нажмите «+», чтобы добавить первую привычку"))
                } else {
                    List {
                        ForEach(store.habits) { habit in
                            HabitRow(habit: habit)
                        }
                        .onDelete(perform: store.delete)
                    }
                }
            }
            .navigationTitle("Стрики")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showBackup = true } label: { Image(systemName: "externaldrive") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showAdd) { AddHabitView() }
            .sheet(isPresented: $showBackup) { BackupView() }
        }
    }
}

struct HabitRow: View {
    @EnvironmentObject var store: HabitViewModel
    let habit: Habit

    var body: some View {
        HStack(spacing: 12) {
            Text(habit.emoji).font(.largeTitle)
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name).font(.headline)
                Text("🔥 \(habit.currentStreak) · рекорд \(habit.bestStreak)")
                    .font(.subheadline).foregroundStyle(.secondary)
                WeekDots(habit: habit)
            }
            Spacer()
            Button {
                store.toggle(habit)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                Image(systemName: habit.isDone() ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34))
                    .foregroundStyle(habit.isDone() ? .orange : .secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

struct WeekDots: View {
    let habit: Habit
    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<7, id: \.self) { i in
                let date = Calendar.current.date(byAdding: .day, value: i - 6, to: Date())!
                Circle()
                    .fill(habit.isDone(on: date) ? Color.orange : Color.gray.opacity(0.25))
                    .frame(width: 9, height: 9)
            }
        }
    }
}

struct AddHabitView: View {
    @EnvironmentObject var store: HabitViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var emoji = "💪"

    var body: some View {
        NavigationStack {
            Form {
                TextField("Название (например, Читать)", text: $name)
                TextField("Эмодзи", text: $emoji)
            }
            .navigationTitle("Новая привычка")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить") {
                        store.add(name: name.trimmingCharacters(in: .whitespaces), emoji: String(emoji.prefix(2)))
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct BackupView: View {
    @EnvironmentObject var store: HabitViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Резервная копия") {
                    ShareLink("Экспортировать (сохранить в Файлы / отправить себе)",
                              item: store.exportJSON())
                    Button("Восстановить из буфера обмена") {
                        let ok = store.importJSON(UIPasteboard.general.string ?? "")
                        message = ok ? "Готово, привычки восстановлены" : "В буфере нет корректной копии"
                    }
                }
                Section {
                    Text("Скопируйте текст копии, затем нажмите «Восстановить». Делайте копию время от времени: при удалении приложения данные пропадают.")
                        .font(.footnote).foregroundStyle(.secondary)
                    if !message.isEmpty { Text(message) }
                }
            }
            .navigationTitle("Копия данных")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Закрыть") { dismiss() } } }
        }
    }
}
