import Foundation

enum Decoration: String, Codable, CaseIterable, Identifiable {
    case seaweed, rock, fountain
    case oyster, mirror, bed, camera, bubbler, ladder, duck, lamp, plant
    case desk, carpet, bookshelf, beanbag, couch

    static let starters: [Self] = [.seaweed, .rock, .fountain]
    var id: Self { self }
    var title: String {
        switch self {
        case .seaweed: "Seaweed"
        case .rock: "Rock"
        case .fountain: "Bubble Fountain"
        case .oyster: "Pearl Oyster"
        case .mirror: "Tide Mirror"
        case .bed: "Shell Bed"
        case .camera: "Flash Clam"
        case .bubbler: "Bubbler"
        case .ladder: "Ladder"
        case .duck: "Rubber Duck"
        case .lamp: "Pearl Lamp"
        case .plant: "Potted Kelp"
        case .desk: "Writing Desk"
        case .carpet: "Carpet"
        case .bookshelf: "Bookshelf"
        case .beanbag: "Beanbag"
        case .couch: "Couch"
        }
    }
    var activity: String {
        switch self {
        case .seaweed: "Hide and seek"
        case .rock: "Catnap"
        case .fountain: "Bubble chase"
        case .oyster: "Pearl harvest"
        case .mirror: "Last look"
        case .bed: "Sweet dreams"
        case .camera: "One shot"
        case .bubbler: "Bubble beat"
        case .ladder: "Top rung"
        case .duck: "Duck parade"
        case .lamp: "Night light"
        case .plant: "Tiny tenant"
        case .desk: "Doodle"
        case .carpet: "Tiptoe"
        case .bookshelf: "Story time"
        case .beanbag: "Spring back"
        case .couch: "Scoot over"
        }
    }
}

/// Both diagonals are measured in horizontal pixels on a 64 × 64 canvas.
/// The foot of each prop is at (32,46). Reflection swaps the floor axes.
extension Decoration {
    var footprint: (u: Double,v: Double) {
        switch self {
        case .bed: (24,36)
        case .desk: (36,20)
        case .bookshelf: (40,12)
        case .couch: (40,20)
        case .carpet: (36,24)
        case .beanbag: (24,24)
        case .ladder: (24,8)
        case .mirror: (24,8)
        case .duck: (6,8)
        case .lamp: (8,8)
        case .plant: (8,8)
        case .camera: (14,12)
        case .bubbler: (20,10)
        case .oyster: (13,13)
        case .seaweed: (25,20)
        case .fountain: (21,21)
        case .rock: (31,23)
        }
    }

    /// Visible pixels inside the small props' transparent cells. Used for
    /// picking and tray icons only. World drawing keeps the full 64 × 64 cell.
    var accessoryBounds: CGRect? {
        switch self {
        case .duck: CGRect(x:24,y:34,width:16,height:14)
        case .lamp: CGRect(x:24,y:21,width:17,height:30)
        case .plant: CGRect(x:18,y:20,width:31,height:31)
        case .camera: CGRect(x:20,y:21,width:25,height:32)
        case .bubbler: CGRect(x:17,y:20,width:31,height:35)
        case .oyster: CGRect(x:20,y:28,width:25,height:25)
        default: nil
        }
    }

    func place(_ p: TankPoint, flipped: Bool, room: Room = .starter, snap: Bool = true) -> TankPoint {
        let spec = footprint
        func axis(_ value: Double,_ width: Double) -> Double {
            let margin = min(TankPoint.halfSpan/2, (width/2+1)*Room.pixel/room.scale)
            let far = TankPoint.halfSpan-margin
            if value <= margin + (snap ? 0.034 : 0) { return margin }
            if value >= far - (snap ? 0.034 : 0) { return far }
            return value
        }
        let u = axis((p.depth+p.x)/2, flipped ? spec.v : spec.u)
        let v = axis((p.depth-p.x)/2, flipped ? spec.u : spec.v)
        return TankPoint(u-v,u+v,min(0.76,max(0,p.height)))
    }
    func order(_ p:TankPoint) -> Double {
        self == .carpet && p.height == 0 ? -0.1 : p.depth
    }
}

