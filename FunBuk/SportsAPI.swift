import Foundation

/// Dane meczowe — hybryda dwóch darmowych źródeł:
/// • ESPN (site.api.espn.com): pełne terminarze dzienne, wyniki LIVE, loga drużyn i lig
/// • TheSportsDB: Ekstraklasa (brak w ESPN) i wyszukiwarka drużyn
enum SportsAPI {

    // MARK: - Sporty

    static let sports: [Sport] = [
        Sport(id: "soccer", name: "Piłka nożna", symbol: "soccerball", hasDraw: true),
        Sport(id: "basketball", name: "Koszykówka", symbol: "basketball.fill", hasDraw: false),
        Sport(id: "tennis", name: "Tenis", symbol: "tennisball.fill", hasDraw: false),
        Sport(id: "baseball", name: "Baseball", symbol: "baseball.fill", hasDraw: false),
        Sport(id: "hockey", name: "Hokej", symbol: "hockey.puck.fill", hasDraw: false),
        Sport(id: "football", name: "Futbol am.", symbol: "football.fill", hasDraw: false),
        Sport(id: "mma", name: "MMA", symbol: "figure.boxing", hasDraw: false)
    ]

    static func sport(forId id: String) -> Sport? {
        sports.first { $0.id == id }
    }

    /// Ligi ESPN per sport: (slug, polska nazwa). Ligi bez meczów w najbliższych
    /// dniach po prostu nie pojawiają się na liście (np. przerwa mundialowa).
    private static let espnLeagues: [String: [(String, String)]] = [
        "soccer": [
            // reprezentacje / puchary
            ("fifa.world", "Mundial 2026"),
            ("fifa.friendly", "Mecze towarzyskie"),
            ("fifa.cwc", "Klubowe MŚ"),
            ("uefa.champions", "Liga Mistrzów"),
            ("uefa.europa", "Liga Europy"),
            ("uefa.europa.conf", "Liga Konferencji"),
            ("uefa.nations", "Liga Narodów"),
            ("uefa.euro", "Euro"),
            ("conmebol.libertadores", "Copa Libertadores"),
            ("conmebol.sudamericana", "Copa Sudamericana"),
            ("concacaf.champions", "Liga Mistrzów CONCACAF"),
            ("club.friendly", "Towarzyskie klubowe"),
            // Europa — TOP
            ("eng.1", "Premier League"),
            ("eng.2", "Championship"),
            ("eng.3", "League One (Anglia)"),
            ("eng.4", "League Two (Anglia)"),
            ("eng.fa", "Puchar Anglii"),
            ("eng.league_cup", "Puchar Ligi (Anglia)"),
            ("esp.1", "La Liga"),
            ("esp.2", "La Liga 2"),
            ("esp.copa_del_rey", "Copa del Rey"),
            ("ger.1", "Bundesliga"),
            ("ger.2", "2. Bundesliga"),
            ("ger.dfb_pokal", "Puchar Niemiec"),
            ("ita.1", "Serie A"),
            ("ita.2", "Serie B"),
            ("ita.coppa_italia", "Puchar Włoch"),
            ("fra.1", "Ligue 1"),
            ("fra.2", "Ligue 2"),
            ("por.1", "Liga Portugal"),
            ("ned.1", "Eredivisie"),
            ("tur.1", "Süper Lig"),
            ("sco.1", "Premiership (Szkocja)"),
            ("bel.1", "Liga belgijska"),
            ("gre.1", "Liga grecka"),
            ("rus.1", "Premier Liga (Rosja)"),
            ("ukr.1", "Liga ukraińska"),
            ("aut.1", "Bundesliga (Austria)"),
            ("sui.1", "Super League (Szwajcaria)"),
            ("den.1", "Superliga (Dania)"),
            ("nor.1", "Eliteserien"),
            ("swe.1", "Allsvenskan"),
            ("fin.1", "Veikkausliiga"),
            ("cze.1", "Liga czeska"),
            ("rou.1", "Liga rumuńska"),
            ("hun.1", "Liga węgierska"),
            ("cro.1", "Liga chorwacka"),
            ("srb.1", "Liga serbska"),
            ("irl.1", "Liga irlandzka"),
            // Ameryki
            ("usa.1", "MLS"),
            ("usa.usl.1", "USL Championship"),
            ("mex.1", "Liga MX"),
            ("bra.1", "Brasileirão"),
            ("bra.2", "Brazylia Serie B"),
            ("arg.1", "Liga argentyńska"),
            ("arg.2", "Primera Nacional (Argentyna)"),
            ("col.1", "Liga kolumbijska"),
            ("chi.1", "Liga chilijska"),
            ("uru.1", "Liga urugwajska"),
            ("per.1", "Liga peruwiańska"),
            ("ecu.1", "Liga ekwadorska"),
            ("par.1", "Liga paragwajska"),
            ("bol.1", "Liga boliwijska"),
            ("ven.1", "Liga wenezuelska"),
            // Azja / Afryka / Oceania
            ("jpn.1", "J-League"),
            ("kor.1", "K-League"),
            ("chn.1", "Chinese Super League"),
            ("aus.1", "A-League"),
            ("sau.1", "Saudi Pro League"),
            ("uae.1", "Liga ZEA"),
            ("qat.1", "Liga katarska"),
            ("idn.1", "Liga indonezyjska"),
            ("tha.1", "Liga tajska"),
            ("ind.1", "Indian Super League"),
            ("egy.1", "Liga egipska"),
            ("rsa.1", "Liga RPA"),
            ("mar.1", "Liga marokańska")
        ],
        "basketball": [
            ("nba", "NBA"),
            ("wnba", "WNBA"),
            ("mens-college-basketball", "NCAA (M)"),
            ("womens-college-basketball", "NCAA (K)"),
            ("nbl", "NBL (Australia)"),
            ("fiba.wc", "MŚ FIBA")
        ],
        "tennis": [
            ("atp", "ATP"),
            ("wta", "WTA")
        ],
        "baseball": [
            ("mlb", "MLB"),
            ("college-baseball", "NCAA Baseball")
        ],
        "hockey": [
            ("nhl", "NHL"),
            ("mens-college-hockey", "NCAA Hockey")
        ],
        "football": [
            ("nfl", "NFL"),
            ("college-football", "NCAA Football")
        ],
        "mma": [
            ("ufc", "UFC"),
            ("pfl", "PFL")
        ]
    ]

