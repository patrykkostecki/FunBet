import SwiftUI

/// Wybór awatara — wspólny dla onboardingu i innych miejsc.
struct AvatarPicker: View {
    @Binding var selection: String

    static let avatars = [
        "flame.fill", "bolt.fill", "star.fill", "crown.fill",
        "gamecontroller.fill", "soccerball", "trophy.fill", "heart.fill",
        "cat.fill", "dog.fill", "bird.fill", "tortoise.fill",
        "pawprint.fill", "leaf.fill", "moon.stars.fill", "sun.max.fill"
    ]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8), spacing: 10) {
            ForEach(Self.avatars, id: \.self) { candidate in
                Button {
                    selection = candidate
                } label: {
                    Image(systemName: candidate)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(selection == candidate ? Color.white : .secondary)
                        .frame(width: 36, height: 36)
                        .background(
                            Circle().fill(selection == candidate ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Color.white.opacity(0.06)))
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Pierwsze uruchomienie — tworzenie konta gracza.
struct OnboardingView: View {
    @EnvironmentObject var online: OnlineStore
    @State private var name = ""
    @State private var avatar = "flame.fill"

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 22) {
                Spacer()

                VStack(spacing: 8) {
                    AvatarView(symbol: avatar, size: 84)
                    Text("Witaj w FunBuk!")
                        .font(.largeTitle.weight(.black))
                    Text("Typuj prawdziwe mecze ze znajomymi.\nWirtualne monety, zero pieniędzy — sama zabawa.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("Twoja nazwa gracza")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    TextField("np. Patryk", text: $name)
                        .font(.headline)
                        .padding(14)
                        .glassCard(corner: 14)

                    Text("Awatar")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    AvatarPicker(selection: $avatar)
                }
                .padding(16)
                .glassCard()

                GradientButton(
                    title: online.busy ? "Tworzę konto…" : "Stwórz konto",
                    disabled: name.trimmingCharacters(in: .whitespaces).isEmpty || online.busy
                ) {
                    Task { await online.createProfile(name: name.trimmingCharacters(in: .whitespaces), avatar: avatar) }
                }

                Text("Konto jest powiązane z Twoim iCloud — bez haseł i rejestracji.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()
            }
            .padding(.horizontal, 22)
        }
    }
}

/// Ekran pokazywany, gdy nie można korzystać z trybu online.
struct ICloudGateView: View {
    @EnvironmentObject var online: OnlineStore
    let message: String

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 18) {
                Image(systemName: "icloud.slash")
                    .font(.system(size: 52, weight: .medium))
                    .foregroundStyle(Theme.accentGradient)

                Text("Potrzebne iCloud")
                    .font(.title2.weight(.bold))

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                GradientButton(title: "Spróbuj ponownie") {
                    Task { await online.bootstrap() }
                }
                .padding(.top, 6)
            }
            .padding(26)
            .glassCard()
            .padding(.horizontal, 24)
        }
    }
}
