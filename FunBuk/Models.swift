import Foundation

// MARK: - Sport

struct Sport: Identifiable, Hashable {
    let id: String      // ścieżka ESPN, np. "soccer", "basketball"
    let name: String
    let symbol: String  // SF Symbol
    let hasDraw: Bool   // czy istnieje remis (przycisk X)
}

// MARK: - Mecz

enum Pick: String, Codable, CaseIterable, Hashable {
    case home = "1"
    case draw = "X"
    case away = "2"
}

enum MatchStatus {
    case upcoming, inPlay, finished
}

struct Match: Identifiable, Codable, Hashable {
    let id: String      // "E|<sport>/<liga>|<idMeczu>" (ESPN) albo numer (TheSportsDB)
    var sport: String   // id sportu, np. "soccer"
    var leagueId: String
    var leagueName: String
    var home: String
    var away: String
    var date: Date
    var homeBadge: URL?
    var awayBadge: URL?
    var leagueLogo: URL?
    var homeScore: Int?
    var awayScore: Int?
    var finished: Bool
    var inPlay: Bool

    var status: MatchStatus {
        if finished { return .finished }
        if inPlay { return .inPlay }
        if date < Date() { return .inPlay }
        return .upcoming
    }

    var result: Pick? {
        guard finished, let h = homeScore, let a = awayScore else { return nil }
        if h > a { return .home }
        if h < a { return .away }
        return .draw
    }

    func involves(team: String) -> Bool {
        teamNameMatches(home, team) || teamNameMatches(away, team)
    }
}

struct Odds: Codable, Hashable {
    var home: Double
    var draw: Double
    var away: Double

    func value(for pick: Pick) -> Double {
        switch pick {
        case .home: return home
        case .draw: return draw
        case .away: return away
        }
    }
}

// MARK: - Kupon

/// Rynki zakładów.
enum Market: String, Codable {
    case result = "1x2"     // wynik meczu (1/X/2)
    case overUnder = "ou25" // gole powyżej / poniżej 2,5
    case btts = "btts"      // obie drużyny strzelą
}

struct Selection: Identifiable, Codable, Hashable {
    var matchId: String
    var home: String
    var away: String
    var leagueName: String
    var matchDate: Date
    var pick: Pick
    var odds: Double
    var won: Bool?
    var live: Bool?      // typ postawiony w trakcie meczu
    var market: String?  // rawValue Market; nil = wynik meczu

    var id: String { matchId }

    var isLive: Bool { live == true }

    var marketType: Market { market.flatMap { Market(rawValue: $0) } ?? .result }

    /// Pełny opis typu, np. "Arsenal", "Powyżej 2,5 gola".
    var pickDescription: String {
        switch marketType {
        case .result:
            switch pick {
            case .home: return home
            case .draw: return "Remis"
            case .away: return away
            }
        case .overUnder:
            return pick == .home ? "Powyżej 2,5 gola" : "Poniżej 2,5 gola"
        case .btts:
            return pick == .home ? "Obie strzelą: TAK" : "Obie strzelą: NIE"
        }
    }

    /// Krótka plakietka typu do kółka na kuponie.
    var pickBadge: String {
        switch marketType {
        case .result: return pick.rawValue
        case .overUnder: return pick == .home ? "+2,5" : "-2,5"
        case .btts: return pick == .home ? "TAK" : "NIE"
        }
    }

    /// Czy typ wygrał przy danym wyniku meczu.
    func isWinner(homeScore: Int, awayScore: Int) -> Bool {
        switch marketType {
        case .result:
            let result: Pick = homeScore > awayScore ? .home : (homeScore < awayScore ? .away : .draw)
            return result == pick
        case .overUnder:
            let over = homeScore + awayScore >= 3
            return pick == .home ? over : !over
        case .btts:
            let both = homeScore > 0 && awayScore > 0
            return pick == .home ? both : !both
        }
    }
}

enum SlipStatus: String, Codable {
    case open, won, lost

    var label: String {
        switch self {
        case .open: return "W grze"
        case .won: return "Wygrany"
        case .lost: return "Przegrany"
        }
    }
}

// MARK: - Ligi

struct LeagueInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let code: String
}

/// Dopasowanie nazw drużyn z różnych źródeł ("Legia Warsaw" vs "Legia Warszawa").
func teamNameMatches(_ a: String, _ b: String) -> Bool {
    let x = a.lowercased()
    let y = b.lowercased()
    guard x.count > 2, y.count > 2 else { return false }
    return x.contains(y) || y.contains(x)
}

// MARK: - Wyszukiwanie drużyn

struct TeamSearchResult: Identifiable, Hashable {
    let name: String
    let sport: String
    let badge: URL?

    var id: String { name + sport }
}
