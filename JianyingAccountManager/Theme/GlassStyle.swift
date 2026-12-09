import SwiftUI

/// 原生液态玻璃（iOS 26 `glassEffect`）+ iOS 17–25 Material 回退。
///
/// `glassEffect` / `GlassEffectContainer` / `.glass` 按钮样式只存在于 iOS 26 SDK。
/// GitHub Actions 的 Select Xcode 步骤会优先选用 `/Applications/Xcode_26*.app`（或更新的 26+），
/// 因此可以用 `#available(iOS 26, *)` 在运行时分支：iOS 26 走系统液态玻璃，更早系统走材质近似。
/// 部署目标仍为 iOS 17。
enum GlassStyle {
    static let cardRadius: CGFloat = 20
    static let barRadius: CGFloat = 28
}

/// 彩色背景，让液态玻璃有内容可折射。本身不是玻璃材质。
struct GlassBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0.12, green: 0.18, blue: 0.32),
                        Color(red: 0.08, green: 0.10, blue: 0.18),
                        Color(red: 0.16, green: 0.12, blue: 0.28)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0.86, green: 0.92, blue: 1.0),
                        Color(red: 0.93, green: 0.95, blue: 0.99),
                        Color(red: 0.90, green: 0.88, blue: 0.98)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .ignoresSafeArea()

            Circle()
                .fill(Color.cyan.opacity(colorScheme == .dark ? 0.22 : 0.18))
                .frame(width: 280, height: 280)
                .blur(radius: 60)
                .offset(x: -120, y: -220)

            Circle()
                .fill(Color.purple.opacity(colorScheme == .dark ? 0.20 : 0.14))
                .frame(width: 320, height: 320)
                .blur(radius: 70)
                .offset(x: 140, y: 80)

            Circle()
                .fill(Color.blue.opacity(colorScheme == .dark ? 0.12 : 0.10))
                .frame(width: 220, height: 220)
                .blur(radius: 50)
                .offset(x: 40, y: 320)
        }
    }
}

/// 卡片：先留内边距，再铺玻璃，玻璃覆盖含内边距的整块。
struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = GlassStyle.cardRadius

    func body(content: Content) -> some View {
        content
            .padding(14)
            .liquidGlassSurface(cornerRadius: cornerRadius)
    }
}

/// 圆角矩形表面。iOS 26 使用系统 `glassEffect`，否则 Material + 描边。
struct LiquidGlassSurfaceModifier: ViewModifier {
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            content
                .background {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(0.45),
                                            Color.white.opacity(0.08),
                                            Color.white.opacity(0.22)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1
                                )
                        }
                        .shadow(color: Color.black.opacity(0.18), radius: 16, y: 8)
                }
        }
    }
}

/// 胶囊表面（账号切换条等）。
struct LiquidGlassCapsuleModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: Capsule(style: .continuous))
        } else {
            content
                .background {
                    Capsule(style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                        }
                }
        }
    }
}

/// 列表行背景。iOS 26 用原生液态玻璃，旧系统用超薄材质。
struct GlassRowBackground: View {
    var cornerRadius: CGFloat = 12

    var body: some View {
        if #available(iOS 26.0, *) {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color.clear)
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
        }
    }
}

/// 把多块玻璃放进同一个 `GlassEffectContainer`，便于系统一起渲染、相邻时融合。
struct LiquidGlassCluster<Content: View>: View {
    var spacing: CGFloat?
    private let content: Content

    init(spacing: CGFloat? = 16, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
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

    /// iOS 26 的导航栏本身是液态玻璃。自定义 `toolbarBackground` 会盖住系统玻璃，因此只在旧系统上使用材质。
    @ViewBuilder
    func compatibleGlassToolbar() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            self.toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        }
    }

    /// iOS 26 使用系统玻璃按钮；旧系统回退到描边按钮或自绘胶囊。
    @ViewBuilder
    func liquidGlassButton(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent)
            } else {
                self.buttonStyle(GlassCapsuleButtonStyle())
            }
        }
    }
}

/// iOS 17–25 的胶囊按钮近似。iOS 26 请用 `liquidGlassButton()`。
struct GlassCapsuleButtonStyle: ButtonStyle {
    var tint: Color = .accentColor

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                    }
                    .overlay {
                        Capsule(style: .continuous)
                            .fill(tint.opacity(configuration.isPressed ? 0.28 : 0.18))
                    }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
