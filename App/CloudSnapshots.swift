import Foundation
import CryptoKit
import zlib

enum CloudProblem: Error, Equatable {
    case damaged, newerVersion, tooLarge, moved, conflict, signIn, unavailable, badCode, differentAccount
}

extension Data {
    var cloudHash: String { SHA256.hash(data:self).map { String(format:"%02x",$0) }.joined() }
}

// Only decode bounded, checksummed files. The zlib wrapper also checks the
// expanded bytes. A visitor never gets this type or a private backup URL.
struct PrivateBackup: Codable {
    let data: Data
    let sha256: String

    private struct File: Codable {
        let format: Int
        let tank: Tank
    }

    static func make(_ tank: Tank) throws -> Self {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let raw = try encoder.encode(File(format:1,tank:tank))
        guard raw.count <= 8*1024*1024 else { throw CloudProblem.tooLarge }
        var size = compressBound(UInt(raw.count))
        var packed = Data(count:Int(size))
        let result = packed.withUnsafeMutableBytes { out in
            raw.withUnsafeBytes { input in
                compress2(out.bindMemory(to:Bytef.self).baseAddress,&size,
                          input.bindMemory(to:Bytef.self).baseAddress,UInt(raw.count),6)
            }
        }
        guard result == Z_OK, size <= 1_048_576 else { throw CloudProblem.tooLarge }
        packed.count = Int(size)
        let backup = Self(data:packed,sha256:packed.cloudHash)
        _ = try backup.open()
        return backup
    }

    func open() throws -> Tank {
        guard (1...1_048_576).contains(data.count), data.cloudHash == sha256 else { throw CloudProblem.damaged }
        var size: UInt = 8*1024*1024
        var raw = Data(count:Int(size))
        let result = raw.withUnsafeMutableBytes { out in
            data.withUnsafeBytes { input in
                uncompress(out.bindMemory(to:Bytef.self).baseAddress,&size,
                           input.bindMemory(to:Bytef.self).baseAddress,UInt(data.count))
            }
        }
        guard result == Z_OK else { throw CloudProblem.damaged }
        raw.count = Int(size)
        try checkVersion(raw)
        let tank = try JSONDecoder().decode(File.self,from:raw).tank
        guard tank.residents.map(\.id) == [0], tank.cameras.count == 2,
              tank.cameras.allSatisfy({ $0.room == nil || tank.plan.rooms.contains($0.room!) }),
              tank.swimmerSite.map(tank.plan.rooms.contains) ?? true,
              (0...Int.max/2).contains(tank.residents[0].interactions),
              (0...tank.residents[0].interactions).contains(tank.residents[0].lastChoice)
        else { throw CloudProblem.damaged }
        try validateRoom(tank)
        return tank
    }
}

private func checkVersion(_ raw: Data) throws {
    struct Header: Decodable { let format: Int; let art: Int? }
    let header = try JSONDecoder().decode(Header.self,from:raw)
    guard header.format == 1, header.art == nil || header.art == 1 else { throw CloudProblem.newerVersion }
}

private func validateRoom(_ tank: Tank) throws {
    guard tank.plan.sections.count <= 512, tank.plan.isValid,
          Decoration.starters.allSatisfy({tank.positions[$0] != nil}),
          tank.positions.values.allSatisfy({ abs($0.x) <= 2 && abs($0.depth) <= 3 && (0...2).contains($0.height) })
    else { throw CloudProblem.damaged }
    for (kind,link) in tank.attachments ?? [:] {
        guard tank.attachments?[link.host] == nil,
              (link.slot == Attachment.drawer) == (tank.positions[kind] == nil),
              tank.canAttach(kind,to:link.host,slot:link.slot) else { throw CloudProblem.damaged }
        if link.slot != Attachment.drawer {
            let expected = tank.displayPoint(on:link.host,slot:link.slot)
            let actual = tank.point(kind)
            guard tank.plan.home(kind) == tank.plan.home(link.host),
                  abs(expected.x-actual.x)+abs(expected.depth-actual.depth)+abs(expected.height-actual.height) < 1e-7
            else { throw CloudProblem.damaged }
        }
    }
}

