import Combine
import Foundation

// The latest atomic home file is the queue. Never clear a newer save ID when
// acknowledging an older upload. Persist the in-flight checksum before sending.
@MainActor final class CloudSync: ObservableObject {
    private struct Pending: Codable {
        let save: UUID
        let checksum: String
        let layout: String
    }

    private struct Binding: Codable {
        var session: CloudSession
        var lineage: UUID?
        var confirmed: UUID?
        var revision = 0
        var layout: String?
        var date: String?
        var pending: Pending?
        var needsClaim = true
        var stopped = false
    }

    private let api: CloudAPI?
    private let vault: CloudVault
    private var cache: (player: UUID, revision: Int, data: Data, hash: String)?
    @Published private var binding: Binding?
    @Published private(set) var busy = false
    private(set) var vaultUnavailable = false
    @Published private(set) var message: String?
    @Published private(set) var restoreRevision: Int?
    @Published private(set) var friends: [UUID] = []
    @Published private(set) var invite: String?
    @Published var visit: Visit?

    struct Visit: Identifiable {
        let id = UUID()
        let tank: Tank
    }

    var configured: Bool { api != nil }
    var signedIn: Bool { binding?.stopped == false }
    var email: String? { binding?.session.user.email }
    var lastBackup: Date? { binding?.date.flatMap { ISO8601DateFormatter().date(from:$0) } }
    var revision: Int { restoreRevision ?? binding?.revision ?? 0 }
    var needsRestore: Bool { restoreRevision != nil }
    func pending(_ model: AquariumStore) -> Bool { model.saveID != binding?.confirmed }

    convenience init() {
        var client = SupabaseClient.configured
        #if DEBUG
        if ProcessInfo.processInfo.environment["AquariumTestSave"] != nil { client = nil }
        #endif
        self.init(api:client,vault:DeviceVault(project:client?.base.absoluteString ?? "disabled"))
    }

    init(api: CloudAPI?, vault: CloudVault) {
        self.api = api
        self.vault = vault
        guard api != nil else { return }
        do {
            if let data = try vault.read() {
                binding = try JSONDecoder().decode(Binding.self,from:data)
                if binding?.stopped == true { message = "Sign in again to resume backups on this phone." }
            }
        } catch {
            vaultUnavailable = true
            message = "Couldn’t read this device’s account. Unlock and reopen Aquarium."
        }
    }

    private func store(_ next: Binding) throws {
        try vault.write(JSONEncoder().encode(next))
        binding = next
    }

    private func run(_ action: () async throws -> Void) async {
        guard !busy, !vaultUnavailable, api != nil else { return }
        busy = true
        defer { busy = false }
        message = nil
        do { try await action() }
        catch let error as CloudProblem {
            switch error {
            case .moved, .signIn:
                if !signedIn && error == .signIn {
                    message = "Check your pilot email and password."
                    return
                }
                if var b = binding {
                    b.stopped = true
                    binding = b
                    try? store(b)
                }
                cache = nil
                friends = []
                invite = nil
                message = error == .moved ? "Your account moved to another phone. Local changes are kept here." :
                    "Sign in again to resume backups."
            case .conflict: message = "A newer backup is available. Check again before restoring."
            case .newerVersion: message = "Update Aquarium before opening this save."
            case .damaged: message = "This copy didn’t pass verification. Your aquarium is safe on this phone."
            case .tooLarge: message = "This aquarium exceeds the pilot size limit. Your changes are saved locally."
            case .differentAccount: message = "Use the account already linked to this aquarium."
            case .badCode: message = "Check the code or request a new one."
            case .unavailable: message = "This request couldn’t be completed. Check access and try again."
            }
        } catch is URLError {
            message = "Can’t connect. Backups will retry automatically while you play."
        } catch {
            message = "Couldn’t verify or save the data. Try again."
        }
    }

    func signIn(email: String, password: String, home: AquariumStore) async {
        await run {
            guard let session = try await api?.authenticate(email,password:password) else { return }
            if let binding, binding.session.user.id != session.user.id { throw CloudProblem.differentAccount }
            var next = binding ?? Binding(session:session)
            next.session = session
            next.needsClaim = true
            next.stopped = false
            try store(next)
            try await reconcile(home)
        }
    }

    private func rpc(_ op: String, _ request: CloudRequest = .init()) async throws -> CloudReply {
        guard let api, var b = binding, !b.stopped else { throw CloudProblem.signIn }
        if b.session.expires_at < Date().timeIntervalSince1970 + 60 {
            let session = try await api.refresh(b.session)
            guard session.user.id == b.session.user.id else { throw CloudProblem.signIn }
            b.session = session
            try store(b)
        }
        return try await api.call(op,request,token:b.session.access_token)
    }