    /// Ligi TheSportsDB per sport: (id, nazwa)
    private static let tsdbLeagues: [String: [(String, String)]] = [
        "soccer": [
            ("4422", "Ekstraklasa")
        ]
    ]

    /// Rozgrywki dostępne dla turniejów typerskich.
    struct TyperLeague: Identifiable, Hashable {
        let sportId: String
        let leagueId: String
        let name: String
        var id: String { "\(sportId)/\(leagueId)" }
    }

    static let typerLeagues: [TyperLeague] = [
        TyperLeague(sportId: "soccer", leagueId: "fifa.world", name: "Mundial 2026"),
        TyperLeague(sportId: "soccer", leagueId: "eng.1", name: "Premier League"),
        TyperLeague(sportId: "soccer", leagueId: "esp.1", name: "La Liga"),
        TyperLeague(sportId: "soccer", leagueId: "ger.1", name: "Bundesliga"),
        TyperLeague(sportId: "soccer", leagueId: "ita.1", name: "Serie A"),
        TyperLeague(sportId: "soccer", leagueId: "fra.1", name: "Ligue 1"),
        TyperLeague(sportId: "soccer", leagueId: "4422", name: "Ekstraklasa"),
        TyperLeague(sportId: "soccer", leagueId: "uefa.champions", name: "Liga Mistrzów"),
        TyperLeague(sportId: "soccer", leagueId: "usa.1", name: "MLS"),
        TyperLeague(sportId: "basketball", leagueId: "nba", name: "NBA"),
        TyperLeague(sportId: "hockey", leagueId: "nhl", name: "NHL"),
        TyperLeague(sportId: "baseball", leagueId: "mlb", name: "MLB"),
        TyperLeague(sportId: "football", leagueId: "nfl", name: "NFL")
    ]

