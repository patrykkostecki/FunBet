import SwiftUI

struct MatchesView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var online: OnlineStore
    @State private var selectedLeague: String?
    @State private var liveOnly = false
    @State private var marketsTarget: Match?
    var goToCoupon: () -> Void

    // Mecze wybranego sportu, ew. zawężone do ligi / LIVE — zawsze chronologicznie
    private var filtered: [Match] {
        var matches = store.matches
        if liveOnly {
            matches = matches.filter { $0.status == .inPlay }
        }
        if let league = selectedLeague {
            matches = matches.filter { $0.leagueName == league }
        }
        return matches.sorted { $0.date < $1.date }
    }

    /// Ligi, które naprawdę mają mecze (chipy budowane z danych).
    private var availableLeagues: [(name: String, count: Int)] {
        let source = liveOnly ? store.matches.filter { $0.status == .inPlay } : store.matches
        var counts: [String: Int] = [:]
        var order: [String] = []
        for match in source {
            if counts[match.leagueName] == nil { order.append(match.leagueName) }
            counts[match.leagueName, default: 0] += 1
        }
        return order.map { (name: $0, count: counts[$0] ?? 0) }
    }

    private var liveCount: Int {
        store.matches.filter { $0.status == .inPlay }.count
    }

    @AppStorage("prioritizeLikedTeams") private var prioritizeLiked = false

    private var favoriteMatches: [Match] {
        guard !liveOnly else { return [] }
        var teams: [String] = []
        if let favorite = online.profile?.favoriteTeam { teams.append(favorite) }
        if prioritizeLiked { teams.append(contentsOf: online.profile?.likedTeams ?? []) }
        guard !teams.isEmpty else { return [] }
        return filtered.filter { match in
            teams.contains { match.involves(team: $0) }
        }
    }

    /// Sekcje per dzień, mecze chronologicznie (LIVE trafiają do "Dziś" na górę).
    private var dayGroups: [(day: Date, matches: [Match])] {
        let groups = Dictionary(grouping: filtered) {
            Calendar.current.startOfDay(for: $0.date)
        }
        return groups.keys.sorted().map { day in
            let matches = groups[day]!.sorted {
                if ($0.status == .inPlay) != ($1.status == .inPlay) {
                    return $0.status == .inPlay
                }
                return $0.date < $1.date
            }
            return (day: day, matches: matches)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        modePicker
                        sportPicker
                        leagueChips

                        if store.offlineDemo {
                            offlineBanner
                        }

                        if filtered.isEmpty && store.isLoading {
                            loadingState
                        } else if filtered.isEmpty && liveOnly {
                            EmptyState(
                                icon: "dot.radiowaves.left.and.right",
                                title: "Nic teraz nie gra",
                                subtitle: "Żaden mecz w tym sporcie nie trwa w tej chwili.\nMecze LIVE pojawią się tu automatycznie."
                            )
                        } else if filtered.isEmpty {
                            EmptyState(
                                icon: "tray",
                                title: "Brak meczów",
                                subtitle: "W najbliższych dniach nic tu nie ma.\nSprawdź inny sport albo ligę."
                            )
                        } else {
                            if !favoriteMatches.isEmpty {
                                favoriteSection
                            }
                            daySections
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable { await store.refreshMatches() }
            }
            .navigationTitle("Mecze")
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
            .safeAreaInset(edge: .bottom) {
                if !store.coupon.isEmpty {
                    couponBar
                }
            }
            .sheet(item: $marketsTarget) { match in
                MarketsSheet(match: match)
                    .presentationDetents([.medium])
                    .presentationBackground(.thinMaterial)
            }
        }
    }

    // MARK: - Przełącznik Nadchodzące / LIVE

    private var modePicker: some View {
        Picker("Tryb", selection: $liveOnly) {
            Text("Nadchodzące").tag(false)
            Text(liveCount > 0 ? "Na żywo (\(liveCount))" : "Na żywo").tag(true)
        }
        .pickerStyle(.segmented)
        .padding(.top, 2)
    }

    // MARK: - Wybór sportu

    private var sportPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SportsAPI.sports) { sport in
                    Button {
                        selectedLeague = nil
                        store.selectSport(sport)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: sport.symbol)
                                .font(.caption.weight(.semibold))
                            Text(sport.name)
                                .font(.footnote.weight(.semibold))
                        }
                        .foregroundStyle(store.selectedSportId == sport.id ? .white : .secondary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                    }
                    .buttonStyle(.plain)
                    .background {
                        if store.selectedSportId == sport.id {
                            Capsule().fill(Theme.accent)
                        }
                    }
                    .glassCapsule()
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var leagueChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(label: "Wszystkie", selected: selectedLeague == nil) {
                    selectedLeague = nil
                }
                ForEach(availableLeagues, id: \.name) { league in
                    FilterChip(
                        label: "\(league.name) \(league.count)",
                        selected: selectedLeague == league.name
                    ) {
                        selectedLeague = (selectedLeague == league.name) ? nil : league.name
                    }
                }
            }
        }
    }

    // MARK: - Sekcje

    private var favoriteSection: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "heart.fill")
                    .font(.caption2)
                    .foregroundStyle(Theme.accent)
                Text("TWOJA DRUŻYNA")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            ForEach(Array(favoriteMatches.prefix(5))) { match in
                MatchRow(match: match, showLeague: true) { marketsTarget = match }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                if match.id != favoriteMatches.prefix(5).last?.id {
                    Divider().padding(.leading, 14)
                }
            }
        }
        .glassCard()
    }

    private var daySections: some View {
        ForEach(dayGroups, id: \.day) { group in
            VStack(spacing: 0) {
                HStack {
                    Text(dayLabel(group.day).uppercased())
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(group.matches.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                Divider()

                ForEach(group.matches) { match in
                    MatchRow(match: match, showLeague: true) { marketsTarget = match }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                    if match.id != group.matches.last?.id {
                        Divider().padding(.leading, 14)
                    }
                }
            }
            .glassCard()
        }
    }

    // MARK: - Stany pomocnicze

    private var loadingState: some View {
        VStack(spacing: 14) {
            ProgressView()
                .controlSize(.large)
            Text("Wczytuję aktualne mecze…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    private var offlineBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.slash")
                .foregroundStyle(Theme.coin)
            Text("Brak połączenia — pokazuję przykładowe mecze.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var couponBar: some View {
        Button(action: goToCoupon) {
            HStack {
                Image(systemName: "ticket.fill")
                Text("Kupon \(store.coupon.count)")
                    .font(.subheadline.weight(.bold))
                Spacer()
                Text("Kurs \(store.couponTotalOdds.oddsString)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.accent))
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
        .padding(.bottom, 4)
    }

    private func dayLabel(_ day: Date) -> String {
        if Calendar.current.isDateInToday(day) { return "Dziś" }
        if Calendar.current.isDateInTomorrow(day) { return "Jutro" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.dateFormat = "EEEE, d MMMM"
        return formatter.string(from: day)
    }
}

// MARK: - Wiersz meczu

struct MatchRow: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var online: OnlineStore
    let match: Match
    var showLeague = false
    var onMoreMarkets: (() -> Void)?

    private var isLive: Bool { match.status == .inPlay }
    private var hasDraw: Bool { SportsAPI.sport(forId: match.sport)?.hasDraw ?? true }
    private var hasExtraMarkets: Bool { match.sport == "soccer" && !isLive }

    /// Serce tylko przy drużynie, która faktycznie jest ulubiona/lubiana.
    private func heartKind(for teamName: String) -> HeartKind? {
        if let favorite = online.profile?.favoriteTeam, teamNameMatches(teamName, favorite) {
            return .favorite
        }
        if online.profile?.likedTeams.contains(where: { teamNameMatches(teamName, $0) }) == true {
            return .liked
        }
        return nil
    }

    enum HeartKind { case favorite, liked }

    var body: some View {
        let odds = OddsEngine.odds(for: match)

        HStack(alignment: .center, spacing: 10) {
            // drużyny + czas/liga
            VStack(alignment: .leading, spacing: 5) {
                teamLine(name: match.home, badge: match.homeBadge, score: match.homeScore)
                teamLine(name: match.away, badge: match.awayBadge, score: match.awayScore)

                HStack(spacing: 5) {
                    if isLive {
                        Circle().fill(Theme.lose).frame(width: 6, height: 6)
                        Text("LIVE")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Theme.lose)
                    } else {
                        Text(timeLabel(match.date))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    if showLeague {
                        Text("·")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        Text(match.leagueName)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // kursy
            HStack(spacing: 5) {
                OddsCell(
                    label: "1",
                    odds: odds.home,
                    selected: store.isSelected(matchId: match.id, pick: .home),
                    live: isLive
                ) { store.toggleSelection(match: match, pick: .home) }

                if hasDraw {
                    OddsCell(
                        label: "X",
                        odds: odds.draw,
                        selected: store.isSelected(matchId: match.id, pick: .draw),
                        live: isLive
                    ) { store.toggleSelection(match: match, pick: .draw) }
                }

                OddsCell(
                    label: "2",
                    odds: odds.away,
                    selected: store.isSelected(matchId: match.id, pick: .away),
                    live: isLive
                ) { store.toggleSelection(match: match, pick: .away) }

                if hasExtraMarkets, let onMoreMarkets {
                    Button(action: onMoreMarkets) {
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 18, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func teamLine(name: String, badge: URL?, score: Int?) -> some View {
        HStack(spacing: 7) {
            AsyncImage(url: badge) { image in
                image.resizable().scaledToFit()
            } placeholder: {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 17, height: 17)

            Text(name)
                .font(.footnote.weight(.medium))
                .lineLimit(1)

            if let kind = heartKind(for: name) {
                Image(systemName: kind == .favorite ? "heart.fill" : "heart")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }

            if isLive, let score {
                Spacer(minLength: 2)
                Text("\(score)")
                    .font(.footnote.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.lose)
            }
        }
    }

    private func timeLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "pl_PL")
        timeFormatter.dateFormat = "HH:mm"
        let time = timeFormatter.string(from: date)

        if calendar.isDateInToday(date) { return time }
        if calendar.isDateInTomorrow(date) { return "jutro \(time)" }

        let dayFormatter = DateFormatter()
        dayFormatter.locale = Locale(identifier: "pl_PL")
        dayFormatter.dateFormat = "EEE d.MM"
        return "\(dayFormatter.string(from: date)) \(time)"
    }
}

// MARK: - Przycisk kursu (kompaktowy, płaski)

struct OddsCell: View {
    let label: String
    let odds: Double
    let selected: Bool
    var live = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(selected ? Color.white.opacity(0.8) : Color.secondary.opacity(0.8))
                Text(odds.oddsString)
                    .font(.footnote.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(selected ? .white : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 49, height: 40)
            .background(
                RoundedRectangle(cornerRadius: 9)
                    .fill(selected ? Theme.accent : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(
                        selected ? Color.clear : (live ? Theme.lose.opacity(0.3) : Color.white.opacity(0.08)),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Dodatkowe rynki

struct MarketsSheet: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let match: Match

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Text("\(match.home) – \(match.away)")
                            .font(.headline)
                            .lineLimit(2)
                        Spacer()
                    }
                    Text("\(match.leagueName) · \(match.date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    let odds = OddsEngine.odds(for: match)
                    marketBlock(title: "Wynik meczu") {
                        HStack(spacing: 6) {
                            marketCell("1", odds.home, .home, .result)
                            marketCell("X", odds.draw, .draw, .result)
                            marketCell("2", odds.away, .away, .result)
                        }
                    }

                    if let extra = OddsEngine.extraMarkets(for: match) {
                        marketBlock(title: "Liczba goli") {
                            HStack(spacing: 6) {
                                marketCell("Powyżej 2,5", extra.over, .home, .overUnder)
                                marketCell("Poniżej 2,5", extra.under, .away, .overUnder)
                            }
                        }

                        marketBlock(title: "Obie drużyny strzelą") {
                            HStack(spacing: 6) {
                                marketCell("Tak", extra.bttsYes, .home, .btts)
                                marketCell("Nie", extra.bttsNo, .away, .btts)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Rynki")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Gotowe") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func marketBlock(title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func marketCell(_ label: String, _ odds: Double, _ pick: Pick, _ market: Market) -> some View {
        let selected = store.isSelected(matchId: match.id, pick: pick, market: market)
        return Button {
            store.toggleSelection(match: match, pick: pick, market: market)
        } label: {
            VStack(spacing: 2) {
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(selected ? Color.white.opacity(0.85) : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(odds.oddsString)
                    .font(.callout.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(selected ? .white : .primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? Theme.accent : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
