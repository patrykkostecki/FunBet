import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var online: OnlineStore
    @State private var friendCodeInput = ""
    @State private var showTeamPicker = false
    @State private var showLikedPicker = false
    @State private var showAvatarPicker = false
    @AppStorage("prioritizeLikedTeams") private var prioritizeLiked = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(spacing: 14) {
                        headerCard
                        statsCard
                        favoriteTeamCard
                        likedTeamsCard
                        myCodeCard
                        friendsCard

                        Text("FunBuk to gra towarzyska. Monety są wirtualne, nie można ich kupić ani wymienić na pieniądze. Kursy mają charakter zabawowy.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 24)
                }
                .refreshable { await online.refreshAll() }
            }
            .navigationTitle("Profil")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    LogoBadge()
                }
            }
            .sheet(isPresented: $showTeamPicker) {
                TeamSearchSheet(mode: .favorite)
                    .presentationDetents([.large])
                    .presentationBackground(.thinMaterial)
            }
            .sheet(isPresented: $showLikedPicker) {
                TeamSearchSheet(mode: .liked)
                    .presentationDetents([.large])
                    .presentationBackground(.thinMaterial)
            }
            .sheet(isPresented: $showAvatarPicker) {
                AvatarChangeSheet()
                    .presentationDetents([.medium])
                    .presentationBackground(.thinMaterial)
            }
            .task {
                await online.computeStats()
            }
            .refreshable {
                await online.refreshAll()
                await online.computeStats()
            }
        }
    }

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Statystyki")
                .font(.headline)

            if let stats = online.stats {
                // wyróżnione: skuteczność (pierścień) + bilans monet
                HStack(spacing: 12) {
                    WinRateRing(percent: stats.winRatePercent, won: stats.wonBets, lost: stats.lostBets)
                        .frame(maxWidth: .infinity)

                    VStack(spacing: 4) {
                        Text(stats.balance >= 0 ? "+\(stats.balance)" : "\(stats.balance)")
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(stats.balance >= 0 ? Theme.win : Theme.lose)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("bilans monet")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text("\(stats.staked) → \(stats.payout)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .monospacedDigit()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                }

                // przejrzysta lista
                VStack(spacing: 0) {
                    StatRow(icon: "ticket.fill", label: "Postawione kupony", value: "\(stats.bets)")
                    StatDivider()
                    StatRow(icon: "checkmark.circle.fill", label: "Wygrane kupony", value: "\(stats.wonBets)", tint: Theme.win)
                    StatDivider()
                    StatRow(icon: "xmark.circle.fill", label: "Przegrane kupony", value: "\(stats.lostBets)", tint: Theme.lose)
                    StatDivider()
                    StatRow(icon: "hourglass", label: "Kupony w grze", value: "\(stats.openBets)", tint: Theme.coin)
                    StatDivider()
                    StatRow(icon: "trophy.fill", label: "Rozegrane turnieje", value: "\(stats.tournamentsPlayed)")
                    StatDivider()
                    StatRow(icon: "crown.fill", label: "Wygrane turnieje", value: "\(stats.tournamentsWon)", tint: Theme.coin)
                    StatDivider()
                    StatRow(icon: "target", label: "Punkty w typerach", value: "\(stats.typerPoints)")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
            } else {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Liczę statystyki…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var likedTeamsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Lubiane drużyny")
                    .font(.headline)
                Spacer()
                Button {
                    showLikedPicker = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }

            if let teams = online.profile?.likedTeams, !teams.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(teams, id: \.self) { team in
                            HStack(spacing: 6) {
                                Image(systemName: "heart")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(Theme.accent)
                                Text(team)
                                    .font(.footnote.weight(.semibold))
                                Button {
                                    Task { await online.removeLikedTeam(team) }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .glassCapsule()
                        }
                    }
                }

                Toggle(isOn: $prioritizeLiked) {
                    Text("Pokazuj ich mecze priorytetowo")
                        .font(.footnote.weight(.semibold))
                }
                .tint(Theme.accent)
            } else {
                Text("Dodaj drużyny, które lubisz — ich mecze możesz wyświetlać na górze listy.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var favoriteTeamCard: some View {
        HStack(spacing: 12) {
            if let badge = online.profile?.favoriteTeamBadge.flatMap({ URL(string: $0) }) {
                AsyncImage(url: badge) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Image(systemName: "heart.fill").foregroundStyle(Theme.accent)
                }
                .frame(width: 38, height: 38)
            } else {
                Image(systemName: "heart.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 38, height: 38)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Ulubiona drużyna")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(online.profile?.favoriteTeam ?? "Nie wybrano")
                    .font(.subheadline.weight(.bold))
            }

            Spacer()

            Button {
                showTeamPicker = true
            } label: {
                Text(online.profile?.favoriteTeam == nil ? "Wybierz" : "Zmień")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glassCapsule()
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .glassCard()
    }

    private var headerCard: some View {
        VStack(spacing: 12) {
            Button {
                showAvatarPicker = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(symbol: online.profile?.avatar ?? "person.fill", size: 88)
                    Image(systemName: "pencil.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white, Theme.accent)
                }
            }
            .buttonStyle(.plain)

            Text(online.profile?.name ?? "—")
                .font(.title2.weight(.bold))

            Text("Konto powiązane z Twoim iCloud")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard()
    }

    private var myCodeCard: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Twój kod znajomego")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(online.profile?.friendCode ?? "——————")
                        .font(.title2.weight(.black))
                        .monospaced()
                        .foregroundStyle(Theme.coin)
                }
                Spacer()
                ShareLink(item: "Dodaj mnie w FunBuk! Mój kod znajomego: \(online.profile?.friendCode ?? ""). Typujemy prawdziwe mecze za wirtualne monety — sama zabawa, zero kasy.") {
                    HStack(spacing: 6) {
                        Image(systemName: "paperplane.fill")
                        Text("Udostępnij")
                            .font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.accentGradient))
                }
            }

            Text("Znajomi dodają Cię, wpisując ten kod poniżej u siebie.")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .glassCard()
    }

    private var friendsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Znajomi")
                .font(.headline)

            HStack(spacing: 8) {
                TextField("Kod znajomego", text: $friendCodeInput)
                    .font(.subheadline.weight(.bold))
                    .monospaced()
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .glassCard(corner: 12)
                    .onChange(of: friendCodeInput) { _, newValue in
                        friendCodeInput = String(newValue.uppercased().prefix(6))
                    }

                Button {
                    let code = friendCodeInput
                    friendCodeInput = ""
                    Task { await online.addFriend(code: code) }
                } label: {
                    Image(systemName: "person.badge.plus")
                        .font(.body.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(10)
                        .background(Circle().fill(Theme.accentGradient))
                }
                .buttonStyle(.plain)
                .disabled(friendCodeInput.count != 6 || online.busy)
            }

            if online.friends.isEmpty {
                Text("Nie masz jeszcze znajomych — wymieńcie się kodami!")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                friendsList
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    @ViewBuilder
    private var friendsList: some View {
        Group {
                ForEach(online.friends) { friend in
                    HStack(spacing: 12) {
                        AvatarView(symbol: friend.avatar, size: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(friend.name)
                                .font(.subheadline.weight(.semibold))
                            Text("kod \(friend.friendCode)")
                                .font(.caption2)
                                .monospaced()
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 2)

                    if friend.id != online.friends.last?.id {
                        Divider()
                    }
                }
        }
    }
}

/// Pierścień skuteczności z podziałem wygrane/przegrane.
struct WinRateRing: View {
    let percent: Int?
    let won: Int
    let lost: Int

    private var fraction: Double {
        guard let percent else { return 0 }
        return Double(percent) / 100
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        AngularGradient(colors: [Theme.win, Theme.coin, Theme.win], center: .center),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(percent != nil ? "\(percent!)%" : "—")
                        .font(.system(size: 22, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("skuteczność")
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 92, height: 92)

            HStack(spacing: 8) {
                Label("\(won)", systemImage: "checkmark")
                    .foregroundStyle(Theme.win)
                Label("\(lost)", systemImage: "xmark")
                    .foregroundStyle(Theme.lose)
            }
            .font(.caption2.weight(.bold))
            .labelStyle(.titleAndIcon)
        }
        .padding(.vertical, 10)
    }
}

/// Wiersz statystyki: ikona + opis + wartość.
struct StatRow: View {
    let icon: String
    let label: String
    let value: String
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: icon)
                .font(.footnote)
                .foregroundStyle(tint)
                .frame(width: 20)
            Text(label)
                .font(.subheadline)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
        }
        .padding(.vertical, 9)
    }
}

struct StatDivider: View {
    var body: some View {
        Divider().overlay(Color.white.opacity(0.05))
    }
}

/// Zmiana awatara po utworzeniu konta.
struct AvatarChangeSheet: View {
    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    @State private var avatar = "flame.fill"

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                AvatarView(symbol: avatar, size: 76)

                AvatarPicker(selection: $avatar)

                GradientButton(
                    title: online.busy ? "Zapisuję…" : "Zapisz awatara",
                    disabled: online.busy
                ) {
                    Task {
                        await online.setAvatar(avatar)
                        dismiss()
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Twój awatar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Anuluj") { dismiss() }
                }
            }
            .onAppear {
                avatar = online.profile?.avatar ?? "flame.fill"
            }
        }
    }
}