    private static let tsdbBase = "https://www.thesportsdb.com/api/v1/json/123"
    private static let espnBase = "https://site.api.espn.com/apis/site/v2/sports"

    // MARK: - Nadchodzące i trwające mecze sportu

    static func upcoming(sportId: String) async -> [Match] {
        var all: [Match] = []

        // Pobieranie w paczkach po 12 lig naraz — szybko, bez zatykania sieci.
        let espn = espnLeagues[sportId] ?? []
        for batch in stride(from: 0, to: espn.count, by: 12) {
            let slice = espn[batch..<min(batch + 12, espn.count)]
            await withTaskGroup(of: [Match].self) { group in
                for (slug, name) in slice {
                    group.addTask {
                        (try? await espnScoreboard(sportId: sportId, league: slug, leagueName: name, daysBack: 1, daysAhead: 21)) ?? []
                    }
                }
                for await matches in group {
                    all.append(contentsOf: matches)
                }
            }
        }

        await withTaskGroup(of: [Match].self) { group in
            for (id, name) in tsdbLeagues[sportId] ?? [] {
                group.addTask {
                    (try? await tsdbUpcoming(leagueId: id, leagueName: name, sportId: sportId)) ?? []
                }
            }
            for await matches in group {
                all.append(contentsOf: matches)
            }
        }

        var seen = Set<String>()
        return all
            .filter { !$0.finished }
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.date < $1.date }
    }

    // MARK: - Wynik meczu (do rozliczania kuponów)

    static func result(matchId: String, around date: Date) async throws -> Match? {
        if matchId.hasPrefix("E|") {
            // "E|soccer/fifa.world|401234567"
            let parts = matchId.split(separator: "|").map(String.init)
            guard parts.count == 3 else { return nil }
            let pathParts = parts[1].split(separator: "/").map(String.init)
            guard pathParts.count == 2 else { return nil }

            // scoreboard z okolicy daty meczu (dzień przed/po — strefy czasowe)
            let matches = try await espnScoreboard(
                sportId: pathParts[0],
                league: pathParts[1],
                leagueName: "",
                daysBack: 2, daysAhead: 2,
                reference: date,
                includeFinished: true
            )
            return matches.first { $0.id == matchId }
        } else {
            // stare kupony z TheSportsDB
            return try await tsdbEvent(id: matchId)
        }
    }

    // MARK: - Wyszukiwarka drużyn (ulubiona drużyna)

    static func searchTeams(query: String) async throws -> [TeamSearchResult] {
        let escaped = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        guard let url = URL(string: "\(tsdbBase)/searchteams.php?t=\(escaped)") else { return [] }
        let (data, _) = try await URLSession.shared.data(from: url)
        let response = try JSONDecoder().decode(TeamsResponse.self, from: data)
        return (response.teams ?? []).compactMap { team in
            guard let name = team.strTeam else { return nil }
            return TeamSearchResult(
                name: name,
                sport: team.strSport ?? "",
                badge: (team.strBadge ?? team.strTeamBadge).flatMap { URL(string: $0) }
            )
        }
    }

    // MARK: - ESPN

    private static func espnScoreboard(
        sportId: String,
        league: String,
        leagueName: String,
        daysBack: Int,
        daysAhead: Int,
        reference: Date = Date(),
        includeFinished: Bool = false
    ) async throws -> [Match] {
        let calendar = Calendar(identifier: .gregorian)
        let from = calendar.date(byAdding: .day, value: -daysBack, to: reference) ?? reference
        let to = calendar.date(byAdding: .day, value: daysAhead, to: reference) ?? reference

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd"

        let urlString = "\(espnBase)/\(sportId)/\(league)/scoreboard?dates=\(formatter.string(from: from))-\(formatter.string(from: to))&limit=300"
        guard let url = URL(string: urlString) else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(ESPNScoreboard.self, from: data)

        let leagueLogo = response.leagues?.first?.logos?.first?.href?.value.flatMap { URL(string: $0) }

        var matches: [Match] = []
        for failable in response.events ?? [] {
            guard let event = failable.value else { continue }

            // tenis: turniej jako "liga", mecze w groupings
            let sectionName: String
            if sportId == "tennis" {
                sectionName = event.name ?? leagueName
            } else {
                sectionName = leagueName.isEmpty ? league : leagueName
            }

            var competitions = event.competitions ?? []
            for grouping in event.groupings ?? [] {
                competitions.append(contentsOf: grouping.competitions ?? [])
            }

            for competition in competitions {
                guard let match = competition.toMatch(
                    sportId: sportId,
                    league: league,
                    leagueName: sectionName,
                    leagueLogo: leagueLogo,
                    fallbackDate: event.date
                ) else { continue }
                if includeFinished || !match.finished {
                    matches.append(match)
                }
            }
        }
        return matches
    }

    // MARK: - TheSportsDB

    private static func tsdbUpcoming(leagueId: String, leagueName: String, sportId: String) async throws -> [Match] {
        let now = Date()
        let year = Calendar.current.component(.year, from: now)
        let month = Calendar.current.component(.month, from: now)
        let crossSeason = month >= 6 ? "\(year)-\(year + 1)" : "\(year - 1)-\(year)"

        var all: [Match] = []
        for season in ["\(year)", crossSeason] {
            let matches = (try? await tsdbEvents(from: "\(tsdbBase)/eventsseason.php?id=\(leagueId)&s=\(season)", sportId: sportId)) ?? []
            all.append(contentsOf: matches)
        }

        var current = all.filter { !$0.finished && $0.date > now.addingTimeInterval(-3 * 3600) }
        if current.isEmpty {
            let fallback = (try? await tsdbEvents(from: "\(tsdbBase)/eventsnextleague.php?id=\(leagueId)", sportId: sportId)) ?? []
            current = fallback.filter { !$0.finished }
        }
        return current.map { match in
            var copy = match
            copy.leagueName = leagueName
            return copy
        }
    }

    private static func tsdbEvent(id: String) async throws -> Match? {
        try await tsdbEvents(from: "\(tsdbBase)/lookupevent.php?id=\(id)", sportId: "soccer").first
    }

    private static func tsdbEvents(from urlString: String, sportId: String) async throws -> [Match] {
        guard let url = URL(string: urlString) else { return [] }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(TSDBEventsResponse.self, from: data)
        return (response.events ?? response.results ?? []).compactMap { $0.toMatch(sportId: sportId) }
    }
}

