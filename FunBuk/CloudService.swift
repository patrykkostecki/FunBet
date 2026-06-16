import Foundation
import CloudKit

// MARK: - Modele online

struct OnlineProfile: Identifiable, Hashable {
    var uid: String          // recordName użytkownika iCloud
    var name: String
    var avatar: String
    var friendCode: String
    var friendCodes: [String]
    var tournamentCodes: [String]
    var favoriteTeam: String?
    var favoriteTeamBadge: String?
    var likedTeams: [String] = []

    var id: String { uid }
}

enum TournamentMode: String {
    case coins   // klasyczne kupony za monety
    case typer   // typowanie wyników meczów jednej ligi za punkty
}

struct TyperScoring: Hashable {
    var exact: Int = 5     // dokładny wynik
    var outcome: Int = 3   // trafiony zwycięzca
    var draw: Int = 1      // trafiony remis
    var overUnder: Int = 1 // trafione gole +/- 2,5
    var btts: Int = 1      // trafione "obie strzelą"
}

/// Rynki dostępne w turnieju typerskim.
enum TyperMarket: String, CaseIterable {
    case winner  // kto wygra (1/X/2)
    case exact   // dokładny wynik
    case ou      // gole +/- 2,5
    case btts    // obie strzelą
}

struct Tournament: Identifiable, Hashable {
    var code: String
    var name: String
    var ownerUid: String
    var startCoins: Int
    var endDate: Date?
    var memberUids: [String]
    var createdAt: Date
    var mode: TournamentMode
    // tryb typer:
    var sportId: String?
    var leagueId: String?
    var leagueName: String?
    var scoring: TyperScoring
    var markets: [String] = TyperMarket.allCases.map { $0.rawValue }

    var id: String { code }

    var isTyper: Bool { mode == .typer }

    func hasMarket(_ market: TyperMarket) -> Bool {
        markets.contains(market.rawValue)
    }

    var isFinished: Bool {
        guard let endDate else { return false }
        return endDate < Date()
    }
}

struct Prediction: Identifiable, Hashable {
    var id: String          // recordName: pr-<KOD>-<uid>-<klucz meczu>
    var tournamentCode: String
    var uid: String
    var matchId: String
    var home: String
    var away: String
    var matchDate: Date
    var predPick: Pick?     // kto wygra (nil = bez typu)
    var predHome: Int?      // dokładny wynik (nil = bez typu)
    var predAway: Int?
    var predOver: Bool?     // typ na gole +/- 2,5 (nil = bez typu)
    var predBtts: Bool?     // typ na "obie strzelą" (nil = bez typu)
    var settled: Bool
    var points: Int
    var actualHome: Int?
    var actualAway: Int?

    /// Krótki opis typu do wiersza meczu, np. "2:1" albo "1".
    var shortLabel: String {
        if let h = predHome, let a = predAway { return "\(h):\(a)" }
        if let pick = predPick { return pick.rawValue }
        if predOver != nil || predBtts != nil { return "✓" }
        return "—"
    }

    static func recordName(tournamentCode: String, uid: String, matchId: String) -> String {
        "pr-\(tournamentCode)-\(uid)-\(matchKey(matchId))"
    }

    /// Stabilny klucz meczu (FNV-1a) — id ESPN zawiera znaki "|" i "/".
    static func matchKey(_ matchId: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in matchId.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 36)
    }
}

struct TournamentMember: Identifiable, Hashable {
    var tournamentCode: String
    var uid: String
    var name: String
    var avatar: String
    var coins: Int
    var lastBonusDay: Date?
    var betIds: [String]
    var predIds: [String] = []

    var id: String { "\(tournamentCode)-\(uid)" }
}

struct OnlineBet: Identifiable, Hashable {
    var id: String
    var tournamentCode: String
    var uid: String
    var selections: [Selection]
    var stake: Int
    var status: SlipStatus
    var payout: Int
    var placedAt: Date

    var totalOdds: Double { selections.reduce(1) { $0 * $1.odds } }
    var potentialWin: Int { Int((Double(stake) * totalOdds).rounded()) }
}

enum CloudError: LocalizedError {
    case noAccount
    case notFound(String)
    case codeTaken

    var errorDescription: String? {
        switch self {
        case .noAccount: return "Zaloguj się do iCloud w Ustawieniach, żeby grać online."
        case .notFound(let what): return what
        case .codeTaken: return "Spróbuj jeszcze raz — wylosowany kod był zajęty."
        }
    }
}

