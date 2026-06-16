import Foundation
import SwiftUI

/// Stan gry online: profil iCloud, znajomi, turnieje, kupony.
@MainActor
final class OnlineStore: ObservableObject {

    enum Session: Equatable {
        case loading        // sprawdzanie iCloud
        case noICloud       // brak zalogowanego konta iCloud
        case needsProfile   // pierwsze uruchomienie — tworzenie profilu
        case ready
        case error(String)  // np. brak skonfigurowanego kontenera CloudKit
    }

    @Published var session: Session = .loading
    @Published var profile: OnlineProfile?
    @Published var friends: [OnlineProfile] = []
    @Published var tournaments: [Tournament] = []
    @Published var members: [String: [TournamentMember]] = [:] // kod turnieju -> ranking
    @Published var myBets: [OnlineBet] = []
    @Published var busy = false
    @Published var toast: String?

    /// Turniej, w którym aktualnie stawiamy kupony.
    @Published var activeTournamentCode: String? {
        didSet { UserDefaults.standard.set(activeTournamentCode, forKey: "activeTournamentCode") }
    }

    static let dailyBonus = 250
    static let soloCode = "SOLO"
    static let soloStartCoins = 1000
    private let cloud = CloudService.shared
    private var uid: String?
    var profileUid: String? { uid }

    init() {
        activeTournamentCode = UserDefaults.standard.string(forKey: "activeTournamentCode")
    }

    var isSoloActive: Bool {
        activeTournamentCode == Self.soloCode
    }

    var soloMember: TournamentMember? {
        guard let uid else { return nil }
        return members[Self.soloCode]?.first { $0.uid == uid }
    }

    var activeTournament: Tournament? {
        tournaments.first { $0.code == activeTournamentCode }
    }

    var activeMember: TournamentMember? {
        guard let code = activeTournamentCode, let uid else { return nil }
        return members[code]?.first { $0.uid == uid }
    }

    /// Nazwa kontekstu, w którym stawiamy ("Solo" albo nazwa turnieju).
    var activeContextName: String? {
        if isSoloActive { return "Solo" }
        return activeTournament?.name
    }

    func myMember(in tournament: Tournament) -> TournamentMember? {
        guard let uid else { return nil }
        return members[tournament.code]?.first { $0.uid == uid }
    }

    var isMe: (TournamentMember) -> Bool {
        { [uid] member in member.uid == uid }
    }

    // MARK: - Start

    func bootstrap() async {
        // Tryb podglądu UI (bez iCloud): `simctl launch ... pl.funbuk.app -uiPreview`
        if ProcessInfo.processInfo.arguments.contains("-uiPreview") {
            let preview = OnlineProfile(
                uid: "preview", name: "Podgląd", avatar: "crown.fill",
                friendCode: "PODGLD", friendCodes: [], tournamentCodes: [],
                favoriteTeam: "Legia Warsaw", favoriteTeamBadge: nil
            )
            uid = "preview"
            profile = preview
            members[Self.soloCode] = [TournamentMember(
                tournamentCode: Self.soloCode, uid: "preview", name: "Podgląd",
                avatar: "crown.fill", coins: 1000, lastBonusDay: nil, betIds: []
            )]
            activeTournamentCode = Self.soloCode
            session = .ready
            return
        }

        session = .loading
        guard await cloud.accountAvailable() else {
            session = .noICloud
            return
        }
        do {
            let uid = try await cloud.userId()
            self.uid = uid
            if let profile = try await cloud.fetchProfile(uid: uid) {
                self.profile = profile
                session = .ready
                await refreshAll()
            } else {
                session = .needsProfile
            }
        } catch {
            session = .error(friendlyError(error))
        }
    }

