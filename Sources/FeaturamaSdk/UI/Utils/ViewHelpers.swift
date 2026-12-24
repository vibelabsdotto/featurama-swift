import SwiftUI

private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

extension View {
    /// System font of this size at the default text size, following Dynamic Type.
    func scaledFont(_ size: CGFloat, _ weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, weight: weight))
    }

    @ViewBuilder
    func dismissesKeyboardOnScroll() -> some View {
        #if os(visionOS)
        self
        #else
        scrollDismissesKeyboard(.interactively)
        #endif
    }
}

extension FeaturamaStrings {
    /// Text for a failed action: the server's message if there is one, else a translated one.
    func message(for error: Error) -> String {
        switch error {
        case FeaturamaSdkError.networkError: return mutationError
        case FeaturamaSdkError.httpError(statusCode: _, message: let message?) where !message.isEmpty: return message
        case FeaturamaSdkError.conflict(message: let message): return message
        default: return self.error
        }
    }
}