/// Wyszukiwarka drużyn — ulubiona (jedna) albo lubiane (lista).
struct TeamSearchSheet: View {
    enum Mode { case favorite, liked }

    @EnvironmentObject var online: OnlineStore
    @Environment(\.dismiss) private var dismiss
    let mode: Mode
    @State private var query = ""
    @State private var results: [TeamSearchResult] = []
    @State private var searching = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    TextField("np. Legia, Barcelona, Lakers…", text: $query)
                        .font(.subheadline.weight(.semibold))
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { search() }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .glassCard(corner: 12)

                    Button(action: search) {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(10)
                            .background(Circle().fill(Theme.accentGradient))
                    }
                    .buttonStyle(.plain)
                    .disabled(query.trimmingCharacters(in: .whitespaces).count < 3)
                }

                if searching {
                    ProgressView().padding(.top, 30)
                } else if results.isEmpty {
                    Text("Wpisz nazwę drużyny i wyszukaj.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 30)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(results) { team in
                                Button {
                                    Task {
                                        if mode == .favorite {
                                            await online.setFavoriteTeam(team)
                                        } else {
                                            await online.addLikedTeam(team)
                                        }
                                        dismiss()
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        AsyncImage(url: team.badge) { image in
                                            image.resizable().scaledToFit()
                                        } placeholder: {
                                            Image(systemName: "shield.lefthalf.filled")
                                                .foregroundStyle(.secondary)
                                        }
                                        .frame(width: 34, height: 34)

                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(team.name)
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(.primary)
                                            Text(team.sport)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(12)
                                    .glassCard(corner: 16)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)

                if mode == .favorite && online.profile?.favoriteTeam != nil {
                    Button {
                        Task {
                            await online.setFavoriteTeam(nil)
                            dismiss()
                        }
                    } label: {
                        Text("Usuń ulubioną drużynę")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.lose)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
            .navigationTitle(mode == .favorite ? "Ulubiona drużyna" : "Dodaj lubianą drużynę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Anuluj") { dismiss() }
                }
            }
        }
    }

    private func search() {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 3 else { return }
        searching = true
        Task {
            results = (try? await SportsAPI.searchTeams(query: trimmed)) ?? []
            searching = false
        }
    }
}
