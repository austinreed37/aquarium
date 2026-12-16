import Foundation
import CryptoKit

enum Decoration: String, Codable, CaseIterable, Identifiable {
    case seaweed, rock, fountain
    case oyster, mirror, bed, camera, bubbler, ladder, duck, lamp, plant
    case desk, carpet, bookshelf, beanbag, couch
    case armchair, table, tv, stool, nightstand, nook, rug, tub, hamper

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
        case .armchair: "Scallop Armchair"
        case .table: "Tidepool Coffee Table"
        case .tv: "Fishbowl TV"
        case .stool: "Buoy Footstool"
        case .nightstand: "Seahorse Nightstand"
        case .nook: "Jellyfish Reading Nook"
        case .rug: "Sand Dollar Rug"
        case .tub: "Crabfoot Tub"
        case .hamper: "Sailboat Hamper"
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
        case .armchair: "Settle in"
        case .table: "Peer through"
        case .tv: "Watch TV"
        case .stool: "Bounce"
        case .nightstand: "Rummage"
        case .nook: "Cozy read"
        case .rug: "Sand angel"
        case .tub: "Bubble bath"
        case .hamper: "Sock toss"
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
        case .armchair: (26,20)
        case .table: (36,20)
        case .tv: (26,14)
        case .stool: (14,14)
        case .nightstand: (18,16)
        case .nook: (24,22)
        case .rug: (19,19)
        case .tub: (32,18)
        case .hamper: (22,14)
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
        case .armchair: CGRect(x:11,y:6,width:48,height:51)
        case .table: CGRect(x:6,y:20,width:53,height:40)
        case .tv: CGRect(x:12,y:7,width:41,height:50)
        case .stool: CGRect(x:21,y:33,width:23,height:19)
        case .nightstand: CGRect(x:19,y:17,width:27,height:33)
        case .nook: CGRect(x:17,y:1,width:40,height:51)
        case .rug: CGRect(x:6,y:33,width:52,height:26)
        case .tub: CGRect(x:9,y:19,width:45,height:35)
        case .hamper: CGRect(x:14,y:14,width:36,height:40)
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
}

struct Resident: Identifiable, Codable, Equatable {
    let id: Int
    var name: String
    var playful = 0.5
    var curious = 0.5
    var interactions = 0
    var lastChoice = 0
    // Saves from before the dressing room have no appearance key.
    var favorites: [Decoration:Int]?
    var appearanceV1: Appearance?
    var look: Appearance { appearanceV1 ?? Appearance() }

    mutating func respond(to kind: Decoration, decision: Bool = false) {
        if !decision {
            if favorites == nil { favorites = [:] }
            let count = favorites?[kind] ?? 0
            favorites?[kind] = min(8,count + 1)
        }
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

/// Offsets are fractions of the view. Fit explicitly resets both axes.
struct TankViewport: Equatable {
    static let range = 0.7...3.0
    // A manual view keeps the scale and pan units of the canvas where it
    // started. Tapping Fit creates a fresh viewport with no reference size.
    var referenceSize: CGSize?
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
        let canvas = referenceSize ?? size
        x += delta.width / max(1, canvas.width)
        y += delta.height / max(1, canvas.height)
        constrain()
    }

    mutating func pinch(by factor: Double, around point: CGPoint, in size: CGSize) {
        let canvas = referenceSize ?? size
        let anchor = CGPoint(x:0.5+(point.x-size.width/2)/max(1,canvas.width),
                             y:0.5+(point.y-size.height/2)/max(1,canvas.height))
        resize(to:zoom*factor,around:anchor)
    }

    private mutating func constrain() {
        // Leave room to look around even at fit or minimum zoom, while
        // keeping the middle of the fitted view within reach.
        let limit = max(0.36, (zoom - 1) / 2)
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
    // Keep the actual contact even after the live swimmer moves on.
    var center: TankPoint?
    var pose: SpritePose?
    var until: Date { started.addingTimeInterval(15*60) }
    // A seat remains the snapshot anchor when the activity belongs to the TV.
    var activitySource: Decoration?
    var caption: String { (activitySource ?? kind).activity }
}

enum ObjectLayer {
    case back, automatic, front
}

/// Store only overrides. Automatic props keep moving through the stack
/// when they are dragged or viewed from another angle.
struct ObjectLayers: Codable, Equatable {
    var back: [Decoration] = []
    var front: [Decoration] = []
}

/// Keep physical coordinates for floor clipping even when a manual layer
/// or a visit changes which sprite should be painted first.
struct SceneDepth: Comparable {
    let depth: Double
    let altitude: Double
    var supportAltitude: Double?
    fileprivate var key: (layer: Int, depth: Double, height: Double, prop: Int, pose: Int)

    fileprivate init(depth: Double, altitude: Double) {
        self.depth = depth
        self.altitude = altitude
        // The two local representations of a portal can differ by a few ulps.
        key = (0,(depth*1e9).rounded(),(altitude*1e9).rounded(),0,0)
    }

    // A post stays at the same world depth along its full height.
    static func post(_ vertex: GlassFootprint.Vertex, level: Int) -> Self {
        Self(depth:Double(vertex.u+vertex.v),altitude:Double(level))
    }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.key < rhs.key }
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.key == rhs.key }
}