// Explicit projection, never a Tank with a list of private fields removed.
// Slot and host describe visible tabletop items only.
struct VisitLayout: Codable {
    struct Item: Codable {
        let kind: Decoration
        let point: TankPoint
        let site: Site
        let flipped: Bool
        let host: Decoration?
        let slot: Int?
    }
    let format, art: Int
    let seed: UInt32
    let plan: Habitat
    let care: SurfaceCare?
    let glass: GlassOpacity
    let items: [Item]
    let layers: ObjectLayers?

    init(_ tank: Tank) {
        format = 1
        art = 1
        seed = tank.scenery
        var geometry = tank.plan
        geometry.homes = [:]
        plan = geometry
        care = tank.care
        glass = tank.glass
        let visible = tank.placed.filter { tank.attachments?[$0]?.slot != Attachment.drawer }
        items = visible.map { kind in
            let link = tank.attachments?[kind]
            return Item(kind:kind,point:tank.point(kind),site:tank.plan.home(kind),flipped:tank.flipped(kind),
                        host:link?.host,slot:link?.slot)
        }
        layers = tank.layers.map { ObjectLayers(back:$0.back.filter(visible.contains),front:$0.front.filter(visible.contains)) }
    }

    // Codable emits non-string dictionaries as alternating key/value arrays.
    // Sort those pairs and the floor set so relaunching or learning a new
    // preference doesn't republish an identical room.
    func encoded() throws -> Data {
        var doc = try JSONSerialization.jsonObject(with:JSONEncoder().encode(self)) as! [String:Any]
        for group in ["plan","care"] {
            guard var fields = doc[group] as? [String:Any] else { continue }
            for (key,value) in fields {
                guard let array = value as? [Any] else { continue }
                let width = group == "plan" && key == "floors" ? 1 : 2
                let pairs = try stride(from:0,to:array.count,by:width).map { i in
                    (try JSONSerialization.data(withJSONObject:array[i],options:.sortedKeys), i)
                }
                fields[key] = pairs.sorted { $0.0.lexicographicallyPrecedes($1.0) }
                    .flatMap { array[$0.1..<($0.1+width)] }
            }
            doc[group] = fields
        }
        let data = try JSONSerialization.data(withJSONObject:doc,options:[.sortedKeys,.withoutEscapingSlashes])
        guard data.count <= 1_048_576 else { throw CloudProblem.tooLarge }
        return data
    }

    static func open(_ raw: Data, checksum: String, visitor: Resident) throws -> Tank {
        guard raw.count <= 1_048_576, raw.cloudHash == checksum else { throw CloudProblem.damaged }
        try checkVersion(raw)
        let file = try JSONDecoder().decode(Self.self,from:raw)
        let visible = Set(file.items.map(\.kind))
        guard file.plan.homes.isEmpty, visible.count == file.items.count,
              (file.layers?.front ?? []).allSatisfy(visible.contains),
              (file.layers?.back ?? []).allSatisfy(visible.contains) else { throw CloudProblem.damaged }
        var tank = Tank()
        tank.residents = [visitor]
        tank.positions = [:]
        tank.reefSeed = file.seed
        tank.plan = file.plan
        tank.glass = file.glass
        tank.layers = file.layers
        tank.care = file.care
        tank.facing = [:]
        for item in file.items {
            guard file.plan.sections[item.site] != nil, (item.host == nil) == (item.slot == nil) else {
                throw CloudProblem.damaged
            }
            tank.positions[item.kind] = item.point
            tank.plan.homes[item.kind] = item.site
            tank.facing?[item.kind] = item.flipped
            if let host = item.host, let slot = item.slot {
                if tank.attachments == nil { tank.attachments = [:] }
                tank.attachments?[item.kind] = Attachment(host:host,slot:slot)
            }
        }
        try validateRoom(tank)
        return tank
    }
}
