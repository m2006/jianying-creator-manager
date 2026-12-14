import SwiftUI
import UIKit

/// 简洁统一的设计系统：系统分组背景 + 纯色圆角卡片 + 轻描边。
/// 所有页面共用这些修饰器，保证界面干净整洁。
enum GlassStyle {
    static let cardRadius: CGFloat = 18
    static let barRadius: CGFloat = 24
    static let card = Color(.secondarySystemGroupedBackground)
    static let page = Color(.systemGroupedBackground)
    static let separator = Color.primary.opacity(0.07)
}

struct GlassBackground: View {
    var body: some View {
        ZStack {
            GlassStyle.page.ignoresSafeArea()
            LinearGradient(
                colors: [
                    Color.accentColor.opacity(0.07),
                    Color.clear,
                    Color.accentColor.opacity(0.03)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = GlassStyle.cardRadius

    func body(content: Content) -> some View {
        content
            .padding(16)
            .liquidGlassSurface(cornerRadius: cornerRadius)
    }
}

struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(GlassStyle.card)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(GlassStyle.separator, lineWidth: 1)
                    }
            }
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background {
                Capsule(style: .continuous)
                    .fill(GlassStyle.card)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(GlassStyle.separator, lineWidth: 1)
                    }
            }
    }
}

struct GlassRowBackground: View {
    var cornerRadius: CGFloat = 12

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(GlassStyle.card)
    }
}

struct LiquidGlassCluster<Content: View>: View {
    var spacing: CGFloat?
    private let content: Content

    init(spacing: CGFloat? = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        content
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = GlassStyle.cardRadius) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius))
    }

    func liquidGlassSurface(cornerRadius: CGFloat = GlassStyle.cardRadius) -> some View {
        modifier(LiquidGlassSurfaceModifier(cornerRadius: cornerRadius))
    }

    func liquidGlassCapsule() -> some View {
        modifier(LiquidGlassCapsuleModifier())
    }

    func glassPageBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(GlassBackground())
    }

    @ViewBuilder
    func compatibleGlassToolbar() -> some View {
        self.toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(GlassStyle.page, for: .navigationBar)
    }

    @ViewBuilder
    func liquidGlassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else if prominent {
            self.buttonStyle(.borderedProminent)
        } else {
            self.buttonStyle(GlassCapsuleButtonStyle())
        }
    }
}

struct GlassCapsuleButtonStyle: ButtonStyle {
    var tint: Color = .accentColor

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background {
                Capsule(style: .continuous)
                    .fill(tint.opacity(configuration.isPressed ? 0.2 : 0.12))
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(tint.opacity(0.25), lineWidth: 1)
                    }
            }
            .foregroundStyle(tint)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
