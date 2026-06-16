import SwiftUI

struct BetSlipView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var online: OnlineStore
    @State private var stake = 100
    @FocusState private var stakeFocused: Bool

    private var member: TournamentMember? { online.activeMember }

    private var canPlace: Bool {
        guard let member else { return false }
        return !store.coupon.isEmpty && stake > 0 && stake <= member.coins && !online.busy
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                if store.coupon.isEmpty {
                    ScrollView {
                        EmptyState(
                            icon: "ticket",
                            title: "Pusty kupon",
                            subtitle: "Wybierz typy (1, X lub 2) na liście meczów,\na pojawią się tutaj."
                        )
                        .padding(.horizontal)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            tournamentBanner

                            ForEach(store.coupon) { selection in
                                SelectionRow(selection: selection) {
                                    withAnimation { store.removeSelection(selection) }
                                }
                            }

                            stakeSection
                            summarySection

                            GradientButton(
                                title: placeButtonTitle,
                                disabled: !canPlace
                            ) {
                                stakeFocused = false
                                Task {
                                    let placed = await online.placeBet(selections: store.coupon, stake: stake)
                                    if placed { store.coupon = [] }
                                }
                            }
                            .padding(.top, 4)

                            Text("Gra towarzyska — monety są wirtualne i nie mają żadnej wartości pieniężnej.")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .multilineTextAlignment(.center)
                                .padding(.top, 8)
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("Kupon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    LogoBadge()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let member {
                        CoinBadge(coins: member.coins)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var tournamentBanner: some View {
        if online.isSoloActive {
            HStack(spacing: 8) {
                Image(systemName: "person.fill")
                    .foregroundStyle(Theme.coin)
                Text("Stawiasz solo — na własne konto")
                    .font(.footnote.weight(.semibold))
                Spacer()
            }
            .padding(12)
            .glassCard(corner: 14)
        } else if let tournament = online.activeTournament {
            HStack(spacing: 8) {
                Image(systemName: "trophy.fill")
                    .foregroundStyle(Theme.coin)
                Text("Stawiasz w: \(tournament.name)")
                    .font(.footnote.weight(.semibold))
                Spacer()
            }
            .padding(12)
            .glassCard(corner: 14)
        } else {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.coin)
                Text("Wybierz tryb gry w zakładce Turnieje (solo albo turniej).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .glassCard(corner: 14)
        }
    }

    private var placeButtonTitle: String {
        guard online.activeMember != nil else { return "Wybierz tryb gry" }
        guard let member else { return "Brak gracza" }
        if store.coupon.isEmpty { return "Dodaj typy" }
        if stake <= 0 { return "Podaj stawkę" }
        if stake > member.coins { return "Za mało monet" }
        if online.busy { return "Stawiam…" }
        return "Postaw za \(stake) monet"
    }

    private var stakeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Stawka")
                .font(.subheadline.weight(.bold))

            HStack {
                TextField("0", value: $stake, format: .number)
                    .keyboardType(.numberPad)
                    .focused($stakeFocused)
                    .font(.title2.weight(.bold))
                    .monospacedDigit()
                CoinIcon(size: 22)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassCard(corner: 14)

            HStack(spacing: 8) {
                ForEach([50, 100, 250, 500], id: \.self) { amount in
                    FilterChip(label: "\(amount)", selected: stake == amount) {
                        stake = amount
                    }
                }
                FilterChip(label: "MAX", selected: false) {
                    stake = member?.coins ?? 0
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var summarySection: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Liczba typów")
                Spacer()
                Text("\(store.coupon.count)")
                    .fontWeight(.bold)
            }
            HStack {
                Text("Kurs łączny")
                Spacer()
                Text(store.couponTotalOdds.oddsString)
                    .fontWeight(.bold)
                    .monospacedDigit()
            }
            Divider()
            HStack {
                Text("Możliwa wygrana")
                    .fontWeight(.semibold)
                Spacer()
                CoinAmount(
                    amount: Int((Double(stake) * store.couponTotalOdds).rounded()),
                    font: .title3.weight(.bold),
                    iconSize: 19
                )
            }
        }
        .font(.subheadline)
        .padding(14)
        .glassCard()
    }
}

struct SelectionRow: View {
    let selection: Selection
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(selection.pickBadge)
                .font(.system(size: selection.pickBadge.count > 1 ? 11 : 17, weight: .black))
                .minimumScaleFactor(0.6)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Theme.accent))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text("\(selection.home) – \(selection.away)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if selection.isLive {
                        Text("LIVE")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.lose)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Theme.lose.opacity(0.15), in: Capsule())
                    }
                }
                Text("Twój typ: \(selection.pickDescription)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(selection.odds.oddsString)
                .font(.callout.weight(.bold))
                .monospacedDigit()

            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
                    .font(.title3)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .glassCard(corner: 18)
    }
}