extension FloorCell {
    init(room: Room, point: TankPoint) {
        let grid = room.gridPoint(point)
        self.init(level:room.level, step:Self.step(at:point.height) ?? 0,
                  u:min(room.u+room.side-1,max(room.u,Int(floor(grid.x)))),
                  v:min(room.v+room.side-1,max(room.v,Int(floor(grid.y)))))
    }
}

enum FloorMaterial: String, Codable { case bare, moss, grass, pebbles }

enum GrassLength: String, Codable, CaseIterable {
    case short = "Short", medium = "Medium", tall = "Tall", grow = "Grow"
}

struct FloorFinish: Codable, Equatable {
    let material: FloorMaterial
    let rgb: Int
    let coverage: Double
    let reefOpacity: Double
    let grassLength: GrassLength?
    let plantedHour: Int?

    init(material: FloorMaterial, rgb: Int, coverage: Double = 1, reefOpacity: Double = 0,
         grassLength: GrassLength = .medium, plantedHour: Int? = nil) {
        self.material = material
        self.rgb = rgb
        self.coverage = material == .bare ? 0 : min(1,max(0,coverage))
        self.reefOpacity = min(1-self.coverage,max(0,reefOpacity))
        self.grassLength = material == .grass ? grassLength : nil
        self.plantedHour = material == .grass && grassLength == .grow ? plantedHour : nil
    }

    /// Length in source pixels. Growing grass gains half a pixel per hour for one day.
    func grassPixels(at hour: Int) -> Double {
        switch grassLength ?? .medium {
        case .short: return 5
        case .medium: return 10
        case .tall: return 17
        case .grow:
            let elapsed = Double(hour)-Double(plantedHour ?? hour)
            return 5 + min(24,max(0,elapsed))/2
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        // Old colored tiles were solid. Bare tiles already hid all reef details.
        try self.init(material:c.decode(FloorMaterial.self,forKey:.material),
                      rgb:c.decode(Int.self,forKey:.rgb),
                      coverage:c.decodeIfPresent(Double.self,forKey:.coverage) ?? 1,
                      reefOpacity:c.decodeIfPresent(Double.self,forKey:.reefOpacity) ?? 0,
                      grassLength:c.decodeIfPresent(GrassLength.self,forKey:.grassLength) ?? .medium,
                      plantedHour:c.decodeIfPresent(Int.self,forKey:.plantedHour))
    }
}

/// Retain only the current footprint. Overlapping samples contribute the
/// strongest touch per square until it leaves the brush and can be revisited.
struct BrushPass<Cell: Hashable> {
    private var peaks: [Cell:Double] = [:]

    mutating func dab(at center: Cell, neighbor: (Int,Int) -> Cell?) -> [(Cell,Double)] {
        var next: [Cell:Double] = [:]
        var changes: [(Cell,Double)] = []
        func include(_ cell: Cell?, _ weight: Double) {
            guard let cell, next[cell] == nil else { return }
            let previous = peaks[cell] ?? 0
            next[cell] = max(previous,weight)
            if weight > previous { changes.append((cell,weight-previous)) }
        }
        include(center,0.25)
        let horizontal = [(-1,neighbor(-1,0)),(1,neighbor(1,0))]
        let vertical = [(-1,neighbor(0,-1)),(1,neighbor(0,1))]
        for (_,cell) in horizontal+vertical { include(cell,0.125) }
        for (x,side) in horizontal {
            for (y,end) in vertical where side != nil || end != nil {
                include(neighbor(x,y),0.0625)
            }
        }
        peaks = next
        return changes
    }
}

/// One exterior glass square in world space. Old vertical panes have no roof flag.
struct WallCell: Codable, Hashable {
    static let rows = 8
    let level, u, v: Int
    let alongU, front: Bool
    let row: Int
    private(set) var roof: Bool?

    static func ceiling(level: Int, u: Int, v: Int) -> WallCell {
        WallCell(level:level,u:u,v:v,alongU:true,front:false,row:0,roof:true)
    }

    var isCeiling: Bool { roof == true }

