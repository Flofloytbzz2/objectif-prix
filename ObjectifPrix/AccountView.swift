import SwiftUI
import Supabase

struct AccountView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var auth: SupabaseAuthService
    @EnvironmentObject var cloudSync: SupabaseGoalSync
    @EnvironmentObject var legacySync: SyncService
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
            Text("Tes objectifs resteront enregistrés sur cet appareil.")
        }
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionLabel("Mon compte")
            Text("Connecte-toi pour retrouver tes objectifs sur iPhone et Linux avec le même compte.")
                .font(AppFont.f(15))
                .foregroundStyle(Theme.text)
            providerButton("Continuer avec Google", systemImage: "g.circle.fill", provider: .google)
            providerButton("Continuer avec Discord", systemImage: "gamecontroller.fill", provider: .discord)

            if !auth.isConfigured {
                Text("La configuration Supabase de l'application est incomplète.")
                    .font(AppFont.f(13))
                    .foregroundStyle(Theme.muted)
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
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Theme.accent)
                    .font(AppFont.f(22))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Connecté")
                        .font(AppFont.f(16, .bold))
                        .foregroundStyle(Theme.text)
                    Text(auth.email ?? "Compte ObjectifPrix")
                        .font(AppFont.f(13))
                        .foregroundStyle(Theme.muted)
                }
            }
            Text("\(store.visibleGoals.count) objectif(s) enregistré(s) sur cet iPhone.")
                .font(AppFont.f(14))
                .foregroundStyle(Theme.muted)

            HStack(spacing: 8) {
                if cloudSync.isSyncing { ProgressView().tint(Theme.accent) }
                Text(cloudSync.status.isEmpty ? "Synchronisation prête" : cloudSync.status)
                    .font(AppFont.f(13, .semibold))
                    .foregroundStyle(cloudSync.isError ? Theme.bad : Theme.accent)
            }

            Button {
                Task { await cloudSync.syncNow() }
            } label: {
                Label("Synchroniser maintenant", systemImage: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(PillButtonStyle(fill: Theme.accent, foreground: Theme.onAccent))
            .disabled(cloudSync.isSyncing)

            if legacySync.connected {
                Button {
                    Task { await cloudSync.migrateLegacyData() }
                } label: {
                    Label("Importer mes anciennes données GitHub", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(PillButtonStyle(fill: Theme.panel2, foreground: Theme.text))
                .disabled(cloudSync.isSyncing)
                Text("L'importation copie les anciens objectifs vers Supabase sans supprimer ton ancienne sauvegarde GitHub.")
                    .font(AppFont.f(12))
                    .foregroundStyle(Theme.muted)
            }

            Button { confirmDisconnect = true } label: {
                Text("Se déconnecter")
            }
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
            Text("Tes objectifs sont enregistrés sur cet appareil et synchronisés dans ton espace Supabase lorsque tu es connecté.")
                .font(AppFont.f(13))
                .foregroundStyle(Theme.muted)
            Text("La connexion est disponible avec Google et Discord. Pour le premier test, utilise le même fournisseur sur iPhone et Linux. Apple n'est pas proposé.")
                .font(AppFont.f(13))
                .foregroundStyle(Theme.muted)
        }
        .card()
    }
}
