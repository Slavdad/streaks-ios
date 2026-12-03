import SwiftUI
import PhotosUI

struct ContentView: View {
    @EnvironmentObject var store: HabitViewModel
    @State private var showAdd = false
    @State private var showBackup = false
    @State private var showBG = false

    var body: some View {
        NavigationStack {
            Group {
                if store.habits.isEmpty {
                    ContentUnavailableView("Пока пусто", systemImage: "flame",
                                           description: Text("Нажмите «+», чтобы добавить первую привычку"))
                } else {
                    List {
                        ForEach(store.habits) { habit in
                            ZStack {
                                NavigationLink(destination: HabitDetailView(id: habit.id)) { EmptyView() }
                                    .opacity(0)
                                HabitRow(habit: habit)
                            }
                        }
                        .onDelete(perform: store.delete)
                    }
                }
            }
            .navigationTitle("Стрики")
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { showBackup = true } label: { Image(systemName: "externaldrive") }
                    Button { showBG = true } label: { Image(systemName: "photo") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .overlay {
                if let c = store.celebration {
                    CelebrationOverlay(celebration: c) {
                        withAnimation { store.celebration = nil }
                    }
                    .id(c.id)
                    .transition(.opacity)
                }
            }
            .sheet(isPresented: $showAdd) { AddHabitView() }
            .sheet(isPresented: $showBackup) { BackupView() }
            .sheet(isPresented: $showBG) { WidgetBackgroundView() }
        }
    }
}

struct WidgetBackgroundView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var item: PhotosPickerItem?
    @State private var preview: UIImage? = WidgetBackground.load()
    @State private var dim = WidgetBackground.dim
    @State private var focus = WidgetBackground.focus

    var body: some View {
        NavigationStack {
            Form {
                Section("Картинка на фоне виджета") {
                    if let preview {
                        Image(uiImage: preview)
                            .resizable().scaledToFill()
                            .frame(height: 150)
                            .overlay(Color.black.opacity(dim))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    PhotosPicker(selection: $item, matching: .images) {
                        Label("Выбрать фото", systemImage: "photo")
                    }
                    if preview != nil {
                        Button("Убрать фон", role: .destructive) {
                            WidgetBackground.remove()
                            preview = nil
                        }
                    }
                }
                Section("Положение в маленьком виджете (слева направо)") {
                    Slider(value: $focus, in: 0...1) { editing in
                        if !editing { WidgetBackground.focus = focus }
                    }
                }
                Section("Затемнение (чтобы текст читался)") {
                    Slider(value: $dim, in: 0...0.8) { editing in
                        if !editing { WidgetBackground.dim = dim }
                    }
                }
            }
            .navigationTitle("Фон виджета")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Закрыть") { dismiss() } } }
            .onChange(of: item) { _, new in
                Task {
                    if let data = try? await new?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        WidgetBackground.save(img)
                        preview = WidgetBackground.load()
                    }
                }
            }
        }
    }
}

/// Кольцо: в центре число дней стрика, дуга показывает путь до следующей вехи.
struct StreakRing: View {
    let streak: Int
    let progress: Double
    var size: CGFloat = 68
    var unit: String? = nil

