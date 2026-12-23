import SwiftUI

@main
struct ObjectifPrixApp: App {
    @Environment(\.scenePhase) private var phase
    @StateObject private var store = Store.shared
    @StateObject private var legacySync = SyncService.shared
    @StateObject private var cloudSync = SupabaseGoalSync.shared
    @StateObject private var settings = Settings.shared
    @StateObject private var auth = SupabaseAuthService.shared

    init() {
        BackgroundRefresh.register()
        // Au premier lancement, la permission des notifications est demandée pendant le tutoriel.
        Notifier.setup(askPermission: UserDefaults.standard.bool(forKey: "set.onboarded"))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                if settings.tutorialPresented {
                    TutorialView()
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .environmentObject(store)
            .environmentObject(legacySync) // conservé temporairement pour importer les anciens Gist
            .environmentObject(cloudSync)
            .environmentObject(settings)
            .environmentObject(auth)
            .preferredColorScheme(Theme.scheme)
            .environment(\.dynamicTypeSize, settings.typeSize)
            .onAppear {
                if !settings.onboarded { settings.tutorialPresented = true }
            }
        }
        .onChange(of: phase) { newPhase in
            if newPhase == .active {
                Task {
                    await auth.restoreSession()
                    await cloudSync.syncNow()   // récupérer les changements de l'autre appareil
                    await store.refreshDue()    // puis relever les prix
                    await cloudSync.syncNow()
                }
            } else if newPhase == .background {
                BackgroundRefresh.schedule()
            }
        }
    }
}