struct Resident: Identifiable, Codable, Equatable {
    let id: Int
    var name: String
    var playful = 0.5
    var curious = 0.5
    var interactions = 0
    var lastChoice = 0
    // Saves from before the dressing room have no appearance key.
    var appearanceV1: Appearance?
    var look: Appearance { appearanceV1 ?? Appearance() }

    mutating func respond(to kind: Decoration, decision: Bool = false) {
        let amount = decision ? 0.20 : 0.045
        switch kind {
        case .rock: playful -= amount
        case .seaweed: curious -= amount
        case .fountain, .bubbler, .duck, .ladder, .beanbag: playful += amount; curious += amount / 3
        case .bed, .couch, .carpet: playful -= amount
        default: curious += amount
        }
        playful = min(1, max(0, playful))
        curious = min(1, max(0, curious))
        if decision { lastChoice = interactions } else { interactions += 1 }
    }
}

/// The square floor runs from its back corner (0, 0) to (0, 2 * halfSpan).
/// Height is a fraction of the water column. Keep the original save coordinates.
struct TankPoint: Codable, Equatable {
    static let halfSpan = 0.74
    var x: Double
    var depth: Double
    var height: Double
    init(_ x: Double, _ depth: Double, _ height: Double = 0) {
        self.x = x; self.depth = depth; self.height = height
    }
    static let home = TankPoint(-0.02, 0.64, 0.48)

    func inside(maxHeight: Double = 0.76) -> Self {
        let extent = Self.halfSpan - 0.14
        let u = min(extent, max(-extent, x))
        let free = extent - abs(u)
        let d = min(Self.halfSpan + free, max(Self.halfSpan - free, depth))
        return Self(u, d, min(maxHeight, max(0, height)))
    }

    // The independent through-glass widget can still look from either side.
    func rotated(_ angle: Double) -> Self {
        Self(x*cos(angle) - depth*sin(angle), x*sin(angle) + depth*cos(angle), height)
    }
}

/// Offset measured in fractions of the viewport. At fit and below the tank stays centered.
struct TankViewport: Equatable {
    static let range = 0.7...3.0
    private(set) var zoom = 1.0
    private(set) var x = 0.0
    private(set) var y = 0.0

    mutating func resize(to value: Double, around anchor: CGPoint = CGPoint(x: 0.5, y: 0.5)) {
        let next = min(Self.range.upperBound, max(Self.range.lowerBound, value))
        let ratio = next / zoom
        zoom = next
        x = (x - anchor.x + 0.5) * ratio + anchor.x - 0.5
        y = (y - anchor.y + 0.5) * ratio + anchor.y - 0.5
        constrain()
    }

    mutating func pan(by delta: CGSize, in size: CGSize) {
        x += delta.width / max(1, size.width)
        y += delta.height / max(1, size.height)
        constrain()
    }

    private mutating func constrain() {
        let limit = max(0, (zoom - 1) / 2)
        x = min(limit, max(-limit, x))
        y = min(limit, max(-limit, y))
    }
}

extension Room {
    static let pixelsPerStep = 12.0
    static let pixel = unit / pixelsPerStep
}

/// Fixed 2:1 isometric projection with one pixel scale across all rooms.
struct TankLens {
    var pixel: Double { column / GlassFootprint.height * Room.pixel }
    var gridSteps: Int { Int((radius * TankPoint.halfSpan / (Room.pixelsPerStep * pixel)).rounded()) }
    let size: CGSize
    let radius: Double
    let rise: Double
    let column: Double
    let corner: CGPoint

    init(_ size: CGSize, viewport: TankViewport = TankViewport()) {
        self = HabitatLens(size,plan:Habitat(),viewport:viewport).lens(.main)
    }

    init(_ size: CGSize, center: CGPoint, radius r: Double, unit: Double) {
        self.size = size
        radius = r
        rise = r * 0.5
        column = unit * GlassFootprint.height
        corner = CGPoint(x:center.x, y:center.y + column * 0.5 - rise * TankPoint.halfSpan)
    }

