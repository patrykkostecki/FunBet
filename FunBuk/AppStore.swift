import Foundation
import SwiftUI

/// Stan lokalny: mecze per sport i budowany kupon. Konta, turnieje
/// i postawione kupony żyją w `OnlineStore` (CloudKit).
@MainActor
final class AppStore: ObservableObject {

    @Published var coupon: [Selection] = []
    @Published var selectedSportId: String = "soccer"
    @Published var matchesBySport: [String: [Match]] = [:]
    @Published var loadingSports: Set<String> = []
    @Published var offlineDemo = false
    @Published var toast: String?

    var selectedSport: Sport {
        SportsAPI.sport(forId: selectedSportId) ?? SportsAPI.sports[0]
    }

    var matches: [Match] {
        matchesBySport[selectedSportId] ?? []
    }

    var isLoading: Bool {
        loadingSports.contains(selectedSportId)
    }

    // MARK: - Mecze

    func selectSport(_ sport: Sport) {
        selectedSportId = sport.id
        if matchesBySport[sport.id] == nil {
            Task { await refreshMatches(sportId: sport.id) }
        }
    }

    func refreshMatches(sportId: String? = nil) async {
        let id = sportId ?? selectedSportId
        guard !loadingSports.contains(id) else { return }
        loadingSports.insert(id)
        defer { loadingSports.remove(id) }

        let fetched = await SportsAPI.upcoming(sportId: id)

        if fetched.isEmpty && id == "soccer" && (matchesBySport[id] ?? []).isEmpty {
            // brak internetu — pokaż dane przykładowe
            matchesBySport[id] = DemoData.matches()
            offlineDemo = true
        } else if !fetched.isEmpty {
            matchesBySport[id] = fetched
            offlineDemo = false
        } else {
            matchesBySport[id] = []
        }
    }

    // MARK: - Kupon

    func isSelected(matchId: String, pick: Pick, market: Market = .result) -> Bool {
        coupon.contains { $0.matchId == matchId && $0.pick == pick && $0.marketType == market }
    }

    func toggleSelection(match: Match, pick: Pick, market: Market = .result) {
        guard match.status != .finished else {
            showToast("Ten mecz już się skończył")
            return
        }
        let live = match.status == .inPlay
        let odds = oddsValue(match: match, pick: pick, market: market)

        if let index = coupon.firstIndex(where: { $0.matchId == match.id }) {
            if coupon[index].pick == pick && coupon[index].marketType == market {
                coupon.remove(at: index)
            } else {
                coupon[index].pick = pick
                coupon[index].market = market.rawValue
                coupon[index].odds = odds
                coupon[index].live = live
            }
        } else {
            coupon.append(Selection(
                matchId: match.id,
                home: match.home,
                away: match.away,
                leagueName: match.leagueName,
                matchDate: match.date,
                pick: pick,
                odds: odds,
                won: nil,
                live: live,
                market: market.rawValue
            ))
        }
    }

    private func oddsValue(match: Match, pick: Pick, market: Market) -> Double {
        switch market {
        case .result:
            return OddsEngine.odds(for: match).value(for: pick)
        case .overUnder:
            guard let extra = OddsEngine.extraMarkets(for: match) else { return 1.0 }
            return pick == .home ? extra.over : extra.under
        case .btts:
            guard let extra = OddsEngine.extraMarkets(for: match) else { return 1.0 }
            return pick == .home ? extra.bttsYes : extra.bttsNo
        }
    }

    func removeSelection(_ selection: Selection) {
        coupon.removeAll { $0.matchId == selection.matchId }
    }

    var couponTotalOdds: Double {
        coupon.reduce(1) { $0 * $1.odds }
    }

    func showToast(_ message: String) {
        withAnimation { toast = message }
        Task {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            withAnimation { self.toast = nil }
        }
    }
}