    /// Follow screen-right across a wall and carry vertical offsets into
    /// adjacent levels. Roof brushes follow the two floor axes instead.
    func neighbor(dx: Int, dy: Int) -> WallCell {
        if isCeiling { return .ceiling(level:level,u:u+dx,v:v+dy) }
        let (levels,remainder) = (row+dy).quotientAndRemainder(dividingBy:Self.rows)
        let borrow = remainder < 0 ? 1 : 0
        return WallCell(level:level+levels-borrow,u:u+(alongU ? dx : 0),v:v-(alongU ? 0 : dx),
                        alongU:alongU,front:front,row:remainder+borrow*Self.rows)
    }

    func exists(in plan: Habitat) -> Bool {
        if isCeiling {
            return plan.contains(FloorCell(level:level,step:0,u:u,v:v)) &&
                !plan.contains(FloorCell(level:level+1,step:0,u:u,v:v))
        }
        func adjacent(_ offset: Int) -> Bool {
            plan.contains(FloorCell(level:level,step:0,u:u+(alongU ? 0 : offset),v:v+(alongU ? offset : 0)))
        }
        return (0..<Self.rows).contains(row) && adjacent(front ? -1 : 0) && !adjacent(front ? 0 : -1)
    }
}

enum WallSpecies: String, CaseIterable, Codable {
    case pearlVines = "Pearl vines"
    case mossLedges = "Moss ledges"
    case waterClover = "Water clover"
}

struct WallPlant: Codable, Equatable {
    static let maturityHours = 24
    let species: WallSpecies
    let plantedHour: Int

    func ageHours(at hour: Int) -> Int {
        Int(min(Double(Self.maturityHours),max(0,Double(hour)-Double(plantedHour))))
    }

    /// The artwork at zero is a sprout. Use the same offline clock as grass.
    func growth(at hour: Int) -> Double {
        Double(ageHours(at:hour))/Double(Self.maturityHours)
    }
}

/// Only exceptions are stored. Elapsed time advances growth offline, without
/// timers or background writes. The original two endpoint cases stay decodable.
struct SurfaceCare: Codable, Equatable {
    enum Treatment: Codable, Equatable { case scrubbed(Int), painted, partial(Double,Int) }
    static var hour: Int { Int(Date().timeIntervalSince1970 / 3600) }
    var started: Int
    var ceilingStarted: Int?
    var floors: [FloorCell:FloorFinish] = [:]
    var walls: [WallCell:Treatment] = [:]
    // Absent for pre-garden saves and after the last plant is removed.
    private var wallPlants: [WallCell:WallPlant]?
    var plants: [WallCell:WallPlant] { wallPlants ?? [:] }

    init(started: Int = Self.hour) {
        self.started = started
        ceilingStarted = started
    }

    /// A plain tap inspects an existing plant. An explicit age moves its
    /// planting time so normal hourly growth continues from the chosen stage.
    @discardableResult
    mutating func plant(_ species: WallSpecies?, on cell: WallCell, hour: Int = Self.hour,
                        ageHours: Int? = nil) -> Bool {
        guard !cell.isCeiling, (0..<WallCell.rows).contains(cell.row) else { return false }
        if let species {
            let age = min(WallPlant.maturityHours,max(0,ageHours ?? 0))
            if let current = plants[cell], current.species == species,
               ageHours == nil || age == current.ageHours(at:hour) { return false }
            if wallPlants == nil { wallPlants = [:] }
            wallPlants?[cell] = WallPlant(species:species,plantedHour:hour-age)
        } else {
            guard plants[cell] != nil else { return false }
            wallPlants?[cell] = nil
            if wallPlants?.isEmpty == true { wallPlants = nil }
        }
        return true
    }

    /// No entry means the original reef. A bare entry can fade that reef
    /// without also painting a carpet. Neither amount changes with time.
    @discardableResult
    mutating func applyFloor(to cell: FloorCell, finish: FloorFinish?, strength: Double,
                             hour: Int = Self.hour) -> Bool {
        guard strength.isFinite, strength > 0 else { return false }
        let old = floors[cell]
        let cover = old?.coverage ?? 0, reef = old?.reefOpacity ?? 1
        let next: FloorFinish?
        if let finish, finish.material != .bare {
            var rgb = finish.rgb
            if let old, cover > 0 && old.rgb != rgb {
                // On an already solid carpet, overlapping dabs must still
                // build color gradually and eventually reach the exact tint.
                let limit = Int((256*min(1,strength)).rounded())
                rgb = 0
                for shift in [0,8,16] {
                    let a = (old.rgb >> shift) & 255, b = (finish.rgb >> shift) & 255
                    rgb |= (a+min(limit,max(-limit,b-a))) << shift
                }
            }
            // Repeated Grow passes can thicken and recolor a patch without restarting its clock.
            next = FloorFinish(material:finish.material,rgb:rgb,coverage:cover+strength,reefOpacity:reef-strength,
                               grassLength:finish.grassLength ?? .medium,plantedHour:old?.plantedHour ?? hour)
        } else {
            let density = max(0,cover-strength)
            let scenery = min(1,max(0,reef+(finish == nil ? strength : -strength)))
            if scenery == 1 {
                next = nil
            } else if let old, density > 0 {
                next = FloorFinish(material:old.material,rgb:old.rgb,coverage:density,reefOpacity:scenery,
                                   grassLength:old.grassLength ?? .medium,plantedHour:old.plantedHour)
            } else {
                next = FloorFinish(material:.bare,rgb:old?.rgb ?? 0,reefOpacity:scenery)
            }
        }
        guard old != next else { return false }
        floors[cell] = next
        return true
    }

