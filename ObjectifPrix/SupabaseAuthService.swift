import Foundation
import Supabase

/// Authentification Supabase de l'application iOS.
/// Les identifiants sont fournis par la configuration de build, jamais écrits en dur ici.
@MainActor
final class SupabaseAuthService: ObservableObject {
    static let shared = SupabaseAuthService()

    static let redirectURL = URL(string: "objectifprix://auth-callback")!

    @Published private(set) var session: Session?
    @Published private(set) var isBusy = false
    @Published private(set) var errorMessage: String?

    private(set) var client: SupabaseClient?

    var isConfigured: Bool { client != nil }
    var isSignedIn: Bool { session != nil }
    var email: String? { session?.user.email }

    private init() {
        let info = Bundle.main.infoDictionary ?? [:]
        let urlText = info["SUPABASE_URL"] as? String ?? ""
        let publicKey = info["SUPABASE_ANON_KEY"] as? String ?? ""

        guard
            let url = URL(string: urlText),
            url.scheme == "https",
            !url.host.isNilOrEmpty,
            !publicKey.isEmpty,
            !publicKey.contains("$(")
        else {
            return
        }

        client = try? SupabaseClient(
            supabaseURL: url,
            supabaseKey: publicKey,
            configuration: .init(
                auth: .init(redirectTo: Self.redirectURL)
            )
        )
    }

    func restoreSession() async {
        guard let client else { return }
        await client.auth.initialization()
        session = client.auth.currentSession
    }

    func signIn(with provider: Provider) async {
        guard let client else {
            errorMessage = "La connexion n'est pas encore configurée. Il faut d'abord relier l'application à un projet Supabase."
            return
        }

        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        do {
            session = try await client.auth.signInWithOAuth(
                provider,
                options: OAuthOptions(redirectTo: Self.redirectURL)
            )
        } catch is CancellationError {
            // L'utilisateur a simplement fermé la fenêtre de connexion.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        guard let client else { return }
        isBusy = true
        defer { isBusy = false }

        do {
            try await client.auth.signOut()
            session = nil
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension Optional where Wrapped == String {
    var isNilOrEmpty: Bool { self?.isEmpty ?? true }
}
