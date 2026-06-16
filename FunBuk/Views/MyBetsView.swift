import SwiftUI

struct MyBetsView: View {
    @EnvironmentObject var online: OnlineStore
    @State private var showSettled = false

    private var bets: [OnlineBet] {
        showSettled
            ? online.myBets.filter { $0.status != .open }
            : online.myBets.filter { $0.status == .open }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 12) {
                        if let context = online.activeContextName {
                            Text(online.isSoloActive ? "Konto: Solo" : "Turniej: \(context)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Picker("Filtr", selection: $showSettled) {
                            Text("Aktywne").tag(false)
                            Text("Rozliczone").tag(true)
                        }
                        .pickerStyle(.segmented)

                        if online.activeMember == nil {
                            EmptyState(
                                icon: "trophy",
                                title: "Brak trybu gry",
                                subtitle: "Wybierz grę solo albo turniej\nw zakładce Turnieje."
                            )
                        } else if bets.isEmpty {
                            EmptyState(
                                icon: showSettled ? "archivebox" : "hourglass",
                                title: showSettled ? "Brak rozliczonych kuponów" : "Brak aktywnych kuponów",
                                subtitle: showSettled
                                    ? "Tu zobaczysz wygrane i przegrane kupony."
                                    : "Postaw kupon na zakładce Mecze.\nWyniki rozliczają się same po meczach!"
                            )
                        } else {
                            ForEach(bets) { bet in
                                BetCard(bet: bet)
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await online.settleMyBets()
                }
            }
            .navigationTitle("Moje zakłady")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    LogoBadge()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if let member = online.activeMember {
                        CoinBadge(coins: member.coins)
                    }
                }
            }
        }
    }
}

struct BetCard: View {
    let bet: OnlineBet

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(bet.placedAt, format: .dateTime.day().month().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                StatusBadge(status: bet.status)
            }

            ForEach(bet.selections) { selection in
                HStack(spacing: 8) {
                    selectionIcon(selection)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(selection.home) – \(selection.away)")
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                        Text("Typ: \(selection.pickDescription)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(selection.odds.oddsString)
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                }
            }

            Divider()

            HStack {
                Text("Stawka: \(bet.stake)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                CoinIcon(size: 13)
                Spacer()
                switch bet.status {
                case .open:
                    Text("Możliwa wygrana: \(bet.potentialWin)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.coin)
                case .won:
                    Text("Wygrana: +\(bet.payout)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.win)
                case .lost:
                    Text("Przegrana: -\(bet.stake)")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.lose)
                }
                CoinIcon(size: 13)
            }
        }
        .padding(14)
        .glassCard()
    }

    @ViewBuilder
    private func selectionIcon(_ selection: Selection) -> some View {
        switch selection.won {
        case .some(true):
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.win)
        case .some(false):
            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.lose)
        case .none:
            Image(systemName: "clock").foregroundStyle(.secondary)
        }
    }
}