    var body: some View {
        ZStack {
            Circle().stroke(Color.gray.opacity(0.2), lineWidth: size * 0.11)
            Circle()
                .trim(from: 0, to: max(progress, 0.02))
                .stroke(Color.orange, style: StrokeStyle(lineWidth: size * 0.11, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
            VStack(spacing: -2) {
                Text("\(streak)")
                    .font(.system(size: size * 0.36, weight: .black, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText(value: Double(streak)))
                    .animation(.spring(response: 0.5, dampingFraction: 0.7), value: streak)
                Text(unit ?? daysWord(streak))
                    .font(.system(size: size * 0.16))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct HabitRow: View {
    @EnvironmentObject var store: HabitViewModel
    let habit: Habit

    var body: some View {
        HStack(spacing: 14) {
            StreakRing(streak: habit.currentStreak, progress: habit.progress,
                       unit: habit.unit(habit.currentStreak))
            VStack(alignment: .leading, spacing: 4) {
                Text("\(habit.emoji) \(habit.name)").font(.headline)
                Text("🎯 до \(habit.nextMilestone) \(habit.unit(habit.nextMilestone)): ещё \(habit.daysToNext)")
                    .font(.footnote).foregroundStyle(.secondary)
                Text(habit.scheduleText).font(.caption2).foregroundStyle(.secondary)
                WeekDots(habit: habit)
            }
            Spacer(minLength: 0)
            Button {
                store.toggle(habit)
                            } label: {
                Image(systemName: habit.isDone() ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 34))
                    .foregroundStyle(habit.isDone() ? .orange : .secondary)
                    .symbolEffect(.bounce, value: habit.isDone())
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

struct HabitDetailView: View {
    @EnvironmentObject var store: HabitViewModel
    let id: UUID
    @State private var showEdit = false

    private var habit: Habit? { store.habits.first { $0.id == id } }

    var body: some View {
        if let habit {
            ScrollView {
                VStack(spacing: 22) {
                    StreakRing(streak: habit.currentStreak, progress: habit.progress, size: 190,
                               unit: habit.unit(habit.currentStreak))
                        .padding(.top, 12)

                    VStack(spacing: 4) {
                        Text(habit.level).font(.title2.bold())
                        Text("До \(habit.nextMilestone) \(habit.unit(habit.nextMilestone)) осталось \(habit.daysToNext)")
                            .foregroundStyle(.secondary)
                        Text(habit.scheduleText).font(.footnote).foregroundStyle(.secondary)
                        ProgressView(value: habit.progress).tint(.orange).padding(.horizontal, 40).padding(.top, 6)
                    }

                    HStack(spacing: 12) {
                        StatCard(title: "Сейчас", value: "\(habit.currentStreak)")
                        StatCard(title: "Рекорд", value: "\(habit.bestStreak)")
                        StatCard(title: "Всего дней", value: "\(habit.totalDays)")
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Последние 5 недель").font(.headline)
                        CalendarGrid(habit: habit)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Награды").font(.headline)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70))], spacing: 8) {
                            ForEach(Milestones.all.prefix(8), id: \.self) { m in
                                let got = habit.bestStreak >= m
                                Text(got ? "🏆 \(m)" : "🔒 \(m)")
                                    .font(.subheadline.bold())
                                    .padding(.vertical, 6).frame(maxWidth: .infinity)
                                    .background(got ? Color.orange.opacity(0.25) : Color.gray.opacity(0.15))
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    Button {
                        store.toggle(habit)
                                            } label: {
                        Label(habit.isDone() ? "Сегодня выполнено" : "Отметить сегодня",
                              systemImage: habit.isDone() ? "checkmark.circle.fill" : "circle")
                            .font(.headline).frame(maxWidth: .infinity).padding()
                            .background(habit.isDone() ? Color.orange : Color.orange.opacity(0.2))
                            .foregroundStyle(habit.isDone() ? .white : .orange)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding()
            }
            .navigationTitle("\(habit.emoji) \(habit.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Изменить") { showEdit = true }
                }
            }
            .sheet(isPresented: $showEdit) { AddHabitView(editing: habit) }
        }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 28, weight: .black, design: .rounded))
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(Color.gray.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

/// 35 дней (5 недель), последний ряд заканчивается сегодняшним днём.
struct CalendarGrid: View {
    let habit: Habit
    var body: some View {
        let cal = Calendar.current
        let dates = (0..<35).map { cal.date(byAdding: .day, value: $0 - 34, to: Date())! }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
            ForEach(dates, id: \.self) { date in
                let done = habit.isDone(on: date)
                let isToday = cal.isDateInToday(date)
                RoundedRectangle(cornerRadius: 6)
                    .fill(done ? Color.orange : Color.gray.opacity(0.2))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(
                        Text("\(cal.component(.day, from: date))")
                            .font(.caption2).foregroundStyle(done ? .white : .secondary)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .stroke(isToday ? Color.primary : .clear, lineWidth: 1.5))
            }
        }
    }
}

/// Создание и редактирование привычки. Периодичность можно менять в любой момент:
/// отметки не теряются, стрик пересчитывается по новым правилам.
struct AddHabitView: View {
    @EnvironmentObject var store: HabitViewModel
    @Environment(\.dismiss) private var dismiss
    let editing: Habit?
    @State private var name: String
    @State private var emoji: String
    @State private var schedule: Schedule

    init(editing: Habit? = nil) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _emoji = State(initialValue: editing?.emoji ?? "💪")
        _schedule = State(initialValue: editing?.schedule ?? Schedule())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название (например, Читать)", text: $name)
                    TextField("Эмодзи", text: $emoji)
                }
                Section("Как часто отмечать") {
                    Picker("Периодичность", selection: $schedule.kind) {
                        Text("Каждый день").tag(Schedule.Kind.daily)
                        Text("По дням недели").tag(Schedule.Kind.weekdays)
                        Text("Раз в несколько дней").tag(Schedule.Kind.everyN)
                    }
                    if schedule.kind == .weekdays {
                        HStack(spacing: 6) {
                            ForEach(Schedule.weekdayOrder, id: \.self) { d in
                                let on = schedule.weekdays.contains(d)
                                Button {
                                    if on { schedule.weekdays.remove(d) } else { schedule.weekdays.insert(d) }
                                } label: {
                                    Text(Schedule.weekdayNames[d] ?? "")
                                        .font(.footnote.bold())
                                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                                        .background(on ? Color.orange : Color.gray.opacity(0.2))
                                        .foregroundStyle(on ? .white : .primary)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if schedule.kind == .everyN {
                        Stepper("Каждые \(schedule.interval) \(daysWord(schedule.interval))",
                                value: $schedule.interval, in: 2...14)
                    }
                }
                Section {
                    Text(editing == nil
                         ? "Стрик не прервётся, пока вы отмечаетесь по этому расписанию."
                         : "Отметки сохранятся. Стрик пересчитается по новому расписанию.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(editing == nil ? "Новая привычка" : "Изменить привычку")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Добавить" : "Сохранить") {
                        let n = name.trimmingCharacters(in: .whitespaces)
                        let e = String(emoji.prefix(2))
                        if let editing {
                            store.update(id: editing.id, name: n, emoji: e, schedule: schedule)
                        } else {
                            store.add(name: n, emoji: e, schedule: schedule)
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                              || (schedule.kind == .weekdays && schedule.weekdays.isEmpty))
                }
            }
        }
        .presentationDetents([.large])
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