    /// AlgaePatch feathers growth into untreated glass from its four neighbors.
    /// Explicitly cleaning this fringe suppresses it until the cell regrows.
    func canScrub(_ cell: WallCell, seed: UInt32, hour: Int) -> Bool {
        if algae(cell,seed:seed,hour:hour) > 0 { return true }
        guard walls[cell] == nil else { return false }
        return [(-1,0),(1,0),(0,-1),(0,1)].contains { dx,dy in
            algae(cell.neighbor(dx:dx,dy:dy),seed:seed,hour:hour) > 0
        }
    }

    /// Each brush pass works from the visible amount, including offline growth.
    @discardableResult
    mutating func applyAlgae(to cell: WallCell, adding: Bool, seed: UInt32, hour: Int,
                             strength: Double = 0.25) -> Bool {
        guard strength.isFinite, strength > 0 else { return false }
        let amount = algae(cell,seed:seed,hour:hour)
        let next = min(1,max(0,amount+(adding ? strength : -strength)))
        guard next != amount || (!adding && canScrub(cell,seed:seed,hour:hour)) else { return false }
        if next == 1 { walls[cell] = .painted }
        else if next == 0 { walls[cell] = .scrubbed(hour) }
        else { walls[cell] = .partial(next,hour) }
        return true
    }

    func algae(_ cell: WallCell, seed: UInt32, hour: Int) -> Double {
        var hash = cell.isCeiling ? ~UInt64(seed) : UInt64(seed)
        for n in [cell.level,cell.u,cell.v,cell.alongU ? 1 : 0,cell.front ? 1 : 0,cell.row] {
            hash = (hash ^ UInt64(truncatingIfNeeded:n)) &* 0x9e3779b97f4a7c15
            hash ^= hash >> 29
        }
        let edge = !cell.isCeiling && (cell.row == 0 || cell.row == WallCell.rows-1)
        let noise = Double(hash % 1000)/1000
        let initial: Double
        let since: Int
        switch walls[cell] {
        case .painted: return 1
        case .scrubbed(let time):
            initial = 0
            since = time
        case .partial(let amount,let time):
            initial = max(0,amount)
            since = time
        case nil where cell.isCeiling:
            guard let ceilingStarted else { return 0 }
            initial = 0
            since = ceilingStarted
        case nil:
            initial = cell.front ? (edge && noise > 0.76 ? 0.14 : 0)
                                 : (edge ? 0.22 + 0.25*noise : 0.06 + 0.09*noise)
            since = started
        }
        let delay = 6 + Double((hash >> 16) % (edge ? 13 : 43))
        let elapsed = max(0,Double(hour)-Double(since)-delay)
        return min(1,initial + elapsed/(96 + noise*72))
    }

    mutating func trim(to plan: Habitat) {
        floors = floors.filter { cell,_ in
            guard plan.contains(cell) else { return false }
            if plan.floors.contains(cell) { return true }
            return cell.step == 0 && !plan.contains(FloorCell(level:cell.level-1,step:0,u:cell.u,v:cell.v))
        }
        walls = walls.filter { $0.key.exists(in:plan) }
        wallPlants = wallPlants?.filter { !$0.key.isCeiling && $0.key.exists(in:plan) }
        if wallPlants?.isEmpty == true { wallPlants = nil }
    }
}

/// Clean glass only. Growth, floor coverings and the rim are separate layers.
struct GlassOpacity: Codable, Equatable {
    var front = 0.15
    var back = 0.55
    var floor = 0.34
    var ceiling = 0.12

