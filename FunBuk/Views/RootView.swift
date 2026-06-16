import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var online: OnlineStore
    @State private var tab: Tab = .matches
    @State private var showHome = true

    enum Tab: Hashable {
        case matches, coupon, bets, tournaments, profile
    }

    /// Wejście z planszy startowej do wybranej zakładki — zamyka planszę.
    private func go(_ destination: Tab) {
        tab = destination
        showHome = false
    }

    var body: some View {
        Group {
            switch online.session {
            case .loading:
                splash
            case .noICloud:
                ICloudGateView(message: "Zaloguj się do iCloud w Ustawieniach telefonu, żeby grać ze znajomymi. Konto tworzy się automatycznie — bez haseł i rejestracji.")
            case .error(let message):
                ICloudGateView(message: message)
            case .needsProfile:
                OnboardingView()
            case .ready:
                mainTabs
            }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .overlay(alignment: .top) {
            if let message = online.toast ?? store.toast {
                ToastView(message: message)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .task {
            await online.bootstrap()
            await store.refreshMatches()
            await online.settleMyBets()
        }
    }

    private var splash: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 16) {
                Text("FunBuk")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.accentGradient)
                ProgressView()
            }
        }
    }

    private var mainTabs: some View {
        TabView(selection: $tab) {
            MatchesView(goToCoupon: { tab = .coupon })
                .tabItem { Label("Mecze", systemImage: "soccerball") }
                .tag(Tab.matches)

            BetSlipView()
                .tabItem { Label("Kupon", systemImage: "ticket.fill") }
                .badge(store.coupon.isEmpty ? 0 : store.coupon.count)
                .tag(Tab.coupon)

            MyBetsView()
                .tabItem { Label("Zakłady", systemImage: "list.bullet.rectangle.fill") }
                .tag(Tab.bets)

            TournamentsView()
                .tabItem { Label("Turnieje", systemImage: "trophy.fill") }
                .tag(Tab.tournaments)

            ProfileView()
                .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                .tag(Tab.profile)
        }
        .fullScreenCover(isPresented: $showHome) {
            HomeView(go: go)
        }
    }
}
