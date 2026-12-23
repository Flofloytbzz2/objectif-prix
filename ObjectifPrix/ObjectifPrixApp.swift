import SwiftUI

@main
struct ObjectifPrixApp: App {
    @Environment(\.scenePhase) private var phase
    @StateObject private var store = Store.shared
    @StateObject private var sync = SyncService.shared
    @StateObject private var settings = Settings.shared
    @StateObject private var auth = SupabaseAuthService.shared

    init() {
        BackgroundRefresh.register()
        Notifier.setup(askPermission: UserDefaults.standard.bool(forKey: "set.onboarded"))
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootView()
                if settings.tutorialPresented {
                    TutorialView().transition(.opacity).zIndex(1)
                }
            }
            .environmentObject(store)
            .environmentObject(sync)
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
                    await sync.syncNow()
                    await store.refreshDue()
                }
            } else if newPhase == .background {
                BackgroundRefresh.schedule()
            }
        }
    }
}