// MARK: - Pomocnicze typy dekodowania (odporne na różnice formatów ESPN)

/// Wartość, która w JSON bywa stringiem, liczbą albo obiektem (np. {href: ...}).
struct LenientString: Decodable {
    let value: String?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let s = try? container.decode(String.self) { value = s; return }
        if let i = try? container.decode(Int.self) { value = String(i); return }
        if let d = try? container.decode(Double.self) { value = String(d); return }
        if let object = try? container.decode([String: LenientString].self) {
            value = object["href"]?.value ?? object["displayValue"]?.value ?? object["value"]?.value
            return
        }
        value = nil
    }
}

/// Element listy, którego błąd dekodowania nie wywraca całej odpowiedzi.
struct Failable<T: Decodable>: Decodable {
    let value: T?

    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

// MARK: - DTO: ESPN

private struct ESPNScoreboard: Decodable {
    var events: [Failable<ESPNEvent>]?
    var leagues: [ESPNLeague]?
}

private struct ESPNLeague: Decodable {
    var name: String?
    var logos: [ESPNLogo]?
}

private struct ESPNLogo: Decodable {
    var href: LenientString?
}

private struct ESPNEvent: Decodable {
    var id: String?
    var name: String?
    var date: String?
    var competitions: [ESPNCompetition]?
    var groupings: [ESPNGrouping]?
}

private struct ESPNGrouping: Decodable {
    var competitions: [ESPNCompetition]?
}

private struct ESPNCompetition: Decodable {
    var id: String?
    var date: String?
    var competitors: [ESPNCompetitor]?
    var status: ESPNStatus?

