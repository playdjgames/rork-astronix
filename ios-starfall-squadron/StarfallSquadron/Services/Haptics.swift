import UIKit

/// Thin wrapper around UIFeedbackGenerator so gameplay code stays readable.
enum Haptics {
    private static let impactLight = UIImpactFeedbackGenerator(style: .light)
    private static let impactMedium = UIImpactFeedbackGenerator(style: .medium)
    private static let impactHeavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notification = UINotificationFeedbackGenerator()

    static var isEnabled: Bool = true

    static func prepare() {
        impactLight.prepare()
        impactMedium.prepare()
        impactHeavy.prepare()
    }

    static func light() {
        guard isEnabled else { return }
        impactLight.impactOccurred(intensity: 0.7)
    }

    static func medium() {
        guard isEnabled else { return }
        impactMedium.impactOccurred()
    }

    static func heavy() {
        guard isEnabled else { return }
        impactHeavy.impactOccurred()
    }

    static func success() {
        guard isEnabled else { return }
        notification.notificationOccurred(.success)
    }

    static func warning() {
        guard isEnabled else { return }
        notification.notificationOccurred(.warning)
    }
}