    func createProfile(name: String, avatar: String) async {
        guard let uid else { return }
        busy = true
        defer { busy = false }
        do {
            profile = try await cloud.createProfile(uid: uid, name: name, avatar: avatar)
            session = .ready
            showToast("Konto gotowe! Twój kod: \(profile?.friendCode ?? "")")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func refreshAll() async {
        guard let profile else { return }
        await ensureSoloMember()
        await refreshFriends()
        await refreshTournaments()
        let valid = profile.tournamentCodes + [Self.soloCode]
        if activeTournamentCode == nil || !valid.contains(activeTournamentCode ?? "") {
            activeTournamentCode = Self.soloCode
        }
        await refreshBets()
    }

    /// Każdy gracz ma własne konto solo (pseudo-turniej "SOLO") —
    /// można stawiać dla siebie, bez turnieju ze znajomymi.
    private func ensureSoloMember() async {
        guard let uid, let profile else { return }
        do {
            if let member = try await cloud.fetchMember(tournamentCode: Self.soloCode, uid: uid) {
                members[Self.soloCode] = [member]
            } else {
                try await cloud.createMember(tournamentCode: Self.soloCode, profile: profile, coins: Self.soloStartCoins)
                if let member = try await cloud.fetchMember(tournamentCode: Self.soloCode, uid: uid) {
                    members[Self.soloCode] = [member]
                }
            }
        } catch {
            // brak sieci — spróbujemy przy następnym odświeżeniu
        }
    }

    // MARK: - Znajomi

    func refreshFriends() async {
        guard let profile else { return }
        friends = await cloud.fetchProfiles(byFriendCodes: profile.friendCodes)
    }

    func addFriend(code: String) async {
        guard let uid, let profile else { return }
        let normalized = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        guard normalized != profile.friendCode else {
            showToast("To Twój własny kod :)")
            return
        }
        guard !profile.friendCodes.contains(normalized) else {
            showToast("Ten gracz jest już w znajomych.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            let friend = try await cloud.profileByFriendCode(normalized)
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var codes = (record["friendCodes"] as? [String]) ?? []
                if !codes.contains(normalized) { codes.append(normalized) }
                record["friendCodes"] = codes
            }
            await refreshFriends()
            showToast("Dodano: \(friend.name)")
        } catch {
            showToast(friendlyError(error))
        }
    }

    // MARK: - Turnieje

    func refreshTournaments() async {
        guard let profile else { return }
        var fetched: [Tournament] = []
        for code in profile.tournamentCodes {
            if let tournament = try? await cloud.fetchTournament(code: code) {
                fetched.append(tournament)
                if let ranking = try? await cloud.fetchMembers(of: tournament) {
                    members[tournament.code] = ranking
                }
            }
        }
        tournaments = fetched.sorted { $0.createdAt > $1.createdAt }

        // odśwież też konto solo
        if let uid, let member = try? await cloud.fetchMember(tournamentCode: Self.soloCode, uid: uid) {
            members[Self.soloCode] = [member]
        }
    }

    // MARK: - Ulubiona i lubiane drużyny

    func setFavoriteTeam(_ team: TeamSearchResult?) async {
        guard let uid else { return }
        busy = true
        defer { busy = false }
        do {
            profile = try await cloud.updateProfile(uid: uid) { record in
                record["favoriteTeam"] = team?.name
                record["favoriteTeamBadge"] = team?.badge?.absoluteString
            }
            showToast(team != nil ? "Ulubiona drużyna: \(team!.name)" : "Usunięto ulubioną drużynę")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func addLikedTeam(_ team: TeamSearchResult) async {
        guard let uid, let profile else { return }
        guard !profile.likedTeams.contains(team.name) else {
            showToast("Ta drużyna jest już na liście.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var teams = (record["likedTeams"] as? [String]) ?? []
                if !teams.contains(team.name) { teams.append(team.name) }
                record["likedTeams"] = teams
            }
            showToast("Dodano do lubianych: \(team.name)")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func removeLikedTeam(_ name: String) async {
        guard let uid else { return }
        busy = true
        defer { busy = false }
        do {
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var teams = (record["likedTeams"] as? [String]) ?? []
                teams.removeAll { $0 == name }
                record["likedTeams"] = teams.isEmpty ? nil : teams
            }
        } catch {
            showToast(friendlyError(error))
        }
    }

    // MARK: - Zmiana awatara

    func setAvatar(_ symbol: String) async {
        guard let uid, let profile else { return }
        busy = true
        defer { busy = false }
        do {
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                record["avatar"] = symbol
            }
            // zaktualizuj kopie awatara we wszystkich rankingach
            for code in profile.tournamentCodes + [Self.soloCode] {
                _ = try? await cloud.updateMember(tournamentCode: code, uid: uid) { record in
                    record["avatar"] = symbol
                }
            }
            await refreshTournaments()
            showToast("Awatar zmieniony!")
        } catch {
            showToast(friendlyError(error))
        }
    }

    // MARK: - Statystyki profilu

    struct ProfileStats: Equatable {
        var bets = 0
        var wonBets = 0
        var lostBets = 0
        var openBets = 0
        var staked = 0
        var payout = 0
        var predictions = 0
        var typerPoints = 0
        var tournamentsPlayed = 0
        var tournamentsWon = 0

        var settledBets: Int { wonBets + lostBets }

        var winRatePercent: Int? {
            guard settledBets > 0 else { return nil }
            return Int((Double(wonBets) / Double(settledBets) * 100).rounded())
        }

        var winRate: String {
            winRatePercent.map { "\($0)%" } ?? "—"
        }

        /// Bilans monet z kuponów (wypłaty minus stawki).
        var balance: Int { payout - staked }
    }

    @Published var stats: ProfileStats?

    func computeStats() async {
        guard let uid, let profile else { return }
        var result = ProfileStats()

        result.tournamentsPlayed = tournaments.count
        result.tournamentsWon = tournaments.filter { tournament in
            tournament.isFinished && (members[tournament.code]?.first?.uid == uid)
        }.count

        for tournament in tournaments where tournament.isTyper {
            if let member = myMember(in: tournament) {
                result.typerPoints += member.coins
                result.predictions += member.predIds.count
            }
        }

        var betIds: [String] = []
        for code in profile.tournamentCodes + [Self.soloCode] {
            if let member = members[code]?.first(where: { $0.uid == uid }) {
                betIds.append(contentsOf: member.betIds)
            }
        }
        let bets = (try? await cloud.fetchBets(ids: betIds)) ?? []
        result.bets = bets.count
        result.wonBets = bets.filter { $0.status == .won }.count
        result.lostBets = bets.filter { $0.status == .lost }.count
        result.openBets = bets.filter { $0.status == .open }.count
        result.staked = bets.reduce(0) { $0 + $1.stake }
        result.payout = bets.reduce(0) { $0 + $1.payout }

        stats = result
    }

    func createTournament(
        name: String,
        startCoins: Int,
        endDate: Date?,
        mode: TournamentMode = .coins,
        sportId: String? = nil,
        leagueId: String? = nil,
        leagueName: String? = nil,
        scoring: TyperScoring = TyperScoring(),
        markets: [TyperMarket] = TyperMarket.allCases
    ) async {
        guard let uid, let profile else { return }
        busy = true
        defer { busy = false }
        do {
            let tournament = try await cloud.createTournament(
                name: name,
                startCoins: mode == .typer ? 0 : startCoins,
                endDate: endDate,
                owner: profile,
                mode: mode,
                sportId: sportId,
                leagueId: leagueId,
                leagueName: leagueName,
                scoring: scoring,
                markets: markets
            )
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var codes = (record["tournamentCodes"] as? [String]) ?? []
                if !codes.contains(tournament.code) { codes.append(tournament.code) }
                record["tournamentCodes"] = codes
            }
            if mode == .coins {
                activeTournamentCode = tournament.code
            }
            await refreshTournaments()
            showToast("Turniej utworzony! Kod: \(tournament.code)")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func joinTournament(code: String) async {
        guard let uid, let profile else { return }
        busy = true
        defer { busy = false }
        do {
            let tournament = try await cloud.joinTournament(code: code, profile: profile)
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var codes = (record["tournamentCodes"] as? [String]) ?? []
                if !codes.contains(tournament.code) { codes.append(tournament.code) }
                record["tournamentCodes"] = codes
            }
            if !tournament.isTyper {
                activeTournamentCode = tournament.code
            }
            await refreshTournaments()
            showToast("Dołączono do: \(tournament.name)")
        } catch {
            showToast(friendlyError(error))
        }
    }

    /// Opuszcza turniej (uczestnik) lub kasuje go w całości (właściciel).
    func leaveOrDeleteTournament(_ tournament: Tournament) async {
        guard let uid else { return }
        busy = true
        defer { busy = false }
        do {
            let isOwner = tournament.ownerUid == uid
            if isOwner {
                try await cloud.deleteTournament(tournament)
            } else {
                try await cloud.leaveTournament(code: tournament.code, uid: uid)
            }

            // wypisz turniej z mojego profilu
            self.profile = try await cloud.updateProfile(uid: uid) { record in
                var codes = (record["tournamentCodes"] as? [String]) ?? []
                codes.removeAll { $0 == tournament.code }
                record["tournamentCodes"] = codes.isEmpty ? nil : codes
            }

            // posprzątaj stan lokalny
            tournaments.removeAll { $0.code == tournament.code }
            members[tournament.code] = nil
            predictions[tournament.code] = nil
            typerMatches[tournament.code] = nil
            if activeTournamentCode == tournament.code {
                activeTournamentCode = Self.soloCode
                await refreshBets()
            }

            await refreshTournaments()
            showToast(isOwner ? "Turniej usunięty" : "Opuściłeś turniej")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func claimDailyBonus(code: String) async {
        guard let uid else { return }
        guard let member = members[code]?.first(where: { $0.uid == uid }), canClaimBonus(member) else { return }
        busy = true
        defer { busy = false }
        do {
            _ = try await cloud.updateMember(tournamentCode: code, uid: uid) { record in
                record["coins"] = ((record["coins"] as? Int) ?? 0) + Self.dailyBonus
                record["lastBonusDay"] = Date()
            }
            await refreshTournaments()
            showToast("+\(Self.dailyBonus) monet — dzienny bonus!")
        } catch {
            showToast(friendlyError(error))
        }
    }

    func canClaimBonus(_ member: TournamentMember) -> Bool {
        guard let last = member.lastBonusDay else { return true }
        return !Calendar.current.isDateInToday(last)
    }

    // MARK: - Kupony

    func placeBet(selections: [Selection], stake: Int) async -> Bool {
        guard let uid, let code = activeTournamentCode else { return false }
        guard let member = activeMember else {
            showToast("Wybierz tryb gry: solo albo turniej (zakładka Turnieje).")
            return false
        }
        if !isSoloActive {
            guard let tournament = activeTournament, !tournament.isFinished else {
                showToast("Ten turniej już się zakończył.")
                return false
            }
            guard !tournament.isTyper else {
                showToast("To turniej typerski — typuj wyniki w jego szczegółach.")
                return false
            }
        }
        guard !selections.isEmpty, stake > 0 else { return false }
        guard stake <= member.coins else {
            showToast("Za mało monet na tym koncie.")
            return false
        }
        // typy przedmeczowe muszą być postawione przed startem; typy LIVE mogą trwać
        guard !selections.contains(where: { !$0.isLive && $0.matchDate < Date() }) else {
            showToast("Któryś z meczów już się zaczął — usuń go z kuponu.")
            return false
        }
        busy = true
        defer { busy = false }
        do {
            _ = try await cloud.placeBet(
                tournamentCode: code, uid: uid, selections: selections, stake: stake
            )
            await refreshTournaments()
            await refreshBets()
            showToast("Kupon postawiony! Powodzenia!")
            return true
        } catch {
            showToast(friendlyError(error))
            return false
        }
    }

    func refreshBets() async {
        guard let code = activeTournamentCode, let uid else {
            myBets = []
            return
        }
        guard let member = members[code]?.first(where: { $0.uid == uid }) else {
            myBets = []
            return
        }
        myBets = (try? await cloud.fetchBets(ids: member.betIds)) ?? []
    }

    // MARK: - Typer: typy i mecze ligi

    /// Moje typy per turniej typerski (kod -> typy).
    @Published var predictions: [String: [Prediction]] = [:]
    /// Mecze ligi turnieju typerskiego (kod -> mecze).
    @Published var typerMatches: [String: [Match]] = [:]

    func myPrediction(code: String, matchId: String) -> Prediction? {
        predictions[code]?.first { $0.matchId == matchId }
    }

    func refreshTyper(_ tournament: Tournament) async {
        guard tournament.isTyper, let uid else { return }

        // mecze ligi turnieju
        if let sportId = tournament.sportId, let leagueId = tournament.leagueId {
            let all = await SportsAPI.upcoming(sportId: sportId)
            typerMatches[tournament.code] = all.filter { $0.leagueId == leagueId }
        }

        // moje typy
        if let member = try? await cloud.fetchMember(tournamentCode: tournament.code, uid: uid) {
            predictions[tournament.code] = (try? await cloud.fetchPredictions(ids: member.predIds)) ?? []
        }

        await settlePredictions(tournament)
    }

    func savePrediction(
        tournament: Tournament,
        match: Match,
        predPick: Pick? = nil,
        predHome: Int? = nil,
        predAway: Int? = nil,
        predOver: Bool? = nil,
        predBtts: Bool? = nil
    ) async {
        guard let uid else { return }
        guard match.status == .upcoming else {
            showToast("Ten mecz już się zaczął — nie można typować.")
            return
        }
        guard predPick != nil || (predHome != nil && predAway != nil) || predOver != nil || predBtts != nil else {
            showToast("Zaznacz przynajmniej jeden typ.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            let saved = try await cloud.savePrediction(
                tournamentCode: tournament.code, uid: uid,
                match: match, predPick: predPick,
                predHome: predHome, predAway: predAway,
                predOver: predOver, predBtts: predBtts
            )
            var list = predictions[tournament.code] ?? []
            list.removeAll { $0.id == saved.id }
            list.append(saved)
            predictions[tournament.code] = list.sorted { $0.matchDate < $1.matchDate }
            showToast("Typ zapisany: \(saved.shortLabel)")
        } catch {
            showToast(friendlyError(error))
        }
    }

    /// Rozlicza moje typy po prawdziwych wynikach i dolicza punkty.
    private func settlePredictions(_ tournament: Tournament) async {
        guard let uid else { return }
        let open = (predictions[tournament.code] ?? []).filter { !$0.settled }
        let cutoff = Date().addingTimeInterval(-100 * 60)
        let due = open.filter { $0.matchDate < cutoff }
        guard !due.isEmpty else { return }

        var totalGained = 0
        for prediction in due {
            guard let match = try? await SportsAPI.result(matchId: prediction.matchId, around: prediction.matchDate),
                  match.finished,
                  let actualHome = match.homeScore,
                  let actualAway = match.awayScore else { continue }

            let points = Self.score(prediction: prediction, actualHome: actualHome, actualAway: actualAway, scoring: tournament.scoring)

            do {
                let updated = try await cloud.updatePrediction(id: prediction.id) { record in
                    record["settled"] = 1
                    record["points"] = points
                    record["actualHome"] = actualHome
                    record["actualAway"] = actualAway
                }
                var list = predictions[tournament.code] ?? []
                list.removeAll { $0.id == updated.id }
                list.append(updated)
                predictions[tournament.code] = list.sorted { $0.matchDate < $1.matchDate }
                totalGained += points
            } catch {
                continue
            }
        }

        if totalGained > 0 {
            _ = try? await cloud.updateMember(tournamentCode: tournament.code, uid: uid) { record in
                record["coins"] = ((record["coins"] as? Int) ?? 0) + totalGained
            }
            showToast("Typy rozliczone: +\(totalGained) pkt!")
        } else if !due.isEmpty {
            // odśwież ranking nawet przy 0 pkt (typy oznaczone jako rozliczone)
        }
        await refreshTournaments()
    }

    static func score(prediction: Prediction, actualHome: Int, actualAway: Int, scoring: TyperScoring) -> Int {
        var points = 0
        let actual: Pick = actualHome > actualAway ? .home : (actualHome < actualAway ? .away : .draw)

        // dokładny wynik (jeśli wytypowany)
        if let predHome = prediction.predHome, let predAway = prediction.predAway,
           predHome == actualHome, predAway == actualAway {
            points += scoring.exact
        } else {
            // zwycięzca: typ 1/X/2 albo wyprowadzony z wpisanego wyniku
            var predicted = prediction.predPick
            if predicted == nil, let predHome = prediction.predHome, let predAway = prediction.predAway {
                predicted = predHome > predAway ? .home : (predHome < predAway ? .away : .draw)
            }
            if let predicted, predicted == actual {
                points += predicted == .draw ? scoring.draw : scoring.outcome
            }
        }

        // dodatkowe typy
        if let over = prediction.predOver, (actualHome + actualAway >= 3) == over {
            points += scoring.overUnder
        }
        if let btts = prediction.predBtts, (actualHome > 0 && actualAway > 0) == btts {
            points += scoring.btts
        }

        return points
    }

    // MARK: - Rozliczanie po prawdziwych wynikach

    func settleMyBets() async {
        guard let uid else { return }
        let open = myBets.filter { $0.status == .open }
        guard !open.isEmpty else { return }

        let cutoff = Date().addingTimeInterval(-100 * 60)
        var pending: [String: Date] = [:]
        for bet in open {
            for selection in bet.selections
            where selection.won == nil && selection.matchDate < cutoff && !selection.matchId.hasPrefix("demo-") {
                pending[selection.matchId] = selection.matchDate
            }
        }
        guard !pending.isEmpty else { return }

        var results: [String: Match] = [:]
        for (id, matchDate) in pending {
            if let match = try? await SportsAPI.result(matchId: id, around: matchDate), match.finished {
                results[id] = match
            }
        }
        guard !results.isEmpty else { return }

        for bet in open {
            var selections = bet.selections
            for index in selections.indices {
                if selections[index].won == nil,
                   let match = results[selections[index].matchId],
                   let homeScore = match.homeScore,
                   let awayScore = match.awayScore {
                    selections[index].won = selections[index].isWinner(homeScore: homeScore, awayScore: awayScore)
                }
            }

            var newStatus = bet.status
            if selections.contains(where: { $0.won == false }) {
                newStatus = .lost
            } else if selections.allSatisfy({ $0.won == true }) {
                newStatus = .won
            }

            let changed = newStatus != bet.status || selections != bet.selections
            guard changed else { continue }

            let payout = newStatus == .won ? bet.potentialWin : 0
            let encoded = try? JSONEncoder().encode(selections)
            do {
                _ = try await cloud.updateBet(id: bet.id) { record in
                    record["status"] = newStatus.rawValue
                    record["payout"] = payout
                    if let encoded { record["selections"] = encoded }
                }
                if newStatus == .won {
                    _ = try await cloud.updateMember(tournamentCode: bet.tournamentCode, uid: uid) { record in
                        record["coins"] = ((record["coins"] as? Int) ?? 0) + payout
                    }
                    showToast("Kupon rozliczony — wygrana \(payout) monet!")
                }
            } catch {
                continue
            }
        }
        await refreshTournaments()
        await refreshBets()
    }

    // MARK: - Pomocnicze

    func showToast(_ message: String) {
        withAnimation { toast = message }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            withAnimation { self.toast = nil }
        }
    }

    private func friendlyError(_ error: Error) -> String {
        if let cloudError = error as? CloudError {
            return cloudError.localizedDescription
        }
        return "Problem z połączeniem online: \(error.localizedDescription)"
    }
}
