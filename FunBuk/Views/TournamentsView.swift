import SwiftUI

struct TournamentsView: View {
    @EnvironmentObject var online: OnlineStore
    @State private var showCreate = false
    @State private var showJoin = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        soloCard

                        if online.tournaments.isEmpty {
                            EmptyState(
                                icon: "trophy",
                                title: "Brak turniejów",
                                subtitle: "Stwórz turniej i podeślij znajomym kod,\nalbo dołącz kodem od znajomego."
                            )
                        } else {
                            ForEach(online.tournaments) { tournament in
                                NavigationLink(value: tournament.code) {
                                    TournamentRow(tournament: tournament)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        actionButtons
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable { await online.refreshTournaments() }
            }
            .navigationTitle("Turnieje")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    LogoBadge()
                }
            }
            .navigationDestination(for: String.self) { code in
                TournamentDetailView(code: code)
            }
            .sheet(isPresented: $showCreate) {
                CreateTournamentSheet()
                    .presentationDetents([.large])
                    .presentationBackground(.thinMaterial)
            }
            .sheet(isPresented: $showJoin) {
                JoinTournamentSheet()
                    .presentationDetents([.medium])
                    .presentationBackground(.thinMaterial)
            }
        }
    }

    /// Własne konto — stawianie dla siebie, poza turniejami.
    private var soloCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Theme.accentGradient).opacity(0.9)
                    Image(systemName: "person.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("Gra solo")
                            .font(.subheadline.weight(.bold))
                        if online.isSoloActive {
                            Text("AKTYWNA")
                                .font(.caption2.weight(.black))
                                .foregroundStyle(Theme.win)
                        }
                    }
                    Text("Twoje własne konto — stawiasz dla siebie")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let member = online.soloMember {
                    CoinAmount(amount: member.coins, iconSize: 14)
                }
            }

            HStack(spacing: 8) {
                if !online.isSoloActive {
                    Button {
                        online.activeTournamentCode = OnlineStore.soloCode
                        Task { await online.refreshBets() }
                        online.showToast("Stawiasz teraz solo")
                    } label: {
                        Text("Stawiaj solo")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Theme.accentGradient))
                    }
                    .buttonStyle(.plain)
                }

                if let member = online.soloMember {
                    Button {
                        Task { await online.claimDailyBonus(code: OnlineStore.soloCode) }
                    } label: {
                        Text(online.canClaimBonus(member) ? "Bonus +\(OnlineStore.dailyBonus)" : "Bonus jutro")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(online.canClaimBonus(member) ? Theme.coin : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .glassCapsule()
                    }
                    .buttonStyle(.plain)
                    .disabled(!online.canClaimBonus(member) || online.busy)
                }
            }
        }
        .padding(14)
        .glassCard()
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            GradientButton(title: "Stwórz turniej") { showCreate = true }

            Button {
                showJoin = true
            } label: {
                HStack {
                    Image(systemName: "qrcode.viewfinder")
                    Text("Dołącz kodem")
                        .font(.headline)
                }
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .glassCard(corner: 18)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }
}

struct TournamentRow: View {
    @EnvironmentObject var online: OnlineStore
    let tournament: Tournament

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Theme.accentGradient).opacity(0.9)
                Image(systemName: tournament.isTyper ? "list.clipboard.fill" : "trophy.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(tournament.name)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                    if tournament.isTyper {
                        Text("TYPER")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.coin)
                    }
                    if tournament.isFinished {
                        Text("ZAKOŃCZONY")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.lose)
                    } else if tournament.code == online.activeTournamentCode {
                        Text("AKTYWNY")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.win)
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if let member = online.myMember(in: tournament) {
                if tournament.isTyper {
                    Text("\(member.coins) pkt")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.coin)
                } else {
                    CoinAmount(amount: member.coins, iconSize: 14)
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .glassCard()
    }

    private var subtitle: String {
        var parts = ["\(tournament.memberUids.count) graczy", "kod \(tournament.code)"]
        if tournament.isTyper, let league = tournament.leagueName {
            parts.insert(league, at: 0)
        }
        return parts.joined(separator: " • ")
    }
}

// MARK: - Szczegóły turnieju

struct TournamentDetailView: View {
    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    let code: String
    @State private var predictionTarget: Match?
    @State private var confirmRemove = false

