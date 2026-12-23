import Foundation
import Combine

private struct CloudGoalRecord: Codable {
    var user_id: String
    var goal_id: String
    var payload: WireGoal
    var updated_at: String
    var deleted: Bool
}

@MainActor
final class SupabaseGoalSync: ObservableObject {
    static let shared = SupabaseGoalSync()

    @Published private(set) var isSyncing = false
    @Published private(set) var status = ""
    @Published private(set) var isError = false

    private var pending: Task<Void, Never>?
    private var syncAgain = false

    private init() {}

    func scheduleSync(after seconds: Double = 4) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    func syncNow() async {
        let auth = SupabaseAuthService.shared
        await auth.restoreSession()
        guard let session = auth.session else {
            status = "Connecte-toi pour activer la synchronisation."
            isError = false
            return
        }
        if isSyncing {
            syncAgain = true
            return
        }

        let info = Bundle.main.infoDictionary ?? [:]
        let baseURL = (info["SUPABASE_URL"] as? String ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let publicKey = info["SUPABASE_ANON_KEY"] as? String ?? ""
        guard let endpoint = URL(string: baseURL + "/rest/v1/goal_records"),
              !publicKey.isEmpty else {
            status = "Configuration Supabase manquante."
            isError = true
            return
        }

        isSyncing = true
        isError = false
        status = "Synchronisation en cours…"
        defer { isSyncing = false }

        do {
            let userID = session.user.id.uuidString.lowercased()
            var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
            components.queryItems = [
                URLQueryItem(name: "select", value: "user_id,goal_id,payload,updated_at,deleted"),
                URLQueryItem(name: "user_id", value: "eq." + userID),
                URLQueryItem(name: "order", value: "updated_at.asc")
            ]
            var get = URLRequest(url: components.url!, timeoutInterval: 30)
            get.httpMethod = "GET"
            get.setValue(publicKey, forHTTPHeaderField: "apikey")
            get.setValue("Bearer " + session.accessToken, forHTTPHeaderField: "Authorization")
            get.setValue("application/json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: get)
            try Self.check(response, data: data)
            let rows = try JSONDecoder().decode([CloudGoalRecord].self, from: data)
            let remote = rows.compactMap { Goal(wire: $0.payload) }

            let store = Store.shared
            let merged = SyncMerge.merge(local: store.goals, remote: remote)
            if SyncMerge.differs(merged, store.goals) {
                store.applyRemote(merged)
            }

            let remoteByID = Dictionary(remote.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
            let changed = merged.filter { goal in
                guard let remoteGoal = remoteByID[goal.id] else { return true }
                return goal.stamp > remoteGoal.stamp
            }

            if !changed.isEmpty {
                let payload = changed.map { goal in
                    CloudGoalRecord(
                        user_id: userID,
                        goal_id: goal.id.uuidString.lowercased(),
                        payload: goal.wire(),
                        updated_at: Iso.string(goal.stamp),
                        deleted: goal.isDeleted
                    )
                }
                var upsert = URLRequest(
                    url: endpoint.appending(queryItems: [URLQueryItem(name: "on_conflict", value: "user_id,goal_id")]),
                    timeoutInterval: 30
                )
                upsert.httpMethod = "POST"
                upsert.setValue(publicKey, forHTTPHeaderField: "apikey")
                upsert.setValue("Bearer " + session.accessToken, forHTTPHeaderField: "Authorization")
                upsert.setValue("application/json", forHTTPHeaderField: "Content-Type")
                upsert.setValue("resolution=merge-duplicates,return=minimal", forHTTPHeaderField: "Prefer")
                upsert.httpBody = try JSONEncoder().encode(payload)
                let (writeData, writeResponse) = try await URLSession.shared.data(for: upsert)
                try Self.check(writeResponse, data: writeData)
            }

            status = "Synchronisé à " + Fmt.clock(Date())
            isError = false
        } catch {
            status = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            isError = true
        }
        if syncAgain {
            syncAgain = false
            scheduleSync(after: 1)
        }
    }

    /// Fusionne les anciennes données Gist avec le compte Supabase sans modifier ni supprimer le Gist.
    func migrateLegacyData() async {
        status = "Lecture de l'ancienne sauvegarde GitHub…"
        isError = false
        do {
            guard let legacy = try await SyncService.shared.legacyGoalsForMigration() else {
                status = "Aucune ancienne sauvegarde GitHub connectée."
                return
            }
            let store = Store.shared
            let merged = SyncMerge.merge(local: store.goals, remote: legacy)
            if SyncMerge.differs(merged, store.goals) {
                store.applyRemote(merged)
            }
            await syncNow()
        } catch {
            status = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            isError = true
        }
    }

    private static func check(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw FetchError(message: "Réponse Supabase invalide.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(decoding: data, as: UTF8.self)
            throw FetchError(message: "Supabase (\(http.statusCode)) : \(body.prefix(300))")
        }
    }
}
