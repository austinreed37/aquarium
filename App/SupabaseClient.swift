import Foundation
import Security

struct CloudSession: Codable {
    struct User: Codable { let id: UUID; let email: String }
    let user: User
    let access_token: String
    let refresh_token: String
    let expires_at: TimeInterval
}

struct CloudRequest: Encodable {
    var expected: Int?
    var request: UUID?
    var backup: PrivateBackup?
    var layout: String?
    var previous: Bool?
    var code: String?
    var player: UUID?
    var known: Int?
}

struct CloudReply: Decodable {
    var revision: Int?
    var layoutRevision: Int?
    var updatedAt: String?
    var data: Data?
    var sha256: String?
    var layout: String?
    var friends: [UUID]?
    var code: String?
}

protocol CloudAPI {
    func authenticate(_ email: String, password: String) async throws -> CloudSession
    func refresh(_ session: CloudSession) async throws -> CloudSession
    func call(_ op: String, _ payload: CloudRequest, token: String) async throws -> CloudReply
}

struct SupabaseClient: CloudAPI {
    let base: URL
    let key: String

    static var configured: Self? {
        let info = Bundle.main.infoDictionary
        guard let raw = info?["AquariumSupabaseURL"] as? String, let url = URL(string:raw),
              url.scheme == "https", url.host?.hasSuffix(".supabase.co") == true,
              let key = info?["AquariumPublishableKey"] as? String, key.hasPrefix("sb_publishable_")
        else { return nil }
        return Self(base:url,key:key)
    }

    private static let http = URLSession(configuration:.ephemeral)
    private struct Failure: Decodable { let message: String? }

    private func send<Body: Encodable>(_ path: String, _ body: Body, token: String? = nil) async throws -> Data {
        guard let url = URL(string:path,relativeTo:base) else { throw CloudProblem.unavailable }
        var request = URLRequest(url:url,timeoutInterval:15)
        request.httpMethod = "POST"
        request.setValue(key,forHTTPHeaderField:"apikey")
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if let token { request.setValue("Bearer " + token,forHTTPHeaderField:"Authorization") }
        request.httpBody = try JSONEncoder().encode(body)
        let (data,response) = try await Self.http.data(for:request)
        guard let http = response as? HTTPURLResponse else { throw CloudProblem.unavailable }
        if (200...299).contains(http.statusCode) { return data }
        let error = try? JSONDecoder().decode(Failure.self,from:data)
        switch error?.message {
        case "session_replaced": throw CloudProblem.moved
        case "conflict","request_reused": throw CloudProblem.conflict
        case "invalid_backup","invalid_layout": throw CloudProblem.damaged
        case "invalid_invite": throw CloudProblem.badCode
        case "not_friends","not_found": throw CloudProblem.unavailable
        default:
            if http.statusCode == 401 || (path.contains("/token") && http.statusCode == 400) {
                throw CloudProblem.signIn
            }
            throw CloudProblem.unavailable
        }
    }

    func authenticate(_ email: String, password: String) async throws -> CloudSession {
        let data = try await send("/auth/v1/token?grant_type=password",["email":email,"password":password])
        return try JSONDecoder().decode(CloudSession.self,from:data)
    }

    func refresh(_ session: CloudSession) async throws -> CloudSession {
        let data = try await send("/auth/v1/token?grant_type=refresh_token",["refresh_token":session.refresh_token])
        return try JSONDecoder().decode(CloudSession.self,from:data)
    }

    func call(_ op: String, _ payload: CloudRequest, token: String) async throws -> CloudReply {
        struct RPC: Encodable { let op: String; let payload: CloudRequest }
        let data = try await send("/rest/v1/rpc/aquarium",RPC(op:op,payload:payload),token:token)
        return try JSONDecoder().decode(CloudReply.self,from:data)
    }
}

protocol CloudVault {
    func read() throws -> Data?
    func write(_ data: Data) throws
}

// Tokens must not migrate to another device with a phone backup.
struct DeviceVault: CloudVault {
    let project: String
    private var query: [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:"com.austintopham.aquarium.cloud",
         kSecAttrAccount as String:project]
    }

    func read() throws -> Data? {
        var search = query
        search[kSecReturnData as String] = true
        var value: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary,&value)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = value as? Data else { throw CloudProblem.unavailable }
        return data
    }

    func write(_ data: Data) throws {
        let change: [String:Any] = [kSecValueData as String:data]
        var status = SecItemUpdate(query as CFDictionary,change as CFDictionary)
        if status == errSecItemNotFound {
            var entry = query
            entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            entry[kSecValueData as String] = data
            status = SecItemAdd(entry as CFDictionary,nil)
        }
        guard status == errSecSuccess else { throw CloudProblem.unavailable }
    }
}
