import SwiftUI

enum AppTheme {
    static let primaryAction = Color(red: 0.12, green: 0.58, blue: 0.44)
    static let secondaryAction = Color(red: 0.15, green: 0.40, blue: 0.72)

    static let disabledBackground = Color(.systemGray5)
    static let disabledForeground = Color(.systemGray2)
    static let disabledLabel = Color(.systemGray)

    static let activeIcon = primaryAction
    static let inactiveIcon = Color(.systemGray3)

    static let readableWidth: CGFloat = 720
}

private struct ReadableContentWidthModifier: ViewModifier {
    let maxWidth: CGFloat

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var containerWidth: CGFloat = 0

    func body(content: Content) -> some View {
        // Compact layouts (iPhone) keep their default insets untouched.
        if horizontalSizeClass == .regular, #available(iOS 18.0, *) {
            content
                .contentMargins(.horizontal, max(0, (containerWidth - maxWidth) / 2), for: .scrollContent)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { width in
                    containerWidth = width
                }
        } else {
            content
        }
    }
}

struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(backgroundColor(isPressed: configuration.isPressed))
            .foregroundStyle(isEnabled ? Color.white : AppTheme.disabledLabel)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColor, lineWidth: isEnabled ? 0 : 1)
            }
            .opacity(configuration.isPressed && isEnabled ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: isEnabled)
    }

    private func backgroundColor(isPressed: Bool) -> Color {
        guard isEnabled else { return AppTheme.disabledBackground }
        return AppTheme.primaryAction.opacity(isPressed ? 0.88 : 1)
    }

    private var borderColor: Color {
        isEnabled ? .clear : AppTheme.disabledForeground.opacity(0.5)
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(isEnabled ? Color(.secondarySystemBackground) : AppTheme.disabledBackground)
            .foregroundStyle(isEnabled ? AppTheme.primaryAction : AppTheme.disabledLabel)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isEnabled ? AppTheme.primaryAction.opacity(0.45) : AppTheme.disabledForeground.opacity(0.4), lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .opacity(configuration.isPressed && isEnabled ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: isEnabled)
    }
}

extension View {
    func primaryActionButton() -> some View {
        buttonStyle(PrimaryActionButtonStyle())
    }

    func secondaryActionButton() -> some View {
        buttonStyle(SecondaryActionButtonStyle())
    }

    /// Limits scrollable content to a comfortable reading width on wide screens (iPad),
    /// keeping the scroll area itself full width.
    func readableContentWidth(_ maxWidth: CGFloat = AppTheme.readableWidth) -> some View {
        modifier(ReadableContentWidthModifier(maxWidth: maxWidth))
    }

    func actionIconStyle(isActive: Bool) -> some View {
        foregroundStyle(isActive ? AppTheme.activeIcon : AppTheme.inactiveIcon)
            .symbolRenderingMode(.hierarchical)
    }
}