    private var tournament: Tournament? {
        online.tournaments.first { $0.code == code }
    }

    private var isOwner: Bool {
        tournament?.ownerUid == online.profileUid
    }

    private var ranking: [TournamentMember] {
        online.members[code] ?? []
    }

    var body: some View {
        ZStack {
            AppBackground()

            if let tournament {
                ScrollView {
                    VStack(spacing: 14) {
                        if tournament.isTyper {
                            typerHeaderCard(tournament)
                            typerMatchesCard(tournament)
                            myPredictionsCard(tournament)
                        } else {
                            headerCard(tournament)
                        }
                        leaderboardCard(tournament)
                        shareCard(tournament)
                        removeButton(tournament)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await online.refreshTournaments()
                    if tournament.isTyper { await online.refreshTyper(tournament) }
                }
                .task {
                    if tournament.isTyper { await online.refreshTyper(tournament) }
                }
                .sheet(item: $predictionTarget) { match in
                    PredictionSheet(tournament: tournament, match: match)
                        .presentationDetents([.medium])
                        .presentationBackground(.thinMaterial)
                }
            }
        }
        .navigationTitle(tournament?.name ?? "Turniej")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Tryb monetowy

    private func headerCard(_ tournament: Tournament) -> some View {
        VStack(spacing: 12) {
            if tournament.isFinished {
                winnerView
            } else {
                HStack {
                    if let endDate = tournament.endDate {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Gra do")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(endDate, format: .dateTime.day().month())
                                .font(.subheadline.weight(.bold))
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Czas gry")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("Bez limitu")
                                .font(.subheadline.weight(.bold))
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Monety na start")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        CoinAmount(amount: tournament.startCoins, iconSize: 13)
                    }
                }

                if tournament.code == online.activeTournamentCode {
                    Label("W tym turnieju stawiasz teraz kupony", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.win)
                } else {
                    GradientButton(title: "Stawiaj kupony w tym turnieju") {
                        online.activeTournamentCode = tournament.code
                        Task { await online.refreshBets() }
                        online.showToast("Aktywny turniej: \(tournament.name)")
                    }
                }

                if let member = online.myMember(in: tournament) {
                    GradientButton(
                        title: online.canClaimBonus(member)
                            ? "Odbierz dzienny bonus +\(OnlineStore.dailyBonus) monet"
                            : "Bonus odebrany — wróć jutro",
                        disabled: !online.canClaimBonus(member) || online.busy
                    ) {
                        Task { await online.claimDailyBonus(code: tournament.code) }
                    }
                }
            }
        }
        .padding(16)
        .glassCard()
    }

    // MARK: Tryb typer

    private func typerHeaderCard(_ tournament: Tournament) -> some View {
        VStack(spacing: 12) {
            if tournament.isFinished {
                winnerView
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "list.clipboard.fill")
                        .foregroundStyle(Theme.coin)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Typer: \(tournament.leagueName ?? "liga")")
                            .font(.subheadline.weight(.bold))
                        Text("Typuj dokładne wyniki przed meczem")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    if tournament.hasMarket(.winner) {
                        scoreInfo("\(tournament.scoring.outcome)", "trafiony zwycięzca")
                        scoreInfo("\(tournament.scoring.draw)", "trafiony remis")
                    }
                    if tournament.hasMarket(.exact) {
                        scoreInfo("\(tournament.scoring.exact)", "dokładny wynik")
                    }
                }
                if tournament.sportId == "soccer" && (tournament.hasMarket(.ou) || tournament.hasMarket(.btts)) {
                    HStack(spacing: 8) {
                        if tournament.hasMarket(.ou) {
                            scoreInfo("\(tournament.scoring.overUnder)", "gole +/- 2,5")
                        }
                        if tournament.hasMarket(.btts) {
                            scoreInfo("\(tournament.scoring.btts)", "obie strzelą")
                        }
                    }
                }
            }
        }
        .padding(16)
        .glassCard()
    }