    var bounded: Self {
        Self(front:min(1,max(0,front)),back:min(1,max(0,back)),
             floor:min(1,max(0,floor)),ceiling:min(1,max(0,ceiling)))
    }
}

struct Tank: Codable, Equatable {
    static let group = "group.com.austintopham.aquarium"
    // Older saves omit brush data. Their obsolete frontGlass flag is ignored.
    var care: SurfaceCare?
    // Missing in earlier aquariums. Keep defaults out of the save.
    private var glassOpacity: GlassOpacity?
    var glass: GlassOpacity {
        get { glassOpacity?.bounded ?? GlassOpacity() }
        set { glassOpacity = newValue.bounded == GlassOpacity() ? nil : newValue.bounded }
    }
    var reefSeed: UInt32?
    var scenery: UInt32 { reefSeed ?? 0x5EA }
    var residents = [Resident(id:0, name:"Pip")]
    var positions: [Decoration:TankPoint] = [
        .seaweed: TankPoint(-0.39,0.61), .rock: TankPoint(0.015,0.835), .fountain: TankPoint(0.355,0.55)
    ]
    var facing: [Decoration:Bool]?
    var layers: ObjectLayers?
    var attachments: [Decoration:Attachment]?
    func flipped(_ kind: Decoration) -> Bool { facing?[kind] ?? (point(kind).x < 0) }

    private func room(for kind: Decoration) -> Room {
        plan.sections[plan.home(kind)] ?? .starter
    }

    mutating func turn(_ kind: Decoration) {
        guard let p = positions[kind] else { return }
        let before = self
        let next = !flipped(kind)
        if facing == nil { facing = [:] }
        facing?[kind] = next
        guard attachments?[kind] == nil else { return }
        positions[kind] = kind.place(p, flipped:next,room:room(for:kind))
        settle(kind)
        guard displayFits(on:kind) else { self = before; return }
        refreshDisplays()
    }

    mutating func place(_ kind: Decoration, at p: TankPoint) {
        let before = self
        detach(kind)
        let opposite = facing?[kind] ?? (p.x < 0)
        positions[kind] = kind.place(p,flipped:opposite,room:room(for:kind))
        guard displayFits(on:kind) else { self = before; return }
        refreshDisplays()
    }

    /// A wall snap must not slide a base off a narrow landing.
    mutating func placeOnFloor(_ kind: Decoration, at hit: FloorPoint) {
        guard let room = plan.sections[hit.site] else { return }
        let flip = facing?[kind] ?? (hit.point.x < 0)
        for snap in [true, false] {
            let p = kind.place(hit.point,flipped:flip,room:room,snap:snap)
            guard plan.supports(FloorPoint(site:hit.site,point:p)) else { continue }
            let before = self
            detach(kind)
            positions[kind] = p
            plan.homes[kind] = hit.site
            guard displayFits(on:kind) else { self = before; continue }
            refreshDisplays()
            return
        }
    }

    /// Only move bases whose support disappeared. Keep legacy placements
    /// intact when opening an old aquarium or changing an unrelated floor.
    mutating func applyLayout(_ layout: Habitat) {
        let old = plan
        plan = layout
        care?.trim(to:layout)
        defer { refreshDisplays() }
        for kind in placed where attachments?[kind] == nil {
            let previous = FloorPoint(site:old.home(kind),point:point(kind))
            if previous.site != plan.home(kind) || (old.supports(previous) && !plan.supports(previous)) {
                settle(kind)
            }
        }
    }

    /// Follow the same vertical column down through openings in a stack.
    private mutating func settle(_ kind: Decoration) {
        let layout = plan
        let start = room(for:kind)
        let original = point(kind)
        let world = start.gridPoint(original)
        for site in layout.sites {
            guard let room = layout.sections[site], room.level <= start.level,
                  world.x >= Double(room.u), world.x < Double(room.u+room.side),
                  world.y >= Double(room.v), world.y < Double(room.v+room.side) else { continue }
            var p = room.level == start.level ? original : room.floorPoint(world)
            let limit = room.level == start.level ? original.height : 1
            for step in FloorCell.steps.reversed() {
                p.height = FloorCell.height(step)
                guard p.height <= limit, layout.supports(FloorPoint(site:site,point:p)) else { continue }
                positions[kind] = p
                plan.homes[kind] = site
                return
            }
        }
    }

    var cameras = [Camera(), Camera(highlights:false, miniature:true)]
    var moment: Moment?
    var swimmer = TankPoint.home
    var swimmerSite: Site?
    var swimmerPose: SpritePose?
    var swimmerHost: Decoration?
    // Optional storage keeps existing v2 saves compatible with the original tank.
    private var expansion: Habitat?
    var plan: Habitat {
        get { expansion ?? Habitat() }
        set { expansion = newValue.sections.count == 1 && newValue.floors.isEmpty ? nil : newValue }
    }
    var placed: [Decoration] { Decoration.allCases.filter { positions[$0] != nil } }

    mutating func addObject(_ item: Decoration, in room: Site) {
        guard positions[item] == nil, attachments?[item] == nil, plan.rooms.contains(room) else { return }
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
        } else if item.isRug { candidates = [TankPoint(0,item == .rug ? 0.66 : 0.85)] + spots }
        let options = candidates.map { item.place($0,flipped:$0.x < 0,room:plan.sections[room] ?? .starter) }
        positions[item] = options.max { distance($0) < distance($1) }
        plan.homes[item] = room
        settle(item)
    }