    func project(_ p: TankPoint) -> CGPoint {
        CGPoint(x: corner.x + p.x*radius, y: corner.y + p.depth*rise - column*p.height)
    }
    func onPlane(_ pt: CGPoint, height: Double, clamp: Bool = true) -> TankPoint {
        let x = (pt.x-corner.x)/radius
        let d = (pt.y-corner.y+height*column)/rise
        let point = TankPoint(x,d,height)
        return clamp ? point.inside() : point
    }
    func order(_ p: TankPoint) -> Double { p.depth }
    func propSize(_ kind: Decoration) -> Double { 64 * pixel }
    func swimmerSize(_ p: TankPoint) -> Double { 40 * pixel }
    func center(_ p: TankPoint, _ kind: Decoration) -> CGPoint {
        let a = snapped(project(p))
        return CGPoint(x:a.x, y:a.y - pixel*14)
    }
    func snapped(_ pt: CGPoint) -> CGPoint {
        CGPoint(x:corner.x + ((pt.x-corner.x)/pixel).rounded()*pixel,
                y:corner.y + ((pt.y-corner.y)/pixel).rounded()*pixel)
    }
    func swimTarget(_ point: CGPoint) -> TankPoint {
        let x = (point.x-corner.x)/radius
        let d = TankPoint.halfSpan
        let h = (corner.y + d*rise - point.y)/column
        return TankPoint(x,d,h).inside(maxHeight:0.85)
    }
}

struct Camera: Codable, Equatable {
    var room: Site?
    var angle = 0.0
    var zoom = 1.0
    var focus = TankPoint(0,0.6,0.37)
    var highlights = true
    var miniature = false
}

struct Moment: Codable, Equatable {
    var kind: Decoration
    var started: Date
    var until: Date { started.addingTimeInterval(15*60) }
    var caption: String { kind.activity }
}

struct Tank: Codable, Equatable {
    static let group = "group.com.austintopham.aquarium"
    // Missing keys preserve the original open cutaway in older saves.
    var frontGlass: Bool?
    var showsFrontGlass: Bool { frontGlass ?? false }
    var reefSeed: UInt32?
    var scenery: UInt32 { reefSeed ?? 0x5EA }
    var residents = [Resident(id:0, name:"Pip")]
    var positions: [Decoration:TankPoint] = [
        .seaweed: TankPoint(-0.39,0.61), .rock: TankPoint(0.015,0.835), .fountain: TankPoint(0.355,0.55)
    ]
    var facing: [Decoration:Bool]?
    func flipped(_ kind: Decoration) -> Bool { facing?[kind] ?? (point(kind).x < 0) }

    private func room(for kind: Decoration) -> Room {
        plan.sections[plan.home(kind)] ?? .starter
    }

    mutating func turn(_ kind: Decoration) {
        guard let p = positions[kind] else { return }
        let next = !flipped(kind)
        if facing == nil { facing = [:] }
        facing?[kind] = next
        positions[kind] = kind.place(p, flipped:next,room:room(for:kind))
    }

    mutating func place(_ kind: Decoration, at p: TankPoint) {
        let opposite = facing?[kind] ?? (p.x < 0)
        positions[kind] = kind.place(p,flipped:opposite,room:room(for:kind))
    }

    var cameras = [Camera(), Camera(highlights:false, miniature:true)]
    var moment: Moment?
    var swimmer = TankPoint.home
    var swimmerSite: Site?
    // Optional storage keeps existing v2 saves compatible with the original tank.
    private var expansion: Habitat?
    var plan: Habitat {
        get { expansion ?? Habitat() }
        set { expansion = newValue.sections.count == 1 ? nil : newValue }
    }
    var placed: [Decoration] { Decoration.allCases.filter { positions[$0] != nil } }

    mutating func addObject(_ item: Decoration, in room: Site) {
        guard positions[item] == nil, plan.rooms.contains(room) else { return }
        let others = placed.filter { plan.home($0) == room }.map { point($0) }
        let spots = [TankPoint(0,0.39), TankPoint(0,1.16), TankPoint(-0.28,0.93),
                     TankPoint(0.28,0.92), TankPoint(-0.45,0.69), TankPoint(0.45,0.69),
                     TankPoint(0,0.74),TankPoint(-0.17,0.53),TankPoint(0.17,0.53),
                     TankPoint(0,0.20),TankPoint(0,1.31),TankPoint(-0.23,0.38),
                     TankPoint(0.23,0.38),TankPoint(-0.21,1.12),TankPoint(0.21,1.12),
                     TankPoint(-0.21,0.72),TankPoint(0.21,0.72)]
        func distance(_ p: TankPoint) -> Double {
            others.map { hypot($0.x-p.x, $0.depth-p.depth) }.min() ?? 0
        }
        var candidates = spots
        if [.bookshelf,.desk,.ladder,.mirror,.bed,.couch].contains(item) {
            candidates = [TankPoint(-0.36,0.36), TankPoint(0.36,0.36), TankPoint(-0.58,0.58),TankPoint(0.58,0.58)]
        } else if item == .carpet { candidates = [TankPoint(0,0.85)] }
        let options = candidates.map { item.place($0,flipped:$0.x < 0,room:plan.sections[room] ?? .starter) }
        positions[item] = options.max { distance($0) < distance($1) }
        plan.homes[item] = room
    }

