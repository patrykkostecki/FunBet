import SwiftUI

/// Logo aplikacji — stale widoczne w pasku nawigacji każdego ekranu.
struct LogoBadge: View {
    var body: some View {
        HStack(spacing: 0) {
            Text("fun")
                .foregroundStyle(.primary)
            Text("buk")
                .foregroundStyle(Theme.accent)
        }
        .font(.system(size: 20, weight: .heavy, design: .rounded))
        .italic()
        .kerning(-0.5)
        .lineLimit(1)
        .fixedSize()
        .accessibilityLabel("FunBuk")
    }
}

/// Rysowana moneta FunBuk — nie zależy od czcionki emoji.
struct CoinIcon: View {
    var size: CGFloat = 16

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(red: 1.0, green: 0.85, blue: 0.35), Color(red: 0.95, green: 0.62, blue: 0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .strokeBorder(Color(red: 1.0, green: 0.93, blue: 0.65), lineWidth: size * 0.07)
                .padding(size * 0.10)
            Text("F")
                .font(.system(size: size * 0.52, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.55, green: 0.33, blue: 0.02))
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.coin.opacity(0.4), radius: size * 0.15)
    }
}

/// Kwota monet z ikoną.
struct CoinAmount: View {
    let amount: Int
    var font: Font = .subheadline.weight(.bold)
    var color: Color = Theme.coin
    var iconSize: CGFloat = 15

    var body: some View {
        HStack(spacing: 5) {
            CoinIcon(size: iconSize)
            Text("\(amount)")
                .font(font)
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }
}

/// Saldo monet aktywnego gracza.
struct CoinBadge: View {
    let coins: Int

    var body: some View {
        CoinAmount(amount: coins)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .glassCapsule()
    }
}

/// Awatar gracza — symbol SF w kółku z akcentem.
struct AvatarView: View {
    let symbol: String
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.accent.opacity(0.88))
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct FilterChip: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? .white : .secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .background {
            if selected {
                Capsule().fill(Theme.accent)
            }
        }
        .glassCapsule()
    }
}

struct OddsButton: View {
    let label: String
    let odds: Double
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(selected ? .white.opacity(0.85) : .secondary)
                Text(odds.oddsString)
                    .font(.callout.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(selected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
        }
        .buttonStyle(.plain)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Theme.accentGradient)
                    .shadow(color: Theme.accent.opacity(0.5), radius: 8, y: 2)
            }
        }
        .glassCard(corner: 14)
        .animation(.spring(duration: 0.25), value: selected)
    }
}

struct TeamColumn: View {
    let name: String
    let badge: URL?

    var body: some View {
        VStack(spacing: 6) {
            AsyncImage(url: badge) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 36, height: 36)

            Text(name)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(maxWidth: .infinity)
        }
    }
}

/// Pozycja w rankingu — medal dla podium, numer dla reszty.
struct RankBadge: View {
    let rank: Int

    private var color: Color? {
        switch rank {
        case 1: return Color(red: 1.0, green: 0.80, blue: 0.25)
        case 2: return Color(red: 0.78, green: 0.80, blue: 0.85)
        case 3: return Color(red: 0.80, green: 0.52, blue: 0.25)
        default: return nil
        }
    }

    var body: some View {
        ZStack {
            if let color {
                Circle()
                    .fill(color.opacity(0.22))
                    .overlay(Circle().strokeBorder(color.opacity(0.7), lineWidth: 1.5))
                Image(systemName: "medal.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(color)
            } else {
                Text("\(rank)")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 30, height: 30)
    }
}

struct StatusBadge: View {
    let status: SlipStatus

    private var color: Color {
        switch status {
        case .open: return Theme.coin
        case .won: return Theme.win
        case .lost: return Theme.lose
        }
    }

    var body: some View {
        Text(status.label)
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .overlay(Capsule().strokeBorder(color.opacity(0.4), lineWidth: 1))
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Image("EmptyArt")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 96)
                    .opacity(0.85)
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.16))
                        .frame(width: 78, height: 78)
                    Circle()
                        .strokeBorder(Theme.accent.opacity(0.35), lineWidth: 1)
                        .frame(width: 78, height: 78)
                    Image(systemName: icon)
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            Text(title).font(.headline)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .glassCard()
        .padding(.top, 40)
    }
}

struct GradientButton: View {
    let title: String
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 13)
                        .fill(disabled ? Color.gray.opacity(0.3) : Theme.accent)
                )
        }
        .disabled(disabled)
    }
}

struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .glassCapsule()
            .shadow(radius: 10)
    }
}
