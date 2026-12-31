import SwiftUI
import Darwin

struct MainMenuView: View {
    @AppStorage("quality") private var quality: Int = 1
    @State private var showGame = false
    @State private var showResetAlert = false
    @State private var showResetToast = false

    private var qualityTitle: String {
        switch quality {
        case 0: return "Качество: Низкое"
        case 1: return "Качество: Среднее"
        default: return "Качество: Высокое"
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(hex: 0x1B2A4A), location: 0.0),
                    .init(color: Color(hex: 0x3A6EA5), location: 0.25),
                    .init(color: Color(hex: 0x7FB3E0), location: 0.45),
                    .init(color: Color(hex: 0x4F8C46), location: 0.58),
                    .init(color: Color(hex: 0x265022), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                BlockLogoView()
                    .frame(width: 112, height: 112)
                    .padding(.top, 16)

                Text("BLOCKCRAFT")
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.55), radius: 4, x: 3, y: 3)
                    .padding(.top, 18)

                Text("VOXEL SANDBOX")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(4)
                    .foregroundColor(Color(hex: 0xCFE3FF))
                    .padding(.top, 6)

                Spacer(minLength: 24)

                VStack(spacing: 12) {
                    menuButton(
                        "▶  Играть",
                        background: Color(hex: 0x4CAF50),
                        border: Color.white,
                        height: 58,
                        fontSize: 22,
                        weight: .bold
                    ) {
                        showGame = true
                    }

                    menuButton(
                        qualityTitle,
                        background: Color(hex: 0x2E3A4F),
                        border: Color(hex: 0x8BB8E8),
                        height: 52,
                        fontSize: 18,
                        weight: .medium
                    ) {
                        quality = (quality + 1) % 3
                    }

                    menuButton(
                        "⟳  Сброс мира",
                        background: Color(hex: 0x2E3A4F),
                        border: Color(hex: 0x8BB8E8),
                        height: 52,
                        fontSize: 18,
                        weight: .medium
                    ) {
                        showResetAlert = true
                    }

                    menuButton(
                        "✕  Выход",
                        background: Color(hex: 0x2E3A4F),
                        border: Color(hex: 0x8BB8E8),
                        height: 52,
                        fontSize: 18,
                        weight: .medium
                    ) {
                        exit(0)
                    }
                }
                .padding(18)
                .frame(width: 300)
                .background(Color(hex: 0x0F1A2E).opacity(0.67))

                Spacer(minLength: 16)

                HStack {
                    Text("© Nikita-ios-debug")
                    Spacer()
                    Text("v6.0")
                }
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }

            if showResetToast {
                VStack {
                    Spacer()
                    Text("Мир сброшен")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .padding(.bottom, 64)
                }
                .transition(.opacity)
            }
        }
        .statusBarHidden(true)
        .fullScreenCover(isPresented: $showGame) {
            GameViewRepresentable(onExit: { showGame = false })
                .ignoresSafeArea()
        }
        .alert("Сброс мира", isPresented: $showResetAlert) {
            Button("Сбросить", role: .destructive) {
                SaveManager.reset()
                withAnimation {
                    showResetToast = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation {
                        showResetToast = false
                    }
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Удалить сохранение? Мир будет сгенерирован заново.")
        }
    }

    private func menuButton(
        _ title: String,
        background: Color,
        border: Color,
        height: CGFloat,
        fontSize: CGFloat,
        weight: Font.Weight,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: weight))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(background)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(border, lineWidth: 2)
                )
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

private struct BlockLogoView: View {
    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                Color(hex: 0x1F3B73)

                Path { p in
                    p.move(to: CGPoint(x: 0.5 * s, y: 0.1852 * s))
                    p.addLine(to: CGPoint(x: 0.8148 * s, y: 0.3704 * s))
                    p.addLine(to: CGPoint(x: 0.5 * s, y: 0.5556 * s))
                    p.addLine(to: CGPoint(x: 0.1852 * s, y: 0.3704 * s))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0x5CBF3A))

                Path { p in
                    p.move(to: CGPoint(x: 0.1852 * s, y: 0.3704 * s))
                    p.addLine(to: CGPoint(x: 0.5 * s, y: 0.5556 * s))
                    p.addLine(to: CGPoint(x: 0.5 * s, y: 0.8519 * s))
                    p.addLine(to: CGPoint(x: 0.1852 * s, y: 0.6667 * s))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0x7A4E2D))

                Path { p in
                    p.move(to: CGPoint(x: 0.8148 * s, y: 0.3704 * s))
                    p.addLine(to: CGPoint(x: 0.5 * s, y: 0.5556 * s))
                    p.addLine(to: CGPoint(x: 0.5 * s, y: 0.8519 * s))
                    p.addLine(to: CGPoint(x: 0.8148 * s, y: 0.6667 * s))
                    p.closeSubpath()
                }
                .fill(Color(hex: 0x5E3A20))
            }
            .frame(width: s, height: s)
            .clipShape(RoundedRectangle(cornerRadius: s * 0.18))
            .shadow(color: .black.opacity(0.35), radius: 10, x: 0, y: 6)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

private extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