    mutating func putAway(_ item: Decoration) {
        guard !Decoration.starters.contains(item), drawerContents(of:item).isEmpty else { return }
        for child in displayed(on:item) { putAway(child) }
        detach(item)
        setLayer(.automatic,for:item)
        positions[item] = nil
        facing?[item] = nil
        plan.homes[item] = nil
        if moment?.kind == item { moment = nil }
    }

    func point(_ kind: Decoration) -> TankPoint { positions[kind] ?? .home }
    func layer(_ kind: Decoration) -> ObjectLayer {
        if let parent = attachments?[kind] { return layer(parent.host) }
        if layers?.back.contains(kind) == true { return .back }
        if layers?.front.contains(kind) == true { return .front }
        return .automatic
    }

    mutating func setLayer(_ layer: ObjectLayer, for kind: Decoration) {
        guard positions[kind] != nil else { return }
        if let parent = attachments?[kind] { setLayer(layer,for:parent.host); return }
        var order = layers ?? ObjectLayers()
        order.back.removeAll { $0 == kind }
        order.front.removeAll { $0 == kind }
        switch layer {
        case .back: order.back.insert(kind,at:0)
        case .automatic: break
        case .front: order.front.append(kind)
        }
        layers = order.back.isEmpty && order.front.isEmpty ? nil : order
    }

    func sceneDepth(_ p: TankPoint, in site: Site, angle: Double? = nil) -> SceneDepth {
        let room = plan.sections[site] ?? .starter
        let grid = room.gridPoint(p)
        // Through-glass cameras only show one room. The isometric view spans
        // all rooms, so compare world positions, independent of screen height.
        let depth = angle.map { p.rotated($0).depth } ?? (grid.x+grid.y)
        return SceneDepth(depth:depth,altitude:Double(room.level)+p.height)
    }

    func propDepth(_ kind: Decoration, angle: Double? = nil) -> SceneDepth {
        var result = sceneDepth(point(kind),in:plan.home(kind),angle:angle)
        if let link = attachments?[kind] {
            result.key = propDepth(link.host,angle:angle).key
            result.key.pose = link.slot + 1
            return result
        }
        if let layers, let i = layers.back.firstIndex(of:kind) {
            result.key.layer = i-layers.back.count-1
        } else if let i = layers?.front.firstIndex(of:kind) {
            result.key.layer = i+1
        } else if kind.isRug {
            result.key.layer = -1
        }
        result.key.prop = Decoration.allCases.firstIndex(of:kind)! + 1
        return result
    }

    func residentDepth(_ p: TankPoint, in site: Site, visiting: Decoration? = nil,
                       stepLift: Double = 0, angle: Double? = nil) -> SceneDepth {
        var result = sceneDepth(p,in:site,angle:angle)
        if let visiting, visiting == .seaweed || restingPose(for:visiting).action != .reach {
            let host = propDepth(visiting,angle:angle)
            result.key = host.key
            // A reclining swimmer’s center can be less than 16 pixels above
            // the floor. The supporting deck must never cut through the bed.
            if visiting != .seaweed { result.supportAltitude = host.altitude }
            result.key.pose = visiting == .seaweed ? -1 : 1
        } else if stepLift > 0 {
            var foot = p
            foot.height -= stepLift + 16*Room.pixel/GlassFootprint.height
            let support = FloorPoint(site:site,point:foot)
            for kind in placed where isStepping(on:kind,at:support) {
                let prop = propDepth(kind,angle:angle)
                if result < prop {
                    result.key = prop.key
                    result.key.pose = 1
                }
            }
        }
        return result
    }