// MARK: - Serwis CloudKit
//
// Wszystkie rekordy mają deterministyczne nazwy (profile-<uid>, trn-<KOD>,
// tm-<KOD>-<uid>, code-<KOD>), więc nie potrzebujemy żadnych zapytań CKQuery
// ani konfiguracji indeksów — wystarczą fetche po identyfikatorach.

final class CloudService {
    static let shared = CloudService()

    private let container = CKContainer(identifier: "iCloud.pl.funbuk.app")
    private var db: CKDatabase { container.publicCloudDatabase }

    private init() {}

    // MARK: Konto

    func accountAvailable() async -> Bool {
        (try? await container.accountStatus()) == .available
    }

    func userId() async throws -> String {
        try await container.userRecordID().recordName
    }

    // MARK: Profil

    func fetchProfile(uid: String) async throws -> OnlineProfile? {
        guard let record = try await fetchRecord(name: "profile-\(uid)") else { return nil }
        return Self.profile(from: record)
    }

    func createProfile(uid: String, name: String, avatar: String) async throws -> OnlineProfile {
        // unikalny kod znajomego rezerwowany rekordem code-<KOD>
        var friendCode = Self.randomCode()
        for _ in 0..<5 {
            let codeRecord = CKRecord(
                recordType: "Code",
                recordID: CKRecord.ID(recordName: "code-\(friendCode)")
            )
            codeRecord["uid"] = uid
            do {
                _ = try await db.save(codeRecord)
                break
            } catch let error as CKError where error.code == .serverRecordChanged {
                friendCode = Self.randomCode()
            }
        }

        let record = CKRecord(
            recordType: "Profile",
            recordID: CKRecord.ID(recordName: "profile-\(uid)")
        )
        record["name"] = name
        record["avatar"] = avatar
        record["friendCode"] = friendCode
        // Uwaga: NIE zapisujemy pustych list — CloudKit nie umie z nich
        // wywnioskować typu pola ("cannot use an empty list to initialize
        // a new field"). Brakujące pole czytamy potem jako [].
        let saved = try await db.save(record)
        return Self.profile(from: saved)
    }

    func updateProfile(uid: String, mutate: @escaping (CKRecord) -> Void) async throws -> OnlineProfile {
        let record = try await requireRecord(name: "profile-\(uid)", what: "Nie znaleziono profilu.")
        mutate(record)
        let saved = try await saveResolvingConflict(record, mutate: mutate)
        return Self.profile(from: saved)
    }

    // MARK: Znajomi

    func profileByFriendCode(_ code: String) async throws -> OnlineProfile {
        let normalized = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let codeRecord = try await fetchRecord(name: "code-\(normalized)"),
              let uid = codeRecord["uid"] as? String,
              let profile = try await fetchProfile(uid: uid) else {
            throw CloudError.notFound("Nie znaleziono gracza o kodzie \(normalized).")
        }
        return profile
    }

    func fetchProfiles(byFriendCodes codes: [String]) async -> [OnlineProfile] {
        var result: [OnlineProfile] = []
        await withTaskGroup(of: OnlineProfile?.self) { group in
            for code in codes {
                group.addTask { try? await self.profileByFriendCode(code) }
            }
            for await profile in group {
                if let profile { result.append(profile) }
            }
        }
        return result.sorted { $0.name < $1.name }
    }

    // MARK: Turnieje

    func createTournament(
        name: String,
        startCoins: Int,
        endDate: Date?,
        owner: OnlineProfile,
        mode: TournamentMode = .coins,
        sportId: String? = nil,
        leagueId: String? = nil,
        leagueName: String? = nil,
        scoring: TyperScoring = TyperScoring(),
        markets: [TyperMarket] = TyperMarket.allCases
    ) async throws -> Tournament {
        let code = Self.randomCode()
        let record = CKRecord(
            recordType: "Tournament",
            recordID: CKRecord.ID(recordName: "trn-\(code)")
        )
        record["name"] = name
        record["code"] = code
        record["ownerUid"] = owner.uid
        record["startCoins"] = startCoins
        record["endDate"] = endDate
        record["memberUids"] = [owner.uid]
        record["createdAt"] = Date()
        record["mode"] = mode.rawValue
        record["sportId"] = sportId
        record["leagueId"] = leagueId
        record["leagueName"] = leagueName
        record["ptsExact"] = scoring.exact
        record["ptsOutcome"] = scoring.outcome
        record["ptsDraw"] = scoring.draw
        record["ptsOU"] = scoring.overUnder
        record["ptsBtts"] = scoring.btts
        record["markets"] = markets.isEmpty
            ? [TyperMarket.winner.rawValue]
            : markets.map { $0.rawValue }
        let saved = try await db.save(record)

        try await createMember(tournamentCode: code, profile: owner, coins: startCoins)
        return Self.tournament(from: saved)
    }

