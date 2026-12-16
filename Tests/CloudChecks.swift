import Foundation

private final class TestVault: CloudVault {
    var bytes: Data?
    func read() throws -> Data? { bytes }
    func write(_ data: Data) throws { bytes = data }
}

// Simulate a committed write with a lost response, then a second phone.
// Database permissions are tested separately in supabase/tests/aquarium.sql.
private final class TestCloud: CloudAPI {
    let user = UUID()
    var active = ""
    var backups: [PrivateBackup] = []
    var layout: String?
    var published = 0
    var offline = false
    var interrupt = false
    var approved = true
    var downloads = 0
    func authenticate(_ email: String, password: String) async throws -> CloudSession {
        CloudSession(user:.init(id:user,email:email),access_token:password,refresh_token:"",expires_at:4e9)
    }
    func refresh(_ session: CloudSession) async throws -> CloudSession { session }
    func call(_ op: String, _ p: CloudRequest, token: String) async throws -> CloudReply {
        if offline { throw URLError(.notConnectedToInternet) }
        if op == "claim" { active = token }
        guard active == token else { throw CloudProblem.moved }
        switch op {
        case "save":
            guard p.expected == backups.count else { throw CloudProblem.conflict }
            backups.append(p.backup!)
            if let room = p.layout { layout = room; published += 1 }
            if interrupt { interrupt = false; throw URLError(.networkConnectionLost) }
        case "load":
            let i = backups.count - (p.previous == true ? 2 : 1)
            return CloudReply(revision:i+1,data:backups[i].data,sha256:backups[i].sha256)
        case "visit":
            guard approved else { throw CloudProblem.unavailable }
            if p.known == published { return CloudReply(revision:published) }
            downloads += 1
            return CloudReply(revision:published,sha256:Data(layout!.utf8).cloudHash,layout:layout)
        default: break
        }
        return CloudReply(revision:backups.count,layoutRevision:published,updatedAt:"2026-12-15T00:00:00Z")
    }
}

@main @MainActor
struct CloudChecks {
    static func main() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:base) }
        func device(_ name: String) -> AquariumStore {
            AquariumStore(files:HomeFiles(primary:base.appendingPathComponent(name)),reloadWidget:false)
        }
        let server = TestCloud(), vault = TestVault()
        let a = device("A")
        let locked = TestVault()
        locked.bytes = Data([255])
        let paused = CloudSync(api:server,vault:locked)
        await paused.signIn(email:"test@example.com",password:"wrong",home:a)
        precondition(paused.vaultUnavailable && server.active.isEmpty && locked.bytes == Data([255]))
        var tank = a.tank
        let side = tank.plan.add(Room(u:8,v:2,side:4))!
        tank.addObject(.nightstand,in:.main)
        tank.addObject(.table,in:.main)
        tank.addObject(.armchair,in:side)
        precondition(tank.attach(.lamp,to:.table,slot:0))
        precondition(tank.attach(.oyster,to:.nightstand,slot:Attachment.drawer))
        tank.facing = [.oyster:true]
        tank.care?.floors[FloorCell(level:0,step:0,u:2,v:2)] = FloorFinish(material:.grass,rgb:0x809090)
        a.arrange(tank)
        var cameras = a.tank.cameras
        cameras[0].room = side
        a.saveCameras(cameras)
        a.learnVisiting(.tv)
        let original = a.tank
        let encoded = try PrivateBackup.make(original)
        let decoded = try encoded.open()
        precondition(original == decoded)
        precondition((try? PrivateBackup(data:encoded.data,sha256:"wrong").open()) == nil)
        let layout = try VisitLayout(original).encoded()
        let text = String(decoding:layout,as:UTF8.self)
        for secret in ["oyster","favorites","residents","swimmer","cameras","moment","appearanceV1"] {
            precondition(!text.contains(secret))
        }
        let visitor = Resident(id:0,name:"Guest")
        let guest = try VisitLayout.open(layout,checksum:layout.cloudHash,visitor:visitor)
        precondition(guest.residents == [visitor] && guest.attachments?[.lamp]?.host == .table)
        precondition(guest.drawerContents(of:.nightstand).isEmpty && guest.plan.rooms.count == 2)
        let hidden = Data(text.replacingOccurrences(of:"\"slot\":0",with:"\"slot\":-1").utf8)
        precondition((try? VisitLayout.open(hidden,checksum:hidden.cloudHash,visitor:visitor)) == nil)
        let first = CloudSync(api:server,vault:vault)
        await first.signIn(email:"test@example.com",password:"one",home:a)
        precondition(server.backups.count == 1 && first.lastBackup != nil)
        server.offline = true
        var edit = a.tank
        edit.place(.armchair,at:TankPoint(0.1,0.67))
        a.arrange(edit)
        precondition(a.saveLook(name:"Bea",look:Appearance()))
        await first.sync(a)
        precondition(first.pending(a) && server.backups.count == 1)
        let reopened = device("A")
        let second = CloudSync(api:server,vault:vault)
        server.offline = false
        server.interrupt = true
        await second.sync(reopened)
        precondition(second.pending(reopened) && server.backups.count == 2)
        reopened.learnVisiting(.nook)
        let retry = CloudSync(api:server,vault:vault)
        await retry.sync(reopened)
        precondition(!retry.pending(reopened) && server.backups.count == 3 && server.published == 2)
        let friend = UUID()
        for _ in 0..<2 {
            await retry.enter(friend,visitor:visitor)
            precondition(retry.visit?.tank.residents == [visitor])
            retry.visit = nil
        }
        server.approved = false
        await retry.enter(friend,visitor:visitor)
        precondition(retry.visit == nil && server.downloads == 1)
        let fresh = device("reinstall")
        let reinstalled = CloudSync(api:server,vault:vault)
        await reinstalled.sync(fresh)
        precondition(reinstalled.needsRestore && server.backups.count == 3)
        let b = device("B")
        let replacement = CloudSync(api:server,vault:TestVault())
        await replacement.signIn(email:"test@example.com",password:"two",home:b)
        precondition(replacement.needsRestore && b.isStarter && server.backups.count == 3)
        await replacement.restore(b,previous:false)
        precondition(!replacement.needsRestore && device("B").tank == reopened.tank)
        reopened.learnVisiting(.bed)
        await retry.sync(reopened)
        precondition(!retry.signedIn && server.backups.count == 3)
        await replacement.restore(b,previous:true)
        precondition(b.tank == a.tank && replacement.pending(b))
        print("Cloud checks passed. Private zlib \(encoded.data.count) B, visible JSON \(layout.count) B.")
    }
}