    func ordered(angle: Double? = nil) -> [Decoration] {
        placed.sorted { propDepth($0,angle:angle) < propDepth($1,angle:angle) }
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
            if let links = t.attachments {
                t.attachments = nil
                for kind in Decoration.allCases {
                    if let link = links[kind], !t.attach(kind,to:link.host,slot:link.slot),
                       !Decoration.starters.contains(kind), kind.surfaceHeight == nil {
                        t.putAway(kind)
                    }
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
    // Widgets are readers only. Their sandbox has its own Application Support directory.
    static func read() -> Tank {
        (try? HomeFiles.current.inspect().choices.first?.tank) ?? starter()
    }

    static func starter() -> Tank {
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

/// One copy per item. Slots 0 and 1 are on top. A drawer entry has no world position.
struct Attachment: Codable, Equatable {
    let host: Decoration
    let slot: Int
    static let drawer = -1
}

extension Decoration {
    var isRug: Bool { self == .carpet || self == .rug }
    var hasDrawer: Bool { self == .nightstand || self == .desk || self == .bookshelf }
    var surfaceHeight: Double? {
        switch self {
        case .table: 14
        case .nightstand: 23
        case .desk: 19
        case .bookshelf: 31
        default: nil
        }
    }
}

extension Tank {
    func drawerContents(of host: Decoration) -> [Decoration] {
        Decoration.allCases.filter { attachments?[$0] == Attachment(host:host,slot:Attachment.drawer) }
    }

    func displayed(on host: Decoration) -> [Decoration] {
        placed.filter { attachments?[$0]?.host == host }
    }

    func canSteal(_ item: Decoration) -> Bool {
        positions[item] != nil && drawerContents(of:item).isEmpty
    }

    func canAttach(_ item: Decoration, to host: Decoration, slot: Int) -> Bool {
        guard positions[host] != nil, host.surfaceHeight != nil,
              [.duck,.lamp,.camera,.plant,.oyster,.bubbler].contains(item) else { return false }
        if slot == Attachment.drawer { return host.hasDrawer }
        guard (0...1).contains(slot), item.footprint.u <= host.footprint.u/2,
              item.footprint.v <= host.footprint.v, fitsAbove(item,on:host,slot:slot) else { return false }
        return attachments?.contains { $0.key != item && $0.value == Attachment(host:host,slot:slot) } != true
    }

    @discardableResult
    mutating func attach(_ item: Decoration, to host: Decoration, slot: Int) -> Bool {
        guard canAttach(item,to:host,slot:slot) else { return false }
        detach(item)
        setLayer(.automatic,for:item)
        if attachments == nil { attachments = [:] }
        attachments?[item] = Attachment(host:host,slot:slot)
        if slot == Attachment.drawer {
            positions[item] = nil
            plan.homes[item] = nil
            if moment?.kind == item { moment = nil }
        } else {
            refreshDisplays()
        }
        return true
    }

    private mutating func detach(_ item: Decoration) {
        attachments?[item] = nil
        if attachments?.isEmpty == true { attachments = nil }
    }

    func displayPoint(on host: Decoration, slot: Int) -> TankPoint {
        let offset = (slot == 0 ? -1.0 : 1.0) * host.footprint.u/4 * Room.pixel/room(for:host).scale
        var p = point(host)
        p.x += flipped(host) ? -offset : offset
        p.depth += offset
        p.height += (host.surfaceHeight ?? 0)*Room.pixel/GlassFootprint.height
        return p
    }

    // Mounted decorations can extend into open water in an upper room,
    // but never through the roof of the aquarium.
    private func fitsAbove(_ item: Decoration, on host: Decoration, slot: Int) -> Bool {
        let p = displayPoint(on:host,slot:slot)
        let top = p.height + item.walkHeightPixels*Room.pixel/GlassFootprint.height
        if top <= 1 { return true }
        let room = room(for:host)
        let grid = room.gridPoint(p)
        let upper = FloorCell(level:room.level+1,step:0,u:Int(floor(grid.x)),v:Int(floor(grid.y)))
        return plan.contains(upper) && !plan.floors.contains(upper)
    }

    private func displayFits(on host: Decoration) -> Bool {
        attachments?.allSatisfy { item,link in
            link.host != host || link.slot < 0 || fitsAbove(item,on:host,slot:link.slot)
        } ?? true
    }

    private mutating func refreshDisplays() {
        guard let attachments else { return }
        for (item,link) in attachments where link.slot >= 0 {
            // Removing an upper room returns anything above the new roof to the collection.
            guard fitsAbove(item,on:link.host,slot:link.slot) else { putAway(item); continue }
            positions[item] = displayPoint(on:link.host,slot:link.slot)
            plan.homes[item] = plan.home(link.host)
        }
    }

    /// Compare in source pixels so that combinations work in every room size.
    func companions(for host: Decoration) -> Set<Decoration> {
        guard let origin = positions[host] else { return [] }
        let scale = room(for:host).scale/Room.pixel
        func near(_ item: Decoration, range: Double, inFront: Bool = false) -> Bool {
            let base = attachments?[item]?.host ?? item
            guard let target = positions[base], positions[item] != nil,
                  plan.home(host) == plan.home(base), abs(origin.height-target.height) < 0.001 else { return false }
            let forward = (target.x-origin.x)*scale*(flipped(host) ? 1 : -1)
            let depth = (target.depth-origin.depth)*scale
            guard hypot(forward,depth) <= range else { return false }
            if inFront {
                if item == .tv { return flipped(host) != flipped(item) && forward >= 14 && abs(depth) <= forward }
                return forward >= 7 && depth >= 0 && abs(forward-depth) <= 14
            }
            return true
        }
        switch host {
        case .armchair, .couch:
            return Set([Decoration.tv,.stool].filter { near($0,range:$0 == .tv ? 72 : 36,inFront:true) })
        case .bed: return near(.nightstand,range:44) ? [.nightstand] : []
        case .tub: return near(.duck,range:38) ? [.duck] : []
        case .nook: return Set([Decoration.lamp,.bookshelf].filter { near($0,range:50) })
        default: return []
        }
    }
}

/// A local save and its pending change ID always land in one atomic write.
/// Only the nested Tank is backed up. The two devices never share save IDs.
struct HomeFiles {
    let primary: URL
    var alternate: URL?
    var prefix = "tank"

    static var current: Self {
        let fm = FileManager.default
        #if DEBUG
        if let key = ProcessInfo.processInfo.environment["AquariumTestSave"], let id = UUID(uuidString:key) {
            return Self(primary:fm.temporaryDirectory,prefix:"test-\(id)")
        }
        #endif
        let support = fm.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        if let group = fm.containerURL(forSecurityApplicationGroupIdentifier:Tank.group) {
            return Self(primary:group,alternate:support)
        }
        return Self(primary:support)
    }

    private struct Save: Codable {
        let id: UUID
        let lineage: UUID?
        let starter: Bool
        let payload: Data
        // An unchanged fallback must not prompt again after edits to the shared home.
        let reconciled: Data?
    }

    struct Choice: Identifiable {
        let id: URL
        let date: Date
        let tank: Tank
        let saveID: UUID?
        let lineage: UUID?
        let isStarter: Bool
        fileprivate let reconciled: Data?
    }

    struct Inspection {
        var choices = [Choice]()
        var damaged = false
        var recoveryRequired: Bool { damaged || choices.count > 1 }
        fileprivate var primaryHash: Data?
        fileprivate var alternateHash: Data?
    }

    var target: URL { path(primary,3) }

    private func path(_ root: URL, _ version: Int) -> URL {
        root.appendingPathComponent("\(prefix)-v\(version).json")
    }

    private func bytes(_ location: URL) throws -> Data? {
        do { return try Data(contentsOf:location) }
        catch CocoaError.fileReadNoSuchFile { return nil }
    }

    private func inspect(_ root: URL) throws -> (choice: Choice?, damaged: Bool, hash: Data?) {
        var damaged = false
        var hash: Data?
        for version in [3,2,1] {
            let url = path(root,version)
            guard let data = try bytes(url) else { continue }
            if hash == nil { hash = Data(SHA256.hash(data:data)) }
            let save = version == 3 ? try? JSONDecoder().decode(Save.self,from:data) : nil
            guard version != 3 || save != nil, let tank = Tank.decode(save?.payload ?? data) else {
                damaged = true
                continue
            }
            let date = try url.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate ?? .distantPast
            return (Choice(id:url,date:date,tank:tank,saveID:save?.id,lineage:save?.lineage,isStarter:save?.starter ?? false,
                           reconciled:save?.reconciled),damaged,hash)
        }
        return (nil,damaged,hash)
    }

    func inspect() throws -> Inspection {
        let first = try inspect(primary)
        var result = Inspection(choices:[first.choice].compactMap { $0 },damaged:first.damaged,
                                primaryHash:first.hash)
        if let alternate {
            let other = try inspect(alternate)
            result.alternateHash = other.hash
            if other.hash != first.choice?.reconciled {
                result.damaged = result.damaged || other.damaged
                if let copy = other.choice, copy.tank != first.choice?.tank {
                    result.choices.append(copy)
                    result.choices.sort { $0.date > $1.date }
                }
            }
        }
        return result
    }

    /// Keep v1 and v2 in place. Archive an existing v3 before a deliberate
    /// replacement, including a damaged v3 that the player could not open.
    func write(_ tank: Tank, starter: Bool, lineage: UUID, state: inout Inspection, replacing: Bool = false) throws -> UUID {
        guard replacing || !state.recoveryRequired else { throw CocoaError(.fileWriteNoPermission) }
        let fm = FileManager.default
        try fm.createDirectory(at:primary,withIntermediateDirectories:true)
        if let current = try bytes(target) {
            guard Data(SHA256.hash(data:current)) == state.primaryHash else { throw CocoaError(.fileWriteFileExists) }
            if replacing {
                try fm.copyItem(at:target,to:primary.appendingPathComponent("\(prefix)-before-\(UUID()).json"))
            }
        }
        let save = Save(id:UUID(),lineage:lineage,starter:starter,payload:try JSONEncoder().encode(tank),
                        reconciled:state.alternateHash)
        let data = try JSONEncoder().encode(save)
        try data.write(to:target,options:.atomic)
        state = Inspection(primaryHash:Data(SHA256.hash(data:data)),alternateHash:state.alternateHash)
        return save.id
    }
}
