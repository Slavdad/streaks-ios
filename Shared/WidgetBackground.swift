import UIKit
import WidgetKit

/// Фон виджета: картинка лежит файлом в общей группе, чтобы её видели и приложение, и виджет.
enum WidgetBackground {
    private static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("widget_bg.jpg")
    }

    /// Уменьшаем картинку: у виджетов жёсткий лимит памяти.
    static func save(_ image: UIImage) {
        guard let url = fileURL else { return }
        let maxSide: CGFloat = 900
        let k = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * k, height: image.size.height * k)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        try? resized.jpegData(compressionQuality: 0.75)?.write(to: url, options: .atomic)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func remove() {
        if let url = fileURL { try? FileManager.default.removeItem(at: url) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func load() -> UIImage? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    /// Затемнение картинки 0...0.8. По умолчанию выключено, чтобы картинка была видна.
    static var dim: Double {
        get { HabitStorage.defaults.object(forKey: "bgDim") as? Double ?? 0.0 }
        set {
            HabitStorage.defaults.set(newValue, forKey: "bgDim")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Положение картинки по горизонтали: 0 — левый край, 1 — правый (для узких виджетов).
    static var focus: Double {
        get { HabitStorage.defaults.object(forKey: "bgFocus") as? Double ?? 0.85 }
        set {
            HabitStorage.defaults.set(newValue, forKey: "bgFocus")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
