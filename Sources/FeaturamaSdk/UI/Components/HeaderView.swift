import SwiftUI

struct HeaderView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let onClose: (() -> Void)?
    var title: String? = nil
    var isBack = false

    var body: some View {
        HStack {
            Button(action: { onClose?() }) {
                if onClose != nil {
                    Image(systemName: isBack ? "chevron.left" : "xmark")
                        .scaledFont(isBack ? 17 : 16, .semibold)
                        .foregroundColor(theme.text)
                } else {
                    Color.clear.frame(width: 22, height: 22)
                }
            }
            .frame(width: 44, height: 44)
            .buttonStyle(.plain)
            .disabled(onClose == nil)
            .accessibilityLabel(isBack ? strings.back : strings.dismiss)
            .accessibilityHidden(onClose == nil)

            Spacer()

            Text(title ?? strings.title)
                .scaledFont(17, .semibold)
                .foregroundColor(theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityAddTraits(.isHeader)

            Spacer()

            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .padding(.top, 8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.border).frame(height: 0.5)
        }
    }
}
