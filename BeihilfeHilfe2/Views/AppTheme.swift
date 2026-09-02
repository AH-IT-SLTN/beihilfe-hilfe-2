import SwiftUI

enum AppTheme {
    /// Darker mint/teal for readable prominent buttons (pastel brand stays in assets)
    static let primaryAction = Color(red: 0.12, green: 0.58, blue: 0.44)
    static let secondaryAction = Color(red: 0.15, green: 0.40, blue: 0.72)
}

struct PrimaryActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(AppTheme.primaryAction.opacity(configuration.isPressed ? 0.85 : 1))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct SecondaryActionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Color(.secondarySystemBackground).opacity(configuration.isPressed ? 0.85 : 1))
            .foregroundStyle(AppTheme.primaryAction)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(AppTheme.primaryAction.opacity(0.35), lineWidth: 1.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

extension View {
    func primaryActionButton() -> some View {
        buttonStyle(PrimaryActionButtonStyle())
    }

    func secondaryActionButton() -> some View {
        buttonStyle(SecondaryActionButtonStyle())
    }
}
