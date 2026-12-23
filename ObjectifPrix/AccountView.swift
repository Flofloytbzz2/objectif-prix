import SwiftUI
import Supabase

struct AccountView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var auth: SupabaseAuthService
    @State private var confirmDisconnect = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        if auth.isSignedIn {
                            connectedCard
                        } else {
                            signInCard
                        }
                        informationCard
                    }
                    .padding(16)
                }
            }
            .navigationTitle(L.t("tab.account"))
        }
        .tint(Theme.accent)
        .task { await auth.restoreSession() }
        .confirmationDialog("Se déconnecter du compte ?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Se déconnecter", role: .destructive) {
                Task { await auth.signOut() }
            }
            Button(L.t("common.cancel"), role: .cancel) {}
        } message: {
            Text("Tes objectifs resteront enregistrés sur cet iPhone.")
        }
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("Mon compte")
            Text("Connecte-toi pour retrouver ton compte Objectif Prix sur tes différents appareils.")
                .font(AppFont.f(15)).foregroundStyle(Theme.text)
            providerButton("Continuer avec Google", systemImage: "g.circle.fill", provider: .google)
            providerButton("Continuer avec Apple", systemImage: "apple.logo", provider: .apple)
            providerButton("Continuer avec Discord", systemImage: "gamecontroller.fill", provider: .discord)

            if !auth.isConfigured {
                Text("Configuration nécessaire : le projet Supabase et ses clés doivent être ajoutés à l'application avant de pouvoir se connecter.")
                    .font(AppFont.f(13)).foregroundStyle(Theme.muted)
            }
            if let message = auth.errorMessage {
                Text(message).font(AppFont.f(13)).foregroundStyle(Theme.bad)
            }
        }
        .card()
    }

    private func providerButton(_ title: String, systemImage: String, provider: Provider) -> some View {
        Button {
            Task { await auth.signIn(with: provider) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage).font(AppFont.f(18, .semibold))
                Text(title).font(AppFont.f(15, .semibold))
                Spacer()
                if auth.isBusy { ProgressView().tint(Theme.accent) }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 16).padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.panel2))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(auth.isBusy || !auth.isConfigured)
    }

    private var connectedCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("Mon compte")
            HStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.accent).font(AppFont.f(22))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Connecté").font(AppFont.f(16, .bold)).foregroundStyle(Theme.text)
                    Text(auth.email ?? "Compte connecté").font(AppFont.f(13)).foregroundStyle(Theme.muted)
                }
            }
            Text("\(store.visibleGoals.count) objectif(s) enregistré(s) sur cet iPhone.")
                .font(AppFont.f(14)).foregroundStyle(Theme.muted)
            Text("La connexion au compte est en place. La migration et la synchronisation des objectifs vers le cloud seront ajoutées dans l'étape suivante.")
                .font(AppFont.f(13)).foregroundStyle(Theme.muted)
            Button { confirmDisconnect = true } label: { Text("Se déconnecter") }
                .buttonStyle(PillButtonStyle(fill: Theme.panel2, foreground: Theme.text))
            if let message = auth.errorMessage {
                Text(message).font(AppFont.f(13)).foregroundStyle(Theme.bad)
            }
        }
        .card()
    }

    private var informationCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel("Tes données")
            Text("Tes objectifs restent enregistrés localement sur l'iPhone. La connexion seule ne les envoie pas encore sur Internet.")
                .font(AppFont.f(13)).foregroundStyle(Theme.muted)
            Text("L'ancienne synchronisation GitHub n'est pas supprimée dans cette version de transition.")
                .font(AppFont.f(13)).foregroundStyle(Theme.muted)
        }
        .card()
    }
}