    func joinTournament(code: String, profile: OnlineProfile) async throws -> Tournament {
        let normalized = code.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard let record = try await fetchRecord(name: "trn-\(normalized)") else {
            throw CloudError.notFound("Nie znaleziono turnieju o kodzie \(normalized).")
        }
        var tournament = Self.tournament(from: record)

        if !tournament.memberUids.contains(profile.uid) {
            try await createMember(tournamentCode: tournament.code, profile: profile, coins: tournament.startCoins)
            let mutate: (CKRecord) -> Void = { rec in
                var uids = (rec["memberUids"] as? [String]) ?? []
                if !uids.contains(profile.uid) { uids.append(profile.uid) }
                rec["memberUids"] = uids
            }
            mutate(record)
            let saved = try await saveResolvingConflict(record, mutate: mutate)
            tournament = Self.tournament(from: saved)
        }
        return tournament
    }

    func fetchTournament(code: String) async throws -> Tournament? {
        guard let record = try await fetchRecord(name: "trn-\(code)") else { return nil }
        return Self.tournament(from: record)
    }

    /// Opuszczenie turnieju przez uczestnika: usuwa jego rekord gracza
    /// i wypisuje go z listy uczestników turnieju.
    func leaveTournament(code: String, uid: String) async throws {
        // skasuj rekord członka (wraz z jego kuponami/typami — czyszczone leniwie)
        try? await db.deleteRecord(withID: CKRecord.ID(recordName: "tm-\(code)-\(uid)"))

        if let record = try await fetchRecord(name: "trn-\(code)") {
            let mutate: (CKRecord) -> Void = { rec in
                var uids = (rec["memberUids"] as? [String]) ?? []
                uids.removeAll { $0 == uid }
                rec["memberUids"] = uids.isEmpty ? nil : uids
            }
            mutate(record)
            _ = try? await saveResolvingConflict(record, mutate: mutate)
        }
    }

    /// Trwałe usunięcie turnieju przez właściciela: kasuje rekordy graczy
    /// wszystkich uczestników i sam rekord turnieju.
    func deleteTournament(_ tournament: Tournament) async throws {
        for memberUid in tournament.memberUids {
            try? await db.deleteRecord(withID: CKRecord.ID(recordName: "tm-\(tournament.code)-\(memberUid)"))
        }
        try? await db.deleteRecord(withID: CKRecord.ID(recordName: "trn-\(tournament.code)"))
    }

    func fetchMembers(of tournament: Tournament) async throws -> [TournamentMember] {
        let ids = tournament.memberUids.map {
            CKRecord.ID(recordName: "tm-\(tournament.code)-\($0)")
        }
        guard !ids.isEmpty else { return [] }
        let results = try await db.records(for: ids)
        return results.values
            .compactMap { try? $0.get() }
            .map { Self.member(from: $0) }
            .sorted { $0.coins > $1.coins }
    }

    func fetchMember(tournamentCode: String, uid: String) async throws -> TournamentMember? {
        guard let record = try await fetchRecord(name: "tm-\(tournamentCode)-\(uid)") else { return nil }
        return Self.member(from: record)
    }

    func createMember(tournamentCode: String, profile: OnlineProfile, coins: Int) async throws {
        let record = CKRecord(
            recordType: "TournamentMember",
            recordID: CKRecord.ID(recordName: "tm-\(tournamentCode)-\(profile.uid)")
        )
        record["tournamentCode"] = tournamentCode
        record["uid"] = profile.uid
        record["name"] = profile.name
        record["avatar"] = profile.avatar
        record["coins"] = coins
        // betIds celowo pomijamy, dopóki lista jest pusta (patrz createProfile)
        _ = try await db.save(record)
    }

    func updateMember(tournamentCode: String, uid: String, mutate: @escaping (CKRecord) -> Void) async throws -> TournamentMember {
        let record = try await requireRecord(
            name: "tm-\(tournamentCode)-\(uid)",
            what: "Nie jesteś uczestnikiem tego turnieju."
        )
        mutate(record)
        let saved = try await saveResolvingConflict(record, mutate: mutate)
        return Self.member(from: saved)
    }

    // MARK: Typy (tryb typer)