    private func scoreInfo(_ points: String, _ label: String) -> some View {
        VStack(spacing: 3) {
            Text("\(points) pkt")
                .font(.subheadline.weight(.black))
                .foregroundStyle(Theme.coin)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    private func typerMatchesCard(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Typuj mecze")
                    .font(.headline)
                Spacer()
                Text("\((online.typerMatches[code] ?? []).count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)

            Divider()

            let matches = online.typerMatches[code] ?? []
            if matches.isEmpty {
                Text("Wczytuję mecze…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(14)
            }

            ForEach(matches.prefix(30)) { match in
                Button {
                    if match.status == .upcoming {
                        predictionTarget = match
                    } else {
                        online.showToast("Ten mecz już się zaczął")
                    }
                } label: {
                    typerMatchRow(match)
                }
                .buttonStyle(.plain)

                if match.id != matches.prefix(30).last?.id {
                    Divider().padding(.leading, 14)
                }
            }
        }
        .glassCard(corner: 20)
    }

    private func typerMatchRow(_ match: Match) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(match.home) – \(match.away)")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Text(matchTimeLabel(match.date))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let prediction = online.myPrediction(code: code, matchId: match.id) {
                Text(prediction.shortLabel)
                    .font(.callout.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.accent))
            } else if match.status == .upcoming {
                Text("Typuj")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.coin)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .overlay(Capsule().strokeBorder(Theme.coin.opacity(0.5), lineWidth: 1))
            } else {
                Text("Start!")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func myPredictionsCard(_ tournament: Tournament) -> some View {
        let settled = (online.predictions[code] ?? []).filter { $0.settled }
        return Group {
            if !settled.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Rozliczone typy")
                        .font(.headline)
                        .padding(14)

                    Divider()

                    ForEach(settled.reversed()) { prediction in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(prediction.home) – \(prediction.away)")
                                    .font(.footnote.weight(.semibold))
                                    .lineLimit(1)
                                Text(settledDetails(prediction))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("+\(prediction.points) pkt")
                                .font(.footnote.weight(.black))
                                .foregroundStyle(prediction.points > 0 ? Theme.win : Color.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)

                        if prediction.id != settled.reversed().last?.id {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
                .glassCard(corner: 20)
            }
        }
    }

    // MARK: Wspólne

    private var winnerView: some View {
        VStack(spacing: 6) {
            Image(systemName: "crown.fill")
                .font(.title)
                .foregroundStyle(Theme.coin)
            if let winner = ranking.first {
                Text("Wygrywa \(winner.name)!")
                    .font(.headline)
            }
            Text("Turniej zakończony")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func leaderboardCard(_ tournament: Tournament) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ranking")
                .font(.headline)

            if ranking.isEmpty {
                Text("Wczytywanie graczy…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            ForEach(Array(ranking.enumerated()), id: \.element.id) { index, member in
                HStack(spacing: 12) {
                    RankBadge(rank: index + 1)
                    AvatarView(symbol: member.avatar, size: 34)

                    Text(member.name)
                        .font(.subheadline.weight(online.isMe(member) ? .bold : .regular))

                    if online.isMe(member) {
                        Text("TY")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.15), in: Capsule())
                    }

                    Spacer()

                    if tournament.isTyper {
                        Text("\(member.coins) pkt")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.coin)
                    } else {
                        CoinAmount(amount: member.coins, iconSize: 14)
                    }
                }
                .padding(.vertical, 2)

                if member.id != ranking.last?.id {
                    Divider()
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func shareCard(_ tournament: Tournament) -> some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kod turnieju")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(tournament.code)
                        .font(.title2.weight(.black))
                        .monospaced()
                        .foregroundStyle(Theme.coin)
                }
                Spacer()
                ShareLink(item: "Dołącz do mojego turnieju \"\(tournament.name)\" w FunBuk! Kod: \(tournament.code). \(tournament.isTyper ? "Typujemy wyniki meczów" : "Typujemy prawdziwe mecze za wirtualne monety") — zero kasy, sama zabawa.") {
                    HStack(spacing: 6) {
                        Image(systemName: "paperplane.fill")
                        Text("Wyślij znajomym")
                            .font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.accentGradient))
                }
            }

            Text("Znajomi wpisują ten kod w zakładce Turnieje → Dołącz kodem.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !online.friends.isEmpty {
                Divider()

                Text("WYŚLIJ KOD ZNAJOMEMU")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(online.friends) { friend in
                            ShareLink(item: "Hej \(friend.name)! Dołącz do mojego turnieju \"\(tournament.name)\" w FunBuk — wpisz kod \(tournament.code) w zakładce Turnieje → Dołącz kodem.") {
                                HStack(spacing: 6) {
                                    AvatarView(symbol: friend.avatar, size: 22)
                                    Text(friend.name)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Image(systemName: "paperplane.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(Theme.accent)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .glassCapsule()
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .glassCard()
    }

    private func removeButton(_ tournament: Tournament) -> some View {
        Button(role: .destructive) {
            confirmRemove = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: isOwner ? "trash.fill" : "rectangle.portrait.and.arrow.right")
                Text(isOwner ? "Usuń turniej" : "Opuść turniej")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(Theme.lose)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .glassCard()
        }
        .buttonStyle(.plain)
        .confirmationDialog(
            isOwner
                ? "Usunąć turniej „\(tournament.name)”? Zniknie u wszystkich uczestników."
                : "Opuścić turniej „\(tournament.name)”? Stracisz w nim swój dorobek.",
            isPresented: $confirmRemove,
            titleVisibility: .visible
        ) {
            Button(isOwner ? "Usuń turniej" : "Opuść turniej", role: .destructive) {
                Task {
                    await online.leaveOrDeleteTournament(tournament)
                    dismiss()
                }
            }
            Button("Anuluj", role: .cancel) {}
        }
    }

    private func settledDetails(_ prediction: Prediction) -> String {
        var parts: [String] = []
        if let h = prediction.predHome, let a = prediction.predAway {
            parts.append("Typ \(h):\(a)")
        } else if let pick = prediction.predPick {
            parts.append("Typ \(pick.rawValue)")
        }
        parts.append("wynik \(prediction.actualHome ?? 0):\(prediction.actualAway ?? 0)")
        if let over = prediction.predOver {
            parts.append(over ? "+2,5" : "-2,5")
        }
        if let btts = prediction.predBtts {
            parts.append(btts ? "BTS: tak" : "BTS: nie")
        }
        return parts.joined(separator: " • ")
    }

    private func matchTimeLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.dateFormat = "EEE d.MM, HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Arkusz typowania wyniku

struct PredictionSheet: View {
    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    let tournament: Tournament
    let match: Match
    @State private var predPick: Pick?
    @State private var exactEnabled = false
    @State private var predHome = 0
    @State private var predAway = 0
    @State private var predOver: Bool?
    @State private var predBtts: Bool?

    private var isSoccer: Bool { match.sport == "soccer" }
    private var hasDraw: Bool { SportsAPI.sport(forId: match.sport)?.hasDraw ?? true }

    private var hasAnyPick: Bool {
        predPick != nil || exactEnabled || predOver != nil || predBtts != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 4) {
                        Text(matchLabel)
                            .font(.headline)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        Text(match.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }

                    if tournament.hasMarket(.winner) {
                        sectionLabel("Kto wygra · \(tournament.scoring.outcome) pkt\(hasDraw ? " (remis \(tournament.scoring.draw))" : "")")
                        winnerChoice
                    }

                    if tournament.hasMarket(.exact) {
                        Toggle(isOn: $exactEnabled.animation()) {
                            sectionLabel("Dokładny wynik · \(tournament.scoring.exact) pkt")
                        }
                        .tint(Theme.accent)

                        if exactEnabled {
                            HStack(spacing: 14) {
                                scorePicker(team: match.home, value: $predHome)
                                Text(":")
                                    .font(.largeTitle.weight(.black))
                                    .foregroundStyle(.secondary)
                                scorePicker(team: match.away, value: $predAway)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    if isSoccer && tournament.hasMarket(.ou) {
                        sectionLabel("Liczba goli (+/- 2,5) · \(tournament.scoring.overUnder) pkt")
                        binaryChoice(
                            selection: $predOver,
                            yesLabel: "Powyżej 2,5",
                            noLabel: "Poniżej 2,5"
                        )
                    }

                    if isSoccer && tournament.hasMarket(.btts) {
                        sectionLabel("Obie drużyny strzelą · \(tournament.scoring.btts) pkt")
                        binaryChoice(
                            selection: $predBtts,
                            yesLabel: "Tak",
                            noLabel: "Nie"
                        )
                    }

                    GradientButton(
                        title: online.busy ? "Zapisuję…" : "Zapisz typ",
                        disabled: online.busy || !hasAnyPick
                    ) {
                        Task {
                            await online.savePrediction(
                                tournament: tournament, match: match,
                                predPick: predPick,
                                predHome: exactEnabled ? predHome : nil,
                                predAway: exactEnabled ? predAway : nil,
                                predOver: predOver, predBtts: predBtts
                            )
                            dismiss()
                        }
                    }

                    Text("Typujesz tylko to, co chcesz — każdy trafiony typ punktuje osobno.")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
                .padding()
            }
            .navigationTitle("Twój typ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Anuluj") { dismiss() }
                }
            }
            .onAppear {
                if let existing = online.myPrediction(code: tournament.code, matchId: match.id) {
                    predPick = existing.predPick
                    if let h = existing.predHome, let a = existing.predAway {
                        exactEnabled = true
                        predHome = h
                        predAway = a
                    }
                    predOver = existing.predOver
                    predBtts = existing.predBtts
                }
            }
        }
    }

    /// Wybór zwycięzcy: gospodarz / (remis) / gość.
    private var winnerChoice: some View {
        HStack(spacing: 6) {
            choiceCell(label: match.home, active: predPick == .home) {
                predPick = predPick == .home ? nil : .home
            }
            if hasDraw {
                choiceCell(label: "Remis", active: predPick == .draw) {
                    predPick = predPick == .draw ? nil : .draw
                }
            }
            choiceCell(label: match.away, active: predPick == .away) {
                predPick = predPick == .away ? nil : .away
            }
        }
    }

    private var matchLabel: String {
        "\(match.home)  –  \(match.away)"
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.bold))
            .foregroundStyle(.secondary)
    }

    /// Wybór tak/nie z możliwością odznaczenia (typ opcjonalny).
    private func binaryChoice(selection: Binding<Bool?>, yesLabel: String, noLabel: String) -> some View {
        HStack(spacing: 6) {
            choiceCell(label: yesLabel, active: selection.wrappedValue == true) {
                selection.wrappedValue = selection.wrappedValue == true ? nil : true
            }
            choiceCell(label: noLabel, active: selection.wrappedValue == false) {
                selection.wrappedValue = selection.wrappedValue == false ? nil : false
            }
        }
    }

    private func choiceCell(label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(active ? .white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(active ? Theme.accent : Theme.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(active ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func scorePicker(team: String, value: Binding<Int>) -> some View {
        VStack(spacing: 6) {
            Text(team)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            Picker(team, selection: value) {
                ForEach(0...12, id: \.self) { number in
                    Text("\(number)").tag(number)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 90, height: 110)
            .glassCard(corner: 14)
        }
    }
}

// MARK: - Tworzenie turnieju

struct CreateTournamentSheet: View {
    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var mode: TournamentMode = .coins
    @State private var startCoins = 1000
    @State private var hasEndDate = false
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
    // typer:
    @State private var league = SportsAPI.typerLeagues[0]
    @State private var ptsExact = 5
    @State private var ptsOutcome = 3
    @State private var ptsDraw = 1
    @State private var ptsOU = 1
    @State private var ptsBtts = 1
    @State private var enabledMarkets: Set<TyperMarket> = Set(TyperMarket.allCases)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Nazwa turnieju")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    TextField("np. Mundialowa Ekipa", text: $name)
                        .font(.headline)
                        .padding(14)
                        .glassCard(corner: 14)

                    Text("Rodzaj gry")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Picker("Tryb", selection: $mode) {
                        Text("Kupony za monety").tag(TournamentMode.coins)
                        Text("Typer wyników").tag(TournamentMode.typer)
                    }
                    .pickerStyle(.segmented)

                    if mode == .coins {
                        coinsOptions
                    } else {
                        typerOptions
                    }

                    Toggle(isOn: $hasEndDate) {
                        Text("Data zakończenia")
                            .font(.subheadline.weight(.semibold))
                    }
                    .tint(Theme.accent)
                    .padding(14)
                    .glassCard(corner: 14)

                    if hasEndDate {
                        DatePicker(
                            "Koniec",
                            selection: $endDate,
                            in: Date()...,
                            displayedComponents: .date
                        )
                        .datePickerStyle(.compact)
                        .padding(14)
                        .glassCard(corner: 14)

                        Text(mode == .typer
                             ? "Po tej dacie wygrywa gracz z największą liczbą punktów."
                             : "Po tej dacie wygrywa gracz z największą liczbą monet.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    GradientButton(
                        title: online.busy ? "Tworzę…" : "Stwórz turniej",
                        disabled: name.trimmingCharacters(in: .whitespaces).isEmpty || online.busy
                    ) {
                        Task {
                            await online.createTournament(
                                name: name.trimmingCharacters(in: .whitespaces),
                                startCoins: startCoins,
                                endDate: hasEndDate ? endDate : nil,
                                mode: mode,
                                sportId: mode == .typer ? league.sportId : nil,
                                leagueId: mode == .typer ? league.leagueId : nil,
                                leagueName: mode == .typer ? league.name : nil,
                                scoring: TyperScoring(
                                    exact: ptsExact,
                                    outcome: ptsOutcome,
                                    draw: ptsDraw,
                                    overUnder: ptsOU,
                                    btts: ptsBtts
                                ),
                                markets: Array(enabledMarkets)
                            )
                            dismiss()
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Nowy turniej")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Anuluj") { dismiss() }
                }
            }
        }
    }

    private var coinsOptions: some View {
        Group {
            Text("Monety na start dla każdego gracza")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach([500, 1000, 2000, 5000], id: \.self) { amount in
                    FilterChip(label: "\(amount)", selected: startCoins == amount) {
                        startCoins = amount
                    }
                }
            }
        }
    }

    private var typerOptions: some View {
        Group {
            Text("Rozgrywki do typowania")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            Menu {
                ForEach(SportsAPI.typerLeagues) { candidate in
                    Button(candidate.name) { league = candidate }
                }
            } label: {
                HStack {
                    Image(systemName: SportsAPI.sport(forId: league.sportId)?.symbol ?? "trophy")
                        .foregroundStyle(Theme.coin)
                    Text(league.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .glassCard(corner: 14)
            }

            Text("Co można typować i za ile punktów")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            marketRow(market: .winner, label: "Kto wygra (1/X/2)", value: $ptsOutcome)
            if enabledMarkets.contains(.winner) {
                pointsRow(label: "…w tym trafiony remis", value: $ptsDraw)
            }
            marketRow(market: .exact, label: "Dokładny wynik", value: $ptsExact)
            if league.sportId == "soccer" {
                marketRow(market: .ou, label: "Gole +/- 2,5", value: $ptsOU)
                marketRow(market: .btts, label: "Obie drużyny strzelą", value: $ptsBtts)
            }
        }
    }

    /// Wiersz rynku: włącznik + punkty.
    private func marketRow(market: TyperMarket, label: String, value: Binding<Int>) -> some View {
        HStack(spacing: 10) {
            Button {
                if enabledMarkets.contains(market) {
                    if enabledMarkets.count > 1 { enabledMarkets.remove(market) }
                } else {
                    enabledMarkets.insert(market)
                }
            } label: {
                Image(systemName: enabledMarkets.contains(market) ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(enabledMarkets.contains(market) ? Theme.accent : .secondary)
            }
            .buttonStyle(.plain)

            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(enabledMarkets.contains(market) ? .primary : .secondary)

            Spacer()

            if enabledMarkets.contains(market) {
                Text("\(value.wrappedValue) pkt")
                    .font(.subheadline.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(Theme.coin)
                Stepper("", value: value, in: 0...20)
                    .labelsHidden()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .glassCard()
    }

    private func pointsRow(label: String, value: Binding<Int>) -> some View {
        HStack {
            Text(label)
                .font(.subheadline.weight(.semibold))
            Spacer()
            Text("\(value.wrappedValue) pkt")
                .font(.subheadline.weight(.black))
                .monospacedDigit()
                .foregroundStyle(Theme.coin)
            Stepper("", value: value, in: 0...20)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .glassCard(corner: 14)
    }
}

// MARK: - Dołączanie kodem

struct JoinTournamentSheet: View {
    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("Wpisz 6-znakowy kod od znajomego")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                TextField("NP. K7M2XQ", text: $code)
                    .font(.title2.weight(.black))
                    .monospaced()
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(16)
                    .glassCard(corner: 16)
                    .onChange(of: code) { _, newValue in
                        code = String(newValue.uppercased().prefix(6))
                    }

                GradientButton(
                    title: online.busy ? "Dołączam…" : "Dołącz do turnieju",
                    disabled: code.count != 6 || online.busy
                ) {
                    Task {
                        await online.joinTournament(code: code)
                        dismiss()
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Dołącz kodem")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Anuluj") { dismiss() }
                }
            }
        }
    }
}