    mutating func putAway(_ item: Decoration) {
        guard !Decoration.starters.contains(item) else { return }
        positions[item] = nil
        facing?[item] = nil
        plan.homes[item] = nil
        if moment?.kind == item { moment = nil }
    }

    func point(_ kind: Decoration) -> TankPoint { positions[kind] ?? .home }
    func ordered(_ lens: TankLens) -> [Decoration] {
        placed.sorted { $0.order(point($0)) < $1.order(point($1)) }
    }

    private struct Legacy: Decodable {
        let residents: [Resident]
        let positions: [Decoration:Double]
    }
    static func decode(_ data: Data) -> Tank? {
        let decoder = JSONDecoder()
        if var t = try? decoder.decode(Tank.self, from:data),
           t.residents.map(\.id) == [0], t.cameras.count == 2, Decoration.starters.allSatisfy({ t.positions[$0] != nil }) {
            if !t.plan.isValid { t.expansion = nil }
            if let site = t.swimmerSite, !t.plan.rooms.contains(site) { t.swimmerSite = nil }
            for i in t.cameras.indices {
                if let site = t.cameras[i].room, !t.plan.rooms.contains(site) { t.cameras[i].room = nil }
            }
            for (kind,p) in t.positions {
                // Retain exact saved anchors, including flush placements.
                let u = (p.depth+p.x)/2, v = (p.depth-p.x)/2
                if !(0...TankPoint.halfSpan).contains(u) || !(0...TankPoint.halfSpan).contains(v) || !(0...0.76).contains(p.height) {
                    t.positions[kind] = kind.place(p,flipped:t.flipped(kind),room:t.room(for:kind),snap:false)
                }
            }
            return t
        }
        guard let old = try? decoder.decode(Legacy.self, from:data),
              old.residents.map(\.id) == [0], old.positions.count == 3 else { return nil }
        var t = Tank()
        t.residents = old.residents
        let anchors = Decoration.starters.map { t.point($0) }
        for (i,pair) in old.positions.sorted(by: { $0.value < $1.value }).enumerated() {
            t.positions[pair.key] = anchors[i]
        }
        return t
    }
    private static func url(_ version: Int) -> URL {
        #if DEBUG
        // UI tests relaunch the app without changing the player's shared aquarium.
        if let key = ProcessInfo.processInfo.environment["AquariumTestSave"], let id = UUID(uuidString: key) {
            return FileManager.default.temporaryDirectory.appendingPathComponent("test-\(id)-v\(version).json")
        }
        #endif
        let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("tank-v\(version).json")
    }
    func save() throws {
        let path = Self.url(2)
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories:true)
        try JSONEncoder().encode(self).write(to:path, options:.atomic)
    }
    static var hasExistingSave: Bool {
        [2,1].contains { FileManager.default.fileExists(atPath:url($0).path) }
    }
    static func read() -> Tank {
        for version in [2,1] {
            if let data = try? Data(contentsOf:url(version)), let t = decode(data) { return t }
        }
        #if DEBUG
        // Optional initial placement for repeatable UI tests on an isolated save.
        let env = ProcessInfo.processInfo.environment
        if UUID(uuidString:env["AquariumTestSave"] ?? "") != nil,
           let setup = env["AquariumTestLayout"]?.data(using:.utf8),
           let items = try? JSONDecoder().decode([String:TankPoint].self,from:setup) {
            var demo = Tank()
            for (key, point) in items {
                if let kind = Decoration(rawValue:key) { demo.place(kind,at:point) }
            }
            return demo
        }
        #endif
        return Tank()
    }
}
