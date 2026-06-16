import Foundation

/// Kursy mają charakter wyłącznie zabawowy — są generowane deterministycznie
/// z identyfikatora meczu, więc każdy gracz widzi te same wartości.
enum OddsEngine {

    static func odds(for match: Match) -> Odds {
        let hasDraw = SportsAPI.sport(forId: match.sport)?.hasDraw ?? true

        if match.status == .inPlay {
            return liveOdds(for: match, hasDraw: hasDraw)
        }
        return preMatchOdds(for: match, hasDraw: hasDraw)
    }

    private static func preMatchOdds(for match: Match, hasDraw: Bool) -> Odds {
        var rng = SplitMix64(seed: fnv1a(match.id))
        let homeStrength = 0.8 + rng.nextDouble() * 1.4
        let awayStrength = 0.8 + rng.nextDouble() * 1.4
        let homeAdvantage = 0.30

        let h = homeStrength + homeAdvantage
        let a = awayStrength
        let d = hasDraw ? 0.62 + rng.nextDouble() * 0.25 : 0

        return makeOdds(h: h, d: d, a: a, hasDraw: hasDraw)
    }

    /// Kursy LIVE: bazowe siły drużyn przesunięte o aktualny wynik —
    /// prowadzący ma niższy kurs. Deterministyczne (id + wynik), więc
    /// wszyscy gracze widzą w danym momencie te same kursy.
    private static func liveOdds(for match: Match, hasDraw: Bool) -> Odds {
        var rng = SplitMix64(seed: fnv1a(match.id))
        var h = 0.8 + rng.nextDouble() * 1.4 + 0.30
        var a = 0.8 + rng.nextDouble() * 1.4
        var d = hasDraw ? 0.62 + rng.nextDouble() * 0.25 : 0

        let lead = (match.homeScore ?? 0) - (match.awayScore ?? 0)
        if lead > 0 {
            h += Double(min(lead, 4)) * 0.9
            d *= 0.75
        } else if lead < 0 {
            a += Double(min(-lead, 4)) * 0.9
            d *= 0.75
        } else {
            // remis w trakcie meczu — remis staje się bardziej realny
            d *= 1.35
        }

        return makeOdds(h: h, d: d, a: a, hasDraw: hasDraw)
    }

    /// Dodatkowe rynki (tylko piłka nożna): gole +/- 2,5 i "obie strzelą".
    struct ExtraMarkets {
        var over: Double
        var under: Double
        var bttsYes: Double
        var bttsNo: Double
    }

    static func extraMarkets(for match: Match) -> ExtraMarkets? {
        guard match.sport == "soccer" else { return nil }
        var rng = SplitMix64(seed: fnv1a(match.id + "#extra"))
        let pOver = 0.38 + rng.nextDouble() * 0.28   // 0.38–0.66
        let pBtts = 0.40 + rng.nextDouble() * 0.25   // 0.40–0.65
        let margin = 0.93
        return ExtraMarkets(
            over: round2(clamp(margin / pOver)),
            under: round2(clamp(margin / (1 - pOver))),
            bttsYes: round2(clamp(margin / pBtts)),
            bttsNo: round2(clamp(margin / (1 - pBtts)))
        )
    }

    private static func makeOdds(h: Double, d: Double, a: Double, hasDraw: Bool) -> Odds {
        let total = h + a + d
        let margin = 0.93 // "marża bukmachera" — czysto dekoracyjna

        return Odds(
            home: round2(clamp(margin / (h / total))),
            draw: hasDraw ? round2(clamp(margin / (d / total))) : 0,
            away: round2(clamp(margin / (a / total)))
        )
    }

    private static func clamp(_ v: Double) -> Double {
        min(max(v, 1.02), 19.0)
    }

    private static func round2(_ v: Double) -> Double {
        (v * 100).rounded() / 100
    }

    private static func fnv1a(_ s: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in s.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}

struct SplitMix64 {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func nextDouble() -> Double {
        Double(next() >> 11) * (1.0 / 9007199254740992.0)
    }
}

extension Double {
    var oddsString: String { String(format: "%.2f", self) }
}
