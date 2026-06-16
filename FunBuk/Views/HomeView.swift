import SwiftUI

/// Plansza startowa — pokazuje się raz na wejściu; stąd wchodzi się do aplikacji.
struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var online: OnlineStore
    let go: (RootView.Tab) -> Void

    private var liveCount: Int {
        store.matches.filter { $0.status == .inPlay }.count
    }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bgBottom.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    heroHeader
                    content
                }
            }
            .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: - Hero

    private var heroHeader: some View {
        Color.clear
            .frame(height: 360)
            .background(
                Image("Hero")
                    .resizable()
                    .scaledToFill()
            )
            .clipped()
            .overlay(
                LinearGradient(
                    colors: [.clear, .clear, Theme.bgBottom.opacity(0.7), Theme.bgBottom],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 0) {
                        Text("fun").foregroundStyle(.white)
                        Text("buk").foregroundStyle(Theme.accent)
                    }
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .italic()
                    .kerning(-1)

                    Text("Typuj prawdziwe mecze. Rywalizuj ze znajomymi.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 26)
            }
    }

    // MARK: - Treść

    private var content: some View {
        VStack(spacing: 14) {
            greetingRow
            liveStrip
            menuGrid

            Text("Gra towarzyska — wirtualne monety, zero prawdziwych pieniędzy.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .padding(.horizontal)
        .padding(.top, 4)
        .padding(.bottom, 28)
    }

    private var greetingRow: some View {
        HStack(spacing: 12) {
            AvatarView(symbol: online.profile?.avatar ?? "person.fill", size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text("Cześć, \(online.profile?.name ?? "graczu")!")
                    .font(.headline)
                Text(online.isSoloActive ? "Grasz solo" : "Turniej: \(online.activeContextName ?? "—")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let member = online.activeMember {
                CoinBadge(coins: member.coins)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var liveStrip: some View {
        Button { go(.matches) } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(liveCount > 0 ? Theme.lose.opacity(0.18) : Color.white.opacity(0.06))
                        .frame(width: 40, height: 40)
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .foregroundStyle(liveCount > 0 ? Theme.lose : .secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(liveCount > 0 ? "\(liveCount) meczów na żywo" : "Przeglądaj mecze")
                        .font(.subheadline.weight(.bold))
                    Text(liveCount > 0 ? "Obstawiaj na żywo" : "Nadchodzące spotkania we wszystkich sportach")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    private var menuGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            MenuTile(icon: "soccerball", title: "Mecze", subtitle: "Obstawiaj wyniki",
                     badge: liveCount > 0 ? "\(liveCount) LIVE" : nil) { go(.matches) }
            MenuTile(icon: "ticket.fill", title: "Kupon",
                     subtitle: store.coupon.isEmpty ? "Pusty" : "\(store.coupon.count) typ(y)",
                     badge: store.coupon.isEmpty ? nil : "\(store.coupon.count)") { go(.coupon) }
            MenuTile(icon: "list.bullet.rectangle.fill", title: "Moje zakłady",
                     subtitle: "Aktywne i rozliczone", badge: nil) { go(.bets) }
            MenuTile(icon: "trophy.fill", title: "Turnieje",
                     subtitle: online.tournaments.isEmpty ? "Stwórz lub dołącz" : "\(online.tournaments.count) aktywnych",
                     badge: nil) { go(.tournaments) }
            MenuTile(icon: "person.crop.circle.fill", title: "Profil",
                     subtitle: "Statystyki i drużyny", badge: nil) { go(.profile) }
            MenuTile(icon: "person.2.fill", title: "Znajomi",
                     subtitle: online.friends.isEmpty ? "Dodaj znajomych" : "\(online.friends.count) znajomych",
                     badge: nil) { go(.profile) }
        }
    }
}

/// Kafelek menu na planszy startowej.
struct MenuTile: View {
    let icon: String
    let title: String
    let subtitle: String
    let badge: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: [Theme.accent, Theme.accent.opacity(0.65)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 44, height: 44)
                        Image(systemName: icon)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    if let badge {
                        Text(badge)
                            .font(.caption2.weight(.black))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.lose))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 116, alignment: .leading)
            .glassCard()
        }
        .buttonStyle(.plain)
    }
}