    func sync(_ home: AquariumStore) async {
        guard signedIn, !home.recoveryRequired else { return }
        await run { try await reconcile(home) }
    }

    private func status() async throws -> CloudReply {
        let reply = try await rpc(binding?.needsClaim == true ? "claim" : "status")
        guard reply.revision != nil, var b = binding else { throw CloudProblem.damaged }
        if b.needsClaim {
            b.needsClaim = false
            try store(b)
        }
        return reply
    }

    private func reconcile(_ home: AquariumStore) async throws {
        guard !home.recoveryRequired else { return }
        let state = try await status()
        guard let revision = state.revision, var b = binding else { throw CloudProblem.damaged }
        if revision == b.revision + 1, let pending = b.pending {
            // A response may have been lost just before another offline edit.
            let cloud = try await rpc("load",.init(previous:false))
            if cloud.revision == revision, cloud.sha256 == pending.checksum, cloud.data?.cloudHash == pending.checksum {
                b = binding ?? b
                b.confirmed = pending.save
                b.layout = pending.layout
                b.revision = revision
                b.date = state.updatedAt
                b.pending = nil
                try store(b)
            }
        }
        guard revision == b.revision, revision == 0 || b.lineage == home.lineage else {
            guard revision > 0 else { throw CloudProblem.conflict }
            restoreRevision = revision
            return
        }
        restoreRevision = nil
        guard let save = home.saveID, save != b.confirmed else { return }
        let source = home.tank
        let (backup,layout) = try await Task.detached(priority:.utility) {
            try (PrivateBackup.make(source),VisitLayout(source).encoded())
        }.value
        guard home.saveID == save, !Task.isCancelled else { return }
        let hash = layout.cloudHash
        b.lineage = home.lineage
        b.pending = Pending(save:save,checksum:backup.sha256,layout:hash)
        try store(b)
        let upload = CloudRequest(expected:revision,request:UUID(),backup:backup,
                                  layout:hash == b.layout ? nil : String(decoding:layout,as:UTF8.self))
        let result = try await rpc("save",upload)
        guard result.revision == revision + 1 else { throw CloudProblem.conflict }
        b = binding ?? b
        b.confirmed = save
        b.date = result.updatedAt
        b.layout = hash
        b.revision = revision + 1
        b.pending = nil
        try store(b)
    }

    func restore(_ home: AquariumStore, previous: Bool) async {
        await run {
            let initial = home.saveID
            let expected = revision
            let state = try await status()
            guard expected > 0, state.revision == expected else { throw CloudProblem.conflict }
            let reply = try await rpc("load",.init(previous:previous))
            guard let data = reply.data, let hash = reply.sha256,
                  reply.revision == expected - (previous ? 1 : 0) else { throw CloudProblem.conflict }
            let tank = try await Task.detached { try PrivateBackup(data:data,sha256:hash).open() }.value
            guard home.saveID == initial, var b = binding else { throw CloudProblem.conflict }
            try home.restoreHome(tank)
            b.lineage = home.lineage
            b.revision = expected
            b.date = state.updatedAt
            b.pending = nil
            b.confirmed = previous ? nil : home.saveID
            b.layout = previous ? nil : try VisitLayout(tank).encoded().cloudHash
            try store(b)
            restoreRevision = nil
        }
    }

    private func list() async throws {
        friends = try await rpc("friends").friends ?? []
        if let cache, !friends.contains(cache.player) { self.cache = nil }
    }
    func refreshFriends() async { await run { try await list() } }
    func makeInvite() async { await run { invite = try await rpc("invite").code } }
    func accept(_ code: String) async {
        await run {
            _ = try await rpc("accept",.init(code:code))
            try await list()
        }
    }
    func remove(_ friend: UUID) async {
        await run {
            _ = try await rpc("remove",.init(player:friend))
            cache = nil
            try await list()
        }
    }

    func enter(_ friend: UUID, visitor: Resident) async {
        await run {
            let known = cache?.player == friend ? cache?.revision : nil
            let reply = try await rpc("visit",.init(player:friend,known:known ?? -1))
            guard let revision = reply.revision else { throw CloudProblem.damaged }
            let bytes: Data
            let checksum: String
            if let raw = reply.layout, let hash = reply.sha256 {
                bytes = Data(raw.utf8)
                checksum = hash
            } else if let cache, known == revision {
                bytes = cache.data
                checksum = cache.hash
            } else { throw CloudProblem.damaged }
            let tank = try VisitLayout.open(bytes,checksum:checksum,visitor:visitor)
            cache = (friend,revision,bytes,checksum)
            visit = Visit(tank:tank)
        }
    }
}