    func toMatch(sportId: String, league: String, leagueName: String, leagueLogo: URL?, fallbackDate: String?) -> Match? {
        guard let id else { return nil }
        guard let competitors, competitors.count >= 2 else { return nil }

        // homeAway bywa puste (np. MMA, tenis) — wtedy kolejność z API
        let home = competitors.first { $0.homeAway == "home" } ?? competitors[0]
        let away = competitors.first { $0.homeAway == "away" } ?? competitors[1]
        guard let homeName = home.displayName, let awayName = away.displayName else { return nil }

        guard let parsedDate = Self.parseDate(date ?? fallbackDate) else { return nil }

        let state = status?.type?.state ?? "pre"
        let completed = status?.type?.completed ?? false

        var homeScore = home.score?.value.flatMap { Int($0) ?? Int(Double($0) ?? -1) }.flatMap { $0 >= 0 ? $0 : nil }
        var awayScore = away.score?.value.flatMap { Int($0) ?? Int(Double($0) ?? -1) }.flatMap { $0 >= 0 ? $0 : nil }
        // brak wyniku liczbowego (MMA, tenis) — zwycięzcę kodujemy jako 1:0
        if completed, homeScore == nil || awayScore == nil {
            if home.winner == true { homeScore = 1; awayScore = 0 }
            else if away.winner == true { homeScore = 0; awayScore = 1 }
        }

        return Match(
            id: "E|\(sportId)/\(league)|\(id)",
            sport: sportId,
            leagueId: league,
            leagueName: leagueName,
            home: homeName,
            away: awayName,
            date: parsedDate,
            homeBadge: home.logoURL,
            awayBadge: away.logoURL,
            leagueLogo: leagueLogo,
            homeScore: homeScore,
            awayScore: awayScore,
            finished: completed || state == "post",
            inPlay: state == "in"
        )
    }

    private static func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        for format in ["yyyy-MM-dd'T'HH:mm'Z'", "yyyy-MM-dd'T'HH:mm:ss'Z'"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }
}

private struct ESPNCompetitor: Decodable {
    var homeAway: String?
    var winner: Bool?
    var score: LenientString?
    var team: ESPNTeam?
    var athlete: ESPNAthlete?

    var displayName: String? {
        team?.displayName ?? athlete?.displayName ?? athlete?.fullName
    }

    var logoURL: URL? {
        (team?.logo?.value ?? athlete?.headshot?.value).flatMap { URL(string: $0) }
    }
}

private struct ESPNTeam: Decodable {
    var displayName: String?
    var logo: LenientString?
}

private struct ESPNAthlete: Decodable {
    var displayName: String?
    var fullName: String?
    var headshot: LenientString?
}

private struct ESPNStatus: Decodable {
    var type: ESPNStatusType?
}

private struct ESPNStatusType: Decodable {
    var state: String?      // "pre" | "in" | "post"
    var completed: Bool?
}

// MARK: - DTO: TheSportsDB

private struct TSDBEventsResponse: Decodable {
    var events: [TSDBEventDTO]?
    var results: [TSDBEventDTO]?
}

private struct TeamsResponse: Decodable {
    var teams: [TSDBTeamDTO]?
}

private struct TSDBTeamDTO: Decodable {
    var strTeam: String?
    var strSport: String?
    var strBadge: String?
    var strTeamBadge: String?
}

private struct TSDBEventDTO: Decodable {
    var idEvent: String?
    var idLeague: String?
    var strLeague: String?
    var strHomeTeam: String?
    var strAwayTeam: String?
    var strTimestamp: String?
    var dateEvent: String?
    var strTime: String?
    var intHomeScore: String?
    var intAwayScore: String?
    var strStatus: String?
    var strHomeTeamBadge: String?
    var strAwayTeamBadge: String?

