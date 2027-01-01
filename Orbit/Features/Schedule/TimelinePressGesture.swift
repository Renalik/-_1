import SwiftUI
import UIKit

/// Долгое нажатие с протяжкой для шкалы (3.2).
///
/// Берём UIKit-распознаватель, а не `LongPressGesture.sequenced(before: DragGesture())`: SwiftUI-связка
/// внутри `ScrollView` то глушит прокрутку, то теряет палец. Здесь всё по правилам UIKit: пока палец
/// не продержался `minimumDuration`, прокрутка спокойно забирает касание; после срабатывания прокрутка
/// для этого касания выключается, и палец ведёт только блок.
struct TimelinePressGesture: UIGestureRecognizerRepresentable {
    enum Phase: Sendable {
        case began, changed, ended, cancelled
    }

    var minimumDuration: TimeInterval = ScheduleTokens.pressDuration
    var isEnabled = true
    /// Точка — в координатах вида, к которому привязан жест. На `.began` можно вернуть `false`,
    /// тогда жест отменяется (например, палец попал в блок, который двигать нельзя).
    var onEvent: @MainActor (Phase, CGPoint) -> Bool

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = minimumDuration
        recognizer.allowableMovement = ScheduleTokens.pressAllowableMovement
        recognizer.numberOfTouchesRequired = 1
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.minimumPressDuration = minimumDuration
        if recognizer.isEnabled != isEnabled { recognizer.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let point = context.converter.localLocation
        switch recognizer.state {
        case .began:
            if !onEvent(.began, point) {
                // Переключение `isEnabled` — штатный способ UIKit отменить распознаватель на ходу.
                recognizer.isEnabled = false
                recognizer.isEnabled = true
            }
        case .changed:
            _ = onEvent(.changed, point)
        case .ended:
            _ = onEvent(.ended, point)
        case .cancelled, .failed:
            _ = onEvent(.cancelled, point)
        default:
            break
        }
    }
}
