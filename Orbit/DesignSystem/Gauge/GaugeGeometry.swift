import Foundation

/// Геометрия прогресс-бара 270° (§4.2), общая для всех пяти стилей (§10.1).
///
/// Дуга от 135° до 405° по часовой (0° = 3 часа, ось Y вниз, как в SwiftUI): начало в нижней левой точке,
/// конец в нижней правой, вырез 90° смотрит строго вниз. Чистый тип — считается в тестах.
struct GaugeGeometry: Equatable, Sendable {
    /// Начало дуги, градусы.
    static let startDegrees: Double = 135
    /// Длина дуги, градусы.
    static let sweepDegrees: Double = 270
    /// Конец дуги, градусы (405° = 45° следующего оборота).
    static let endDegrees: Double = startDegrees + sweepDegrees
    /// Доля окружности, которую занимает дуга (для `trim`).
    static let arcFraction: Double = sweepDegrees / 360

    /// Сторона квадрата, в который вписан прогресс-бар.
    var side: CGFloat
    /// Толщина дуги (у каждого стиля своя: «Ореол» 22, «Стекло» 28…).
    var lineWidth: CGFloat

    init(side: CGFloat, lineWidth: CGFloat) {
        self.side = max(side, 0)
        self.lineWidth = max(lineWidth, 0)
    }

    var center: CGPoint { CGPoint(x: side / 2, y: side / 2) }

    /// Радиус средней линии дуги: дуга целиком помещается в квадрат.
    var radius: CGFloat { max(side / 2 - lineWidth / 2, 0) }

    /// Угол для доли 0…1 (значения за пределами зажимаются).
    static func degrees(for progress: Double) -> Double {
        startDegrees + sweepDegrees * min(max(progress, 0), 1)
    }

    /// Точка средней линии дуги для доли 0…1 — голова дуги, частицы «100 %».
    func point(for progress: Double) -> CGPoint {
        point(atDegrees: Self.degrees(for: progress), radius: radius)
    }

    func point(atDegrees degrees: Double, radius: CGFloat) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: center.x + radius * CGFloat(cos(radians)),
                       y: center.y + radius * CGFloat(sin(radians)))
    }

    /// Нижняя точка концов дуги (по внешнему краю круглого конца) — до неё по высоте доходят подписи выреза.
    var endsBottomY: CGFloat {
        point(for: 0).y + lineWidth / 2
    }

    /// Зазор между подписями выреза и круглыми концами дуги / друг другом.
    static let cutoutGap: CGFloat = 4

    /// Полуширина выреза на уровне концов дуги: от центра до внутреннего края круглого конца.
    var cutoutHalfWidth: CGFloat {
        max(point(for: 1).x - center.x - lineWidth / 2 - Self.cutoutGap, 0)
    }

    /// Центр подписи в вырезе под дугой: слева («прошло», «выполнено») или справа («осталось»).
    /// По вертикали — на уровне концов дуги, по горизонтали — посередине между центром и концом.
    func cutoutLabelCenter(leading: Bool) -> CGPoint {
        let half = cutoutHalfWidth
        let dx = (half + Self.cutoutGap / 2) / 2
        return CGPoint(x: center.x + (leading ? -dx : dx), y: point(for: 0).y)
    }

    /// Ширина, доступная одной подписи выреза (подписи не заходят на дугу и друг на друга).
    var cutoutLabelWidth: CGFloat {
        max(cutoutHalfWidth - Self.cutoutGap / 2, 0)
    }

    /// Ширина текста в центре (название задачи), чтобы он не залезал на дугу.
    var innerTextWidth: CGFloat {
        max((radius - lineWidth / 2) * 2 * 0.78, 0)
    }
}