    /// Zapis lub aktualizacja typu na mecz (przed jego rozpoczęciem).
    func savePrediction(
        tournamentCode: String,
        uid: String,
        match: Match,
        predPick: Pick?,
        predHome: Int?,
        predAway: Int?,
        predOver: Bool?,
        predBtts: Bool?
    ) async throws -> Prediction {
        let name = Prediction.recordName(tournamentCode: tournamentCode, uid: uid, matchId: match.id)
        let record: CKRecord
        var isNew = false
        if let existing = try await fetchRecord(name: name) {
            record = existing
        } else {
            record = CKRecord(recordType: "Prediction", recordID: CKRecord.ID(recordName: name))
            isNew = true
        }
        record["tournamentCode"] = tournamentCode
        record["uid"] = uid
        record["matchId"] = match.id
        record["home"] = match.home
        record["away"] = match.away
        record["matchDate"] = match.date
        record["predPick"] = predPick?.rawValue
        record["predHome"] = predHome
        record["predAway"] = predAway
        record["predOver"] = predOver.map { $0 ? 1 : 0 }
        record["predBtts"] = predBtts.map { $0 ? 1 : 0 }
        record["settled"] = 0
        record["points"] = 0
        let saved = try await db.save(record)

        if isNew {
            _ = try await updateMember(tournamentCode: tournamentCode, uid: uid) { rec in
                var ids = (rec["predIds"] as? [String]) ?? []
                if !ids.contains(name) { ids.append(name) }
                rec["predIds"] = ids
            }
        }
        return Self.prediction(from: saved)
    }

    func fetchPredictions(ids: [String]) async throws -> [Prediction] {
        guard !ids.isEmpty else { return [] }
        let recordIds = ids.map { CKRecord.ID(recordName: $0) }
        let results = try await db.records(for: recordIds)
        return results.values
            .compactMap { try? $0.get() }
            .map { Self.prediction(from: $0) }
            .sorted { $0.matchDate < $1.matchDate }
    }

    func updatePrediction(id: String, mutate: @escaping (CKRecord) -> Void) async throws -> Prediction {
        let record = try await requireRecord(name: id, what: "Nie znaleziono typu.")
        mutate(record)
        let saved = try await saveResolvingConflict(record, mutate: mutate)
        return Self.prediction(from: saved)
    }

    // MARK: Kupony

    func placeBet(tournamentCode: String, uid: String, selections: [Selection], stake: Int) async throws -> OnlineBet {
        let betId = "bet-\(UUID().uuidString)"
        let record = CKRecord(recordType: "Bet", recordID: CKRecord.ID(recordName: betId))
        record["tournamentCode"] = tournamentCode
        record["uid"] = uid
        record["stake"] = stake
        record["status"] = SlipStatus.open.rawValue
        record["payout"] = 0
        record["placedAt"] = Date()
        record["selections"] = try JSONEncoder().encode(selections)
        let saved = try await db.save(record)

        _ = try await updateMember(tournamentCode: tournamentCode, uid: uid) { rec in
            rec["coins"] = max(0, ((rec["coins"] as? Int) ?? 0) - stake)
            var ids = (rec["betIds"] as? [String]) ?? []
            ids.append(betId)
            rec["betIds"] = ids
        }
        return Self.bet(from: saved)
    }

    func fetchBets(ids: [String]) async throws -> [OnlineBet] {
        guard !ids.isEmpty else { return [] }
        let recordIds = ids.map { CKRecord.ID(recordName: $0) }
        let results = try await db.records(for: recordIds)
        return results.values
            .compactMap { try? $0.get() }
            .map { Self.bet(from: $0) }
            .sorted { $0.placedAt > $1.placedAt }
    }

    func updateBet(id: String, mutate: @escaping (CKRecord) -> Void) async throws -> OnlineBet {
        let record = try await requireRecord(name: id, what: "Nie znaleziono kuponu.")
        mutate(record)
        let saved = try await saveResolvingConflict(record, mutate: mutate)
        return Self.bet(from: saved)
    }

    // MARK: Pomocnicze