    func toMatch(sportId: String) -> Match? {
        guard let id = idEvent,
              let home = strHomeTeam, !home.isEmpty,
              let away = strAwayTeam, !away.isEmpty,
              let date = parsedDate else { return nil }

        let homeScore = intHomeScore.flatMap { Int($0) }
        let awayScore = intAwayScore.flatMap { Int($0) }
        let status = (strStatus ?? "").lowercased()
        let statusFinished = status.contains("finished") || status == "ft" || status == "aet" || status == "pen"
        let longPast = date < Date().addingTimeInterval(-3 * 3600)
        let finished = homeScore != nil && awayScore != nil && (statusFinished || longPast)

        return Match(
            id: id,
            sport: sportId,
            leagueId: idLeague ?? "",
            leagueName: strLeague ?? "",
            home: home,
            away: away,
            date: date,
            homeBadge: strHomeTeamBadge.flatMap { URL(string: $0) },
            awayBadge: strAwayTeamBadge.flatMap { URL(string: $0) },
            leagueLogo: nil,
            homeScore: homeScore,
            awayScore: awayScore,
            finished: finished,
            inPlay: !finished && date < Date() && date > Date().addingTimeInterval(-3 * 3600)
        )
    }

    private var parsedDate: Date? {
        let formats = ["yyyy-MM-dd'T'HH:mm:ssZZZZZ", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd"]
        let candidates: [String] = [
            strTimestamp,
            [dateEvent, strTime].compactMap { $0 }.joined(separator: " "),
            dateEvent
        ].compactMap { $0 }.filter { !$0.isEmpty }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")

        for candidate in candidates {
            for format in formats {
                formatter.dateFormat = format
                if let date = formatter.date(from: candidate) { return date }
            }
        }
        return nil
    }
}

// MARK: - Dane przykładowe (offline)

enum DemoData {
    static func matches() -> [Match] {
        let now = Date()
        let fixtures: [(String, String, String, Double)] = [
            ("Arsenal", "Liverpool", "Premier League", 3),
            ("Manchester City", "Chelsea", "Premier League", 5),
            ("Real Madryt", "FC Barcelona", "La Liga", 8),
            ("Atletico Madryt", "Sevilla", "La Liga", 22),
            ("Bayern Monachium", "Borussia Dortmund", "Bundesliga", 26),
            ("RB Leipzig", "Bayer Leverkusen", "Bundesliga", 29),
            ("Inter Mediolan", "AC Milan", "Serie A", 31),
            ("Juventus", "Napoli", "Serie A", 47),
            ("PSG", "Olympique Marsylia", "Ligue 1", 50),
            ("Legia Warszawa", "Lech Poznań", "Ekstraklasa", 53),
            ("Raków Częstochowa", "Wisła Kraków", "Ekstraklasa", 71),
            ("Górnik Zabrze", "Pogoń Szczecin", "Ekstraklasa", 75)
        ]
        return fixtures.enumerated().map { index, fixture in
            Match(
                id: "demo-\(index)",
                sport: "soccer",
                leagueId: "demo",
                leagueName: fixture.2,
                home: fixture.0,
                away: fixture.1,
                date: now.addingTimeInterval(fixture.3 * 3600),
                homeBadge: nil,
                awayBadge: nil,
                leagueLogo: nil,
                homeScore: nil,
                awayScore: nil,
                finished: false,
                inPlay: false
            )
        }
    }
}
