import SwiftUI

struct OnboardingView: View {
    @State private var isAnimating = false
    @AppStorage("hasCompletedOnboarding") private var hasStarted = false
    
    // Mesh Gradient colors
    let colors: [Color] = [
        Color(red: 0.15, green: 0.10, blue: 0.35),
        Color(red: 0.05, green: 0.05, blue: 0.15),
        Color(red: 0.35, green: 0.15, blue: 0.45),
        Color(red: 0.05, green: 0.05, blue: 0.15),
    ]

    var body: some View {
        if hasStarted {
            MainTabView()
        } else {
        ZStack {
            // Background mesh gradient fallback (iOS 17+)
            if #available(iOS 18.0, *) {
                MeshGradient(width: 3, height: 3, points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [isAnimating ? 0.3 : 0.7, 0.5], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1]
                ], colors: [
                    colors[0], colors[1], colors[2],
                    colors[1], colors[2], colors[0],
                    colors[3], colors[0], colors[1]
                ])
                .ignoresSafeArea()
                .onAppear {
                    withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                        isAnimating.toggle()
                    }
                }
            } else {
                LinearGradient(
                    colors: colors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            }
            
            // Overlay to dim background slightly
            Color.black.opacity(0.3).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer().frame(height: 60)

                    // App icon area
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.45, green: 0.55, blue: 1.0),
                                        Color(red: 0.65, green: 0.45, blue: 0.95)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 110, height: 110)
                            .shadow(color: .purple.opacity(0.6), radius: 25, y: 10)

                        if #available(iOS 17.0, *) {
                            Image(systemName: "shield.checkered")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundStyle(.white)
                                .symbolEffect(.bounce, options: .repeating)
                        } else {
                            Image(systemName: "shield.checkered")
                                .font(.system(size: 48, weight: .medium))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(.bottom, 24)
                    .scaleEffect(isAnimating ? 1.05 : 1.0)
                    .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: isAnimating)

                    Text("Privacy Gateway")
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                        .padding(.bottom, 12)

                    Text("Strip hidden metadata\nbefore sharing photos and videos")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 48)

                    // Feature cards
                    VStack(spacing: 16) {
                        FeatureRow(
                            icon: "location.slash.fill",
                            iconColor: Color(red: 1.0, green: 0.45, blue: 0.45),
                            title: "Strip Metadata",
                            subtitle: "Remove GPS, device info, and timestamps from your media"
                        )

                        FeatureRow(
                            icon: "video.badge.checkmark",
                            iconColor: Color(red: 0.45, green: 0.7, blue: 1.0),
                            title: "Clean Videos",
                            subtitle: "Strip hidden metadata from videos before sharing"
                        )

                        FeatureRow(
                            icon: "square.and.arrow.up.on.square",
                            iconColor: Color(red: 0.55, green: 0.85, blue: 0.55),
                            title: "Share Securely",
                            subtitle: "Use the Share Sheet from any app to clean media on the fly"
                        )
                    }
                    .padding(.horizontal, 24)

                    Spacer().frame(height: 50)

                    // Get Started button using new style
                    Button(action: {
                        hasStarted = true
                    }) {
                        Label("Get Started", systemImage: "arrow.right.circle.fill")
                    }
                    .buttonStyle(GlassButtonStyle())
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)

                    // How to use via share sheet
                    VStack(spacing: 12) {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.white.opacity(0.6))
                            Text("Or use via Share Sheet")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.6))
                        }

                        Text("Open a photo or video → tap **Share** → select **Privacy Gateway**")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
                    .glassCard(cornerRadius: 16)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            } // ScrollView end
        } // ZStack end
        } // else end
    } // body end
} // Struct end

// MARK: - Feature Row

private struct FeatureRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.2))
                    .frame(width: 52, height: 52)
                    .overlay(
                        Circle().stroke(iconColor.opacity(0.3), lineWidth: 1)
                    )

                Image(systemName: icon)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)

                Text(subtitle)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(16)
        .glassCard(cornerRadius: 20)
    }
}

#Preview {
    OnboardingView()
}