    private func fetchRecord(name: String) async throws -> CKRecord? {
        do {
            return try await db.record(for: CKRecord.ID(recordName: name))
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    private func requireRecord(name: String, what: String) async throws -> CKRecord {
        guard let record = try await fetchRecord(name: name) else {
            throw CloudError.notFound(what)
        }
        return record
    }

    /// Zapis z obsługą konfliktu wersji: przy `serverRecordChanged` nakładamy
    /// zmianę na świeży rekord serwera i zapisujemy ponownie.
    private func saveResolvingConflict(_ record: CKRecord, mutate: @escaping (CKRecord) -> Void) async throws -> CKRecord {
        do {
            return try await db.save(record)
        } catch let error as CKError where error.code == .serverRecordChanged {
            guard let server = error.serverRecord else { throw error }
            mutate(server)
            return try await db.save(server)
        }
    }

    private static func randomCode() -> String {
        let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
        return String((0..<6).map { _ in alphabet.randomElement()! })
    }

    // MARK: Mapowanie rekordów

    private static func profile(from record: CKRecord) -> OnlineProfile {
        OnlineProfile(
            uid: String(record.recordID.recordName.dropFirst("profile-".count)),
            name: record["name"] as? String ?? "Gracz",
            avatar: record["avatar"] as? String ?? "person.fill",
            friendCode: record["friendCode"] as? String ?? "",
            friendCodes: record["friendCodes"] as? [String] ?? [],
            tournamentCodes: record["tournamentCodes"] as? [String] ?? [],
            favoriteTeam: record["favoriteTeam"] as? String,
            favoriteTeamBadge: record["favoriteTeamBadge"] as? String,
            likedTeams: record["likedTeams"] as? [String] ?? []
        )
    }

    private static func tournament(from record: CKRecord) -> Tournament {
        Tournament(
            code: record["code"] as? String ?? "",
            name: record["name"] as? String ?? "Turniej",
            ownerUid: record["ownerUid"] as? String ?? "",
            startCoins: record["startCoins"] as? Int ?? 1000,
            endDate: record["endDate"] as? Date,
            memberUids: record["memberUids"] as? [String] ?? [],
            createdAt: record["createdAt"] as? Date ?? Date(),
            mode: TournamentMode(rawValue: record["mode"] as? String ?? "coins") ?? .coins,
            sportId: record["sportId"] as? String,
            leagueId: record["leagueId"] as? String,
            leagueName: record["leagueName"] as? String,
            scoring: TyperScoring(
                exact: record["ptsExact"] as? Int ?? 5,
                outcome: record["ptsOutcome"] as? Int ?? 3,
                draw: record["ptsDraw"] as? Int ?? 1,
                overUnder: record["ptsOU"] as? Int ?? 1,
                btts: record["ptsBtts"] as? Int ?? 1
            ),
            markets: record["markets"] as? [String] ?? TyperMarket.allCases.map { $0.rawValue }
        )
    }

    private static func member(from record: CKRecord) -> TournamentMember {
        TournamentMember(
            tournamentCode: record["tournamentCode"] as? String ?? "",
            uid: record["uid"] as? String ?? "",
            name: record["name"] as? String ?? "Gracz",
            avatar: record["avatar"] as? String ?? "person.fill",
            coins: record["coins"] as? Int ?? 0,
            lastBonusDay: record["lastBonusDay"] as? Date,
            betIds: record["betIds"] as? [String] ?? [],
            predIds: record["predIds"] as? [String] ?? []
        )
    }

    private static func prediction(from record: CKRecord) -> Prediction {
        Prediction(
            id: record.recordID.recordName,
            tournamentCode: record["tournamentCode"] as? String ?? "",
            uid: record["uid"] as? String ?? "",
            matchId: record["matchId"] as? String ?? "",
            home: record["home"] as? String ?? "",
            away: record["away"] as? String ?? "",
            matchDate: record["matchDate"] as? Date ?? Date(),
            predPick: (record["predPick"] as? String).flatMap { Pick(rawValue: $0) },
            predHome: record["predHome"] as? Int,
            predAway: record["predAway"] as? Int,
            predOver: (record["predOver"] as? Int).map { $0 == 1 },
            predBtts: (record["predBtts"] as? Int).map { $0 == 1 },
            settled: (record["settled"] as? Int ?? 0) == 1,
            points: record["points"] as? Int ?? 0,
            actualHome: record["actualHome"] as? Int,
            actualAway: record["actualAway"] as? Int
        )
    }

    private static func bet(from record: CKRecord) -> OnlineBet {
        let selections: [Selection]
        if let data = record["selections"] as? Data,
           let decoded = try? JSONDecoder().decode([Selection].self, from: data) {
            selections = decoded
        } else {
            selections = []
        }
        return OnlineBet(
            id: record.recordID.recordName,
            tournamentCode: record["tournamentCode"] as? String ?? "",
            uid: record["uid"] as? String ?? "",
            selections: selections,
            stake: record["stake"] as? Int ?? 0,
            status: SlipStatus(rawValue: record["status"] as? String ?? "open") ?? .open,
            payout: record["payout"] as? Int ?? 0,
            placedAt: record["placedAt"] as? Date ?? Date()
        )
    }
}
