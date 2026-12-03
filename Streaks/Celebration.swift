import SwiftUI

/// Праздник после отметки дня. Обычный день: короткая вспышка. Веха (3, 7, 14, 30…): большой экран.
struct Celebration: Identifiable, Equatable {
    let id = UUID()
    let streak: Int
    let milestone: Bool
    let phrase: String
    let unit: String

    static func make(streak: Int, unit: String) -> Celebration {
        let milestone = Milestones.all.contains(streak)
        let phrase: String
        if milestone {
            switch streak {
            case 3: phrase = "Хорошее начало"
            case 7: phrase = "Неделя без пропусков!"
            case 14: phrase = "Две недели, это уже привычка"
            case 30: phrase = "Целый месяц. Серьёзно круто"
            default: phrase = "Невероятно. Так держать!"
            }
        } else {
            phrase = ["Так держать!", "Ещё один день в копилке", "Огонь не гаснет",
                      "Вы в ударе", "Дисциплина побеждает", "Маленький шаг, большой результат"].randomElement()!
        }
        return Celebration(streak: streak, milestone: milestone, phrase: phrase, unit: unit)
    }
}

struct CelebrationOverlay: View {
    let celebration: Celebration
    let onDone: () -> Void

    @State private var appear = false
    @State private var shown: Int

    init(celebration: Celebration, onDone: @escaping () -> Void) {
        self.celebration = celebration
        self.onDone = onDone
        _shown = State(initialValue: max(celebration.streak - 1, 0))
    }

    var body: some View {
        ZStack {
            if celebration.milestone { Color.black.opacity(0.5).ignoresSafeArea() }
            ConfettiView(count: celebration.milestone ? 110 : 40)
            VStack(spacing: 8) {
                Text(celebration.milestone ? "🏆" : "🔥")
                    .font(.system(size: celebration.milestone ? 84 : 56))
                Text("\(shown)")
                    .font(.system(size: 88, weight: .black, design: .rounded))
                    .foregroundStyle(.orange)
                    .contentTransition(.numericText(value: Double(shown)))
                Text("\(celebration.unit) подряд")
                    .font(.title3.bold())
                Text(celebration.phrase)
                    .font(.subheadline).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(30)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
            .scaleEffect(appear ? 1 : 0.5)
            .opacity(appear ? 1 : 0)
        }
        .allowsHitTesting(celebration.milestone)
        .onTapGesture { onDone() }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { appear = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { shown = celebration.streak }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (celebration.milestone ? 3.0 : 1.8)) {
                onDone()
            }
        }
    }
}

struct ConfettiView: View {
    let count: Int

    struct Piece: Identifiable {
        let id = UUID()
        let x: CGFloat
        let drift: CGFloat
        let delay: Double
        let duration: Double
        let size: CGFloat
        let rotation: Double
        let color: Color
    }

    @State private var pieces: [Piece] = []
    @State private var go = false

    var body: some View {
        GeometryReader { geo in
            ForEach(pieces) { p in
                RoundedRectangle(cornerRadius: 2)
                    .fill(p.color)
                    .frame(width: p.size, height: p.size * 1.6)
                    .rotationEffect(.degrees(go ? p.rotation : 0))
                    .position(x: geo.size.width * p.x + (go ? p.drift : 0),
                              y: go ? geo.size.height + 40 : -20)
                    .animation(.easeIn(duration: p.duration).delay(p.delay), value: go)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            let colors: [Color] = [.orange, .yellow, .pink, .mint, .cyan, .purple, .red]
            pieces = (0..<count).map { _ in
                Piece(x: .random(in: 0...1), drift: .random(in: -60...60),
                      delay: .random(in: 0...0.5), duration: .random(in: 1.4...2.6),
                      size: .random(in: 6...11), rotation: .random(in: 180...720),
                      color: colors.randomElement()!)
            }
            DispatchQueue.main.async { go = true }
        }
    }
}
