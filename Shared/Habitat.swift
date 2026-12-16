import Foundation
import CoreGraphics

/// A stable key for saves, furniture and pinned cameras. Legacy keys were
/// lattice coordinates. Geometry always comes from the associated Room.
struct Site: Hashable, Codable {
    var u: Int
    var v: Int
    static let main = Site(u:0,v:0)
}

/// A foot position on a real floor, in the owning room's local coordinates.
struct FloorPoint: Equatable {
    let site: Site
    let point: TankPoint
}

/// World coordinates let a single painted surface span adjacent rooms.
struct FloorCell: Codable, Hashable {
    let level, step, u, v: Int
    static let steps = 0...15
    static func height(_ step: Int) -> Double { Double(step)/20 }
    static func step(at height: Double) -> Int? {
        steps.first { abs(Self.height($0)-height) < 1e-8 }
    }
    var height: Double { Self.height(step) }
}

private extension TankPoint {
    var onDiamond: Bool { abs(x)+abs(depth-Self.halfSpan) <= Self.halfSpan+1e-9 }
}

enum Face: Int, CaseIterable {
    case upperRight, lowerRight, lowerLeft, upperLeft
}

/// The rear corner and side length in integer floor units. The u axis slopes
/// down to the right, the v axis down to the left. All rooms share one grid.
struct Room: Hashable, Codable {
    let u, v, side, level: Int

    init(u: Int, v: Int, side: Int, level: Int = 0) {
        self.u = u
        self.v = v
        self.side = side
        self.level = level
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        u = try c.decode(Int.self,forKey:.u)
        v = try c.decode(Int.self,forKey:.v)
        side = try c.decode(Int.self,forKey:.side)
        level = try c.decodeIfPresent(Int.self,forKey:.level) ?? 0
    }
    static let standard = 8
    static let sizes = 3...12
    static let starter = Room(u:0,v:0,side:standard)
    static let unit = TankPoint.halfSpan / Double(standard)
    var scale: Double { Double(side) / Double(Self.standard) }
    fileprivate var valid: Bool {
        Self.sizes.contains(side) && (-1000000...1000000).contains(level) && (-1000000...1000000).contains(u) && (-1000000...1000000).contains(v)
    }

    fileprivate func attached(_ face: Face, side length: Int, offset: Int) -> Room {
        switch face {
        case .upperRight: Room(u:u+offset,v:v-length,side:length,level:level)
        case .lowerRight: Room(u:u+side,v:v+offset,side:length,level:level)
        case .lowerLeft: Room(u:u+offset,v:v+side,side:length,level:level)
        case .upperLeft: Room(u:u-length,v:v+offset,side:length,level:level)
        }
    }

    fileprivate func overlaps(_ b: Room) -> Bool {
        level == b.level && u < b.u+b.side && b.u < u+side && v < b.v+b.side && b.v < v+side
    }

    /// Shared segment or vertical opening, in floor units. A single corner never
    /// connects rooms. Even partial joins and accidental side joins are open.
    func portal(to b: Room) -> CGRect? {
        let u0 = max(u,b.u), u1 = min(u+side,b.u+b.side)
        let v0 = max(v,b.v), v1 = min(v+side,b.v+b.side)
        if level == b.level {
            guard (u0 == u1 && v0 < v1) || (v0 == v1 && u0 < u1) else { return nil }
        } else {
            // A swimmer can cross between floors only through a shared area.
            guard abs(level-b.level) == 1, u0 < u1, v0 < v1 else { return nil }
        }
        return CGRect(x:u0,y:v0,width:u1-u0,height:v1-v0)
    }

    var x: Double { Double(u-v) * Self.unit }
    var y: Double { Double(u+v+side) * Self.unit / 2 }

    func gridPoint(_ p: TankPoint) -> CGPoint {
        let scale = Double(side)/(2*TankPoint.halfSpan)
        return CGPoint(x:Double(u)+(p.depth+p.x)*scale,y:Double(v)+(p.depth-p.x)*scale)
    }

    func floorPoint(_ p: CGPoint, height: Double = 0) -> TankPoint {
        let scale = TankPoint.halfSpan/Double(side)
        let a = p.x-Double(u), b = p.y-Double(v)
        return TankPoint((a-b)*scale,(a+b)*scale,height)
    }

    fileprivate func contains(u x: Int, v y: Int) -> Bool {
        u <= x && x < u+side && v <= y && y < v+side
    }
}

struct Habitat: Codable, Equatable {
    private(set) var sections: [Site:Room] = [.main:.starter]
    var homes: [Decoration:Site] = [:]
    var floors: Set<FloorCell> = []
    init() {}

    private enum Legacy: String, Decodable { case room, tunnel, alcove }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        homes = try c.decode([Decoration:Site].self,forKey:.homes)
        if let rooms = try? c.decode([Site:Room].self,forKey:.sections) {
            sections = rooms
            // A damaged platform should never cost the player their rooms.
            if rooms.values.allSatisfy(\.valid), let saved = try? c.decode(Set<FloorCell>.self,forKey:.floors) {
                floors = saved.filter(canPaint)
            }
            return
        }
        // Keep every old ID and adjacency. Interior pieces occupy a full cell
        // to keep loops intact. A small end piece can shrink against its one
        // neighbor without leaving a gap or affecting any other section.
        let old = try c.decode([Site:Legacy].self,forKey:.sections)
        guard old[.main] == .room,
              old.keys.allSatisfy({ (-100000...100000).contains($0.u) && (-100000...100000).contains($0.v) }) else {
            sections = [:]
            return
        }
        sections = [:]
        let size = Room.standard
        for (key,kind) in old {
            var cell = Room(u:key.u*size,v:key.v*size,side:size)
            if kind != .room {
                let adjacent = Face.allCases.filter { face in
                    let p = cell.attached(face,side:size,offset:0)
                    return old[Site(u:p.u/size,v:p.v/size)] != nil
                }
                if adjacent.count == 1, let face = adjacent.first {
                    let n = kind == .tunnel ? 4 : 5
                    let half = (size-n)/2
                    let du = face == .upperLeft ? 0 : face == .lowerRight ? size-n : half
                    let dv = face == .upperRight ? 0 : face == .lowerLeft ? size-n : half
                    cell = Room(u:cell.u+du,v:cell.v+dv,side:n)
                }
            }
            sections[key] = cell
        }
    }

    var levels: [Int] { Set(sections.values.map(\.level)).sorted() }

    var sites: [Site] {
        sections.sorted {
            if $0.value.level != $1.value.level { return $0.value.level > $1.value.level }
            return $0.value.y == $1.value.y ? $0.value.x < $1.value.x : $0.value.y < $1.value.y
        }.map(\.key)
    }
    var rooms: [Site] { sites }
    func home(_ item: Decoration) -> Site { homes[item] ?? .main }

    /// A shadow or reef detail can rest only on the exposed part of a floor.
    func hasFloor(in room: Room, at point: TankPoint) -> Bool {
        let p = room.gridPoint(point)
        for lower in sections.values where lower.level == room.level-1 {
            if let area = room.portal(to:lower), area.minX <= p.x, p.x <= area.maxX,
               area.minY <= p.y, p.y <= area.maxY { return false }
        }
        return true
    }

    private func openBelow(_ cell: FloorCell) -> Bool {
        sections.values.contains { $0.level == cell.level-1 && $0.contains(u:cell.u,v:cell.v) }
    }

    fileprivate func supportedTile(_ cell: FloorCell) -> Bool {
        floors.contains(cell) || (cell.step == 0 && !openBelow(cell))
    }

    func contains(_ cell: FloorCell) -> Bool {
        sections.values.contains { $0.level == cell.level && $0.contains(u:cell.u,v:cell.v) }
    }

    /// A root spans two pixels on either side. Leave room for its base
    /// and the glass stroke only along the two camera-facing edges.
    func grassRootLimit(_ cell: FloorCell) -> CGPoint {
        func end(_ du: Int, _ dv: Int) -> Double {
            let next = FloorCell(level:cell.level,step:cell.step,u:cell.u+du,v:cell.v+dv)
            let joined = cell.step == 0 ? contains(next) : floors.contains(next)
            return joined ? Room.pixelsPerStep : Room.pixelsPerStep-4
        }
        return CGPoint(x:end(1,0),y:end(0,1))
    }

    private func canPaint(_ cell: FloorCell) -> Bool {
        FloorCell.steps.contains(cell.step) && contains(cell) && (cell.step != 0 || openBelow(cell))
    }

    /// Clip the brush to rooms before iterating. A drag can end far beyond
    /// the tank. At zero height only open water needs a new surface.
    func floorPatch(from a: FloorCell, through b: FloorCell) -> Set<FloorCell> {
        guard a.level == b.level, a.step == b.step, FloorCell.steps.contains(a.step) else { return [] }
        var cells = Set<FloorCell>()
        for room in sections.values where room.level == a.level {
            let x0 = max(room.u,min(a.u,b.u)), x1 = min(room.u+room.side-1,max(a.u,b.u))
            let y0 = max(room.v,min(a.v,b.v)), y1 = min(room.v+room.side-1,max(a.v,b.v))
            guard x0 <= x1, y0 <= y1 else { continue }
            for u in x0...x1 {
                for v in y0...y1 {
                    let cell = FloorCell(level:a.level,step:a.step,u:u,v:v)
                    if cell.step != 0 || openBelow(cell) { cells.insert(cell) }
                }
            }
        }
        return cells
    }

    /// On a grid line either adjacent tile may support a foot. Restrict
    /// edge hits to this room so a step cannot jump a corner between sites.
    func supports(_ p: FloorPoint) -> Bool {
        supportCell(at:p) != nil
    }

    /// Brushes need the actual supporting tile, including the last pixel of
    /// a deck where rounding the coordinates down can land in open water.
    func supportCell(at p: FloorPoint) -> FloorCell? {
        guard let room = sections[p.site], p.point.onDiamond,
              let step = FloorCell.step(at:p.point.height)
        else { return nil }
        let grid = room.gridPoint(p.point)
        for u in Int(floor(grid.x-1e-8))...Int(floor(grid.x+1e-8)) {
            for v in Int(floor(grid.y-1e-8))...Int(floor(grid.y+1e-8)) where room.contains(u:u,v:v) {
                let cell = FloorCell(level:room.level,step:step,u:u,v:v)
                if supportedTile(cell) { return cell }
            }
        }
        return nil
    }

    /// Keep the resident half a tile inside exterior glass, like the centers
    /// used for idle walks. A missing deck tile or a portal is not a wall.
    func walkingTarget(for hit: FloorPoint) -> FloorPoint {
        guard let room = sections[hit.site], let tile = supportCell(at:hit) else { return hit }
        let p = room.gridPoint(hit.point)
        let center = CGPoint(x:Double(tile.u)+0.5,y:Double(tile.v)+0.5)
        func outside(_ du: Int, _ dv: Int) -> Bool {
            !contains(FloorCell(level:tile.level,step:tile.step,u:tile.u+du,v:tile.v+dv))
        }
        var goal = p
        let du = p.x < center.x ? -1 : 1
        let dv = p.y < center.y ? -1 : 1
        if outside(du,0) { goal.x = center.x }
        if outside(0,dv) { goal.y = center.y }
        // At the end of an offset doorway a diagonal corner can still
        // enter the footprint. Slide along the nearer edge of the opening.
        let dx = abs(goal.x-center.x), dy = abs(goal.y-center.y)
        if min(dx,dy) > 1e-8 && outside(du,dv) {
            if dx < dy { goal.x = center.x } else { goal.y = center.y }
        }
        guard hypot(goal.x-p.x,goal.y-p.y) > 1e-8 else { return hit }
        return FloorPoint(site:hit.site,point:room.floorPoint(goal,height:hit.point.height))
    }

    /// Hold the chosen face flush. The player can slide a room past either
    /// corner provided at least two units remain on the chosen face.
    func offsets(from site: Site, face: Face, side: Int) -> [Int] {
        guard let parent = sections[site], Room.sizes.contains(side) else { return [] }
        return ((2-side)...(parent.side-2)).filter {
            proposal(from:site,face:face,side:side,offset:$0) != nil
        }
    }
    func proposal(from site: Site, face: Face, side: Int, offset: Int) -> Room? {
        guard let parent = sections[site], Room.sizes.contains(side),
              offset >= 2-side, offset <= parent.side-2 else { return nil }
        let candidate = parent.attached(face,side:side,offset:offset)
        guard candidate.valid, !sections.values.contains(where:candidate.overlaps) else { return nil }
        return candidate
    }

    /// Keep the room centered on the selected one, snapping an odd half-unit
    /// difference to the nearest grid line toward the original rear corner.
    func vertical(from site: Site, delta: Int, side: Int) -> Room? {
        guard delta == -1 || delta == 1, let source = sections[site],
              Room.sizes.contains(side) else { return nil }
        let offset = (source.side-side)/2
        let candidate = Room(u:source.u+offset,v:source.v+offset,side:side,level:source.level+delta)
        guard candidate.valid, !sections.values.contains(where:candidate.overlaps) else { return nil }
        return candidate
    }

    @discardableResult
    mutating func add(_ room: Room) -> Site? {
        guard room.valid, !sections.values.contains(where:room.overlaps),
              sections.values.contains(where:{ room.portal(to:$0) != nil }) else { return nil }
        var id = Site(u:room.u,v:room.v)
        while sections[id] != nil { id.v += 1 }
        sections[id] = room
        return id
    }

    /// A painted deck can close a swim route without separating the rooms
    /// structurally. Keep the midpoint unless it touches a covered tile.
    func swimPortal(from a: Room, to b: Room) -> CGPoint? {
        guard let join = a.portal(to:b) else { return nil }
        let mid = CGPoint(x:join.midX,y:join.midY)
        guard a.level != b.level else { return mid }
        let level = max(a.level,b.level)
        func covered(_ u: Int, _ v: Int) -> Bool {
            floors.contains(FloorCell(level:level,step:0,u:u,v:v))
        }
        let columns = (Int(ceil(mid.x))-1)...Int(floor(mid.x))
        let rows = (Int(ceil(mid.y))-1)...Int(floor(mid.y))
        guard columns.contains(where:{ u in rows.contains { covered(u,$0) } }) else { return mid }
        var best: CGPoint?, distance = CGFloat.infinity
        for u in Int(join.minX)..<Int(join.maxX) {
            for v in Int(join.minY)..<Int(join.maxY) where !covered(u,v) {
                let p = FloorTile(u:u,v:v).center
                let d = hypot(p.x-mid.x,p.y-mid.y)
                if d < distance { best = p; distance = d }
            }
        }
        return best
    }

    /// Prefer the usual portal, then the nearest alternative cell if
    /// furniture obstructs either side of the crossing.
    func swimOpenings(from a: Room, to b: Room) -> [CGPoint] {
        guard let join = a.portal(to:b), let mid = swimPortal(from:a,to:b) else { return [] }
        var cells: [CGPoint] = []
        let firstU = Int(join.minX), firstV = Int(join.minY)
        for u in firstU..<max(firstU+1,Int(join.maxX)) {
            for v in firstV..<max(firstV+1,Int(join.maxY)) {
                if a.level != b.level, floors.contains(FloorCell(level:max(a.level,b.level),step:0,u:u,v:v)) { continue }
                let p = CGPoint(x:join.width == 0 ? join.minX : Double(u)+0.5,
                                y:join.height == 0 ? join.minY : Double(v)+0.5)
                if p != mid { cells.append(p) }
            }
        }
        return [mid]+cells.sorted { hypot($0.x-mid.x,$0.y-mid.y) < hypot($1.x-mid.x,$1.y-mid.y) }
    }

    private func parents(from start: Site, swimming: Bool = false) -> [Site:Site] {
        guard sections[start] != nil else { return [:] }
        let order = sites
        var queue = [start], seen = [start:start], i = 0
        while i < queue.count {
            let site = queue[i]
            for next in order where seen[next] == nil {
                if let a = sections[site], let b = sections[next],
                   swimming ? swimPortal(from:a,to:b) != nil : a.portal(to:b) != nil {
                    seen[next] = site
                    queue.append(next)
                }
            }
            i += 1
        }
        return seen
    }
    func route(from start: Site, to end: Site) -> [Site] {
        guard start != end else { return [] }
        let seen = parents(from:start,swimming:true)
        var path: [Site] = [], cursor = end
        while cursor != start {
            guard let previous = seen[cursor] else { return [] }
            path.append(cursor)
            cursor = previous
        }
        return path.reversed()
    }
    func removing(_ site: Site) -> Self? {
        guard site != .main, sections[site] != nil else { return nil }
        var copy = self
        copy.sections.removeValue(forKey:site)
        copy.homes = homes.filter { $0.value != site }
        copy.floors = floors.filter(copy.canPaint)
        return copy.isValid ? copy : nil
    }
    var isValid: Bool {
        guard sections[.main] == .starter, sections.values.allSatisfy(\.valid),
              homes.values.allSatisfy({ sections[$0] != nil }), floors.allSatisfy(canPaint) else { return false }
        let rooms = Array(sections.values)
        for i in rooms.indices where rooms.prefix(i).contains(where:rooms[i].overlaps) { return false }
        return parents(from:.main).count == sections.count
    }
}

private struct FloorTile: Hashable {
    let u, v: Int
    var center: CGPoint { CGPoint(x:Double(u)+0.5,y:Double(v)+0.5) }
}

extension Decoration {
    /// The couch back blocks through traffic. Its lower cushion, the
    /// beanbag and the bed all accept the same seated/climbing poses.
    var contactHeightPixels: Double {
        switch self {
        case .couch, .beanbag, .bed, .armchair, .nook, .tub: 12
        default: walkHeightPixels
        }
    }

    /// Height of the usable top or tallest solid part above the base in
    /// source pixels. Pip can take a step up to half his standing height.
    var walkHeightPixels: Double {
        switch self {
        case .carpet, .rug: 1
        case .stool: 8
        case .table: 14
        case .nightstand: 23
        case .tub: 17
        case .tv: 34
        case .hamper: 30
        case .armchair: 33
        case .nook: 42
        case .oyster: 10
        case .duck: 11
        case .bed, .beanbag: contactHeightPixels
        case .rock: 16
        case .camera: 18
        case .bubbler: 21
        case .plant: 24
        case .lamp: 27
        case .desk: 28
        case .couch: 30
        case .mirror: 34
        case .seaweed: 40
        case .ladder: 41
        case .fountain: 42
        case .bookshelf: 43
        }
    }
}

private struct WalkObject {
    static let pixel = Room.pixel/GlassFootprint.height
    static let body = 32*pixel
    let box: CGRect
    let base, pixels: Double
    var top: Double { base+pixels*Self.pixel }
    var tall: Bool { pixels > 16 }

    func distance(to p: CGPoint) -> Double {
        let dx = max(0,abs(p.x-box.midX)-box.width/2)
        let dy = max(0,abs(p.y-box.midY)-box.height/2)
        return hypot(dx,dy)
    }

    func stepHeight(at height: Double, distance: Double) -> Double {
        guard !tall, !obstructed, abs(base-height) < 1e-8 else { return 0 }
        let t = max(0,1-distance*Room.pixelsPerStep/5)
        return pixels*t*t*(3-2*t)
    }
    var obstructed = false

    func intersects(low: Double, high: Double) -> Bool {
        top > low+1e-8 && base < high+Self.body-1e-8
    }

    func blocks(low: Double, high: Double) -> Bool {
        // A short object on a different deck isn't a step at this height.
        (tall || obstructed || abs(base-low) > 1e-8) && intersects(low:low,high:high)
    }

    /// Fraction of the swim spent inside the footprint, to test height
    /// along a sloping approach to a landing on another deck.
    func crossing(_ a: CGPoint, _ b: CGPoint) -> ClosedRange<Double>? {
        var enter = 0.0, leave = 1.0
        for (start,end,lo,hi) in [(a.x,b.x,box.minX,box.maxX),(a.y,b.y,box.minY,box.maxY)] {
            if start == end {
                if start < lo || start > hi { return nil }
                continue
            }
            let first = (lo-start)/(end-start), last = (hi-start)/(end-start)
            enter = max(enter,min(first,last))
            leave = min(leave,max(first,last))
            if enter > leave { return nil }
        }
        return enter...leave
    }
}

extension Tank {
    func restingPose(for kind: Decoration) -> SpritePose {
        switch kind {
        case .bed, .rock, .rug: SpritePose(facing:flipped(kind) ? .left : .right,action:.sleep,frame:3)
        case .beanbag, .couch, .armchair, .stool, .nook, .tub: SpritePose(facing:flipped(kind) ? .right : .left,action:.sit,frame:3)
        default: SpritePose(facing:.down,action:.reach,frame:3)
        }
    }

    func restingCenter(for kind: Decoration) -> TankPoint {
        var p = point(kind)
        let site = plan.home(kind)
        let action = restingPose(for:kind).action
        p.height += kind.contactHeightPixels*WalkObject.pixel
        // A neighboring column may nick the middle of a seat. Prefer
        // the exact anchor, then try a slight shift on the same cushion.
        if action != .reach, let room = plan.sections[site] {
            let origin = room.gridPoint(p)
            let center = FloorPoint(site:site,point:p)
            if swimClearance(from:center,to:center,excluding:kind) != nil {
                for (u,v) in [(0.25,0.0),(-0.25,0.0),(0.0,0.25),(0.0,-0.25)] {
                    let q = room.floorPoint(CGPoint(x:origin.x+u,y:origin.y+v),height:p.height)
                    let shifted = FloorPoint(site:site,point:q)
                    if q.onDiamond && swimClearance(from:shifted,to:shifted,excluding:kind) == nil {
                        p = q
                        break
                    }
                }
            }
        }
        if action == .sit { p.height += 8*WalkObject.pixel }
        return p
    }

    /// Spawn and idle destinations use the same supports and headroom as
    /// pathfinding. Empty space inside stacked rooms has no virtual floor.
    func walkingSpots(in site: Site) -> [FloorPoint] {
        guard let room = plan.sections[site] else { return [] }
        let layout = plan
        var spots: [FloorPoint] = []
        let steps = Set(layout.floors.filter { $0.level == room.level }.map(\.step)).union([0])
        for step in steps.sorted() {
            let obstacles = walkObjects(level:room.level,above:FloorCell.height(step))
            for u in room.u..<room.u+room.side {
                for v in room.v..<room.v+room.side {
                    let tile = FloorCell(level:room.level,step:step,u:u,v:v)
                    guard layout.supportedTile(tile) else { continue }
                    let p = FloorTile(u:u,v:v).center
                    guard !obstacles.contains(where: {
                        $0.distance(to:p) == 0 && $0.blocks(low:tile.height,high:tile.height)
                    }) else { continue }
                    spots.append(FloorPoint(site:site,point:room.floorPoint(p,height:tile.height)))
                }
            }
        }
        return spots
    }

    /// Candidate standing points in source pixels relative to the prop base.
    /// A fully extended side hand reaches 16 pixels. The other two directions
    /// allow access when a wall or adjacent furniture blocks either side.
    func visitSpots(for kind: Decoration, supported: Bool = true) -> [FloorPoint] {
        if let link = attachments?[kind] { return visitSpots(for:link.host,supported:supported) }
        let site = plan.home(kind)
        guard let room = plan.sections[site] else { return [] }
        let base = point(kind), unit = Room.pixel/room.scale
        let side = flipped(kind) ? 1.0 : -1.0
        let rest = restingPose(for:kind).action
        var offsets: [(Double,Double)] = []
        if rest == .sleep || rest == .sit {
            offsets = [(side*12,12),(-side*12,12),(0,24),(side*16,-16),(0,0),
                       (side*24,0),(-side*24,0),(side*32,-12),(-side*32,-12)]
        } else {
            let drop = max(0,12-min(12,kind.contactHeightPixels*0.55))*2
            for d in [drop,8,16,24] {
                offsets += [(side*16,d),(-side*16,d)]
            }
            offsets += [(-11,24),(-4,-24),(0,30),(0,-30)]
        }
        // A rotated or off-grid piece may claim all the usual approach
        // points. Try just beyond each occupied edge before giving up.
        let obstacles = walkObjects(level:room.level,above:base.height)
        if let object = walkObject(kind,level:room.level) {
            let center = room.gridPoint(base)
            let margin = 0.25
            var box = object.box
            for other in obstacles where other.box.contains(center) && other.blocks(low:base.height,high:base.height) {
                box = box.union(other.box)
            }
            // An adjacent rock or lamp can block only the middle of a
            // couch edge. Also try one tile along it in either direction.
            let shifts: [Double] = rest == .reach ? [0] : [0,-1,1]
            for shift in shifts {
                let u = center.x+shift, v = center.y+shift
                for (x,y) in [(box.minX-margin,v),(box.maxX+margin,v),
                              (u,box.minY-margin),(u,box.maxY+margin)] {
                    let edge = room.floorPoint(CGPoint(x:x,y:y))
                    offsets.append(((edge.x-base.x)/unit,(edge.depth-base.depth)/unit))
                }
            }
        }
        var contact = restingCenter(for:kind)
        contact.height = base.height + kind.contactHeightPixels*WalkObject.pixel
        return offsets.compactMap { x,d in
            let p = TankPoint(base.x+x*unit,base.depth+d*unit,base.height)
            let foot = FloorPoint(site:site,point:p)
            guard supported ? plan.supports(foot) : p.onDiamond else { return nil }
            let grid = room.gridPoint(p)
            guard !obstacles.contains(where: {
                $0.distance(to:grid) == 0 && $0.blocks(low:p.height,high:p.height)
            }) else { return nil }
            if rest != .reach {
                // Check the entire climb and the reverse dismount. Settling
                // lowers the pose anchor, while the feet stay on the seat.
                var start = p
                start.height = supported ? p.height+stepLift(at:foot) : min(p.height,1-WalkObject.body)
                guard swimClearance(from:FloorPoint(site:site,point:start),
                                    to:FloorPoint(site:site,point:contact),excluding:kind) == nil else { return nil }
            }
            return foot
        }
    }

    private func walkObject(_ kind: Decoration, level: Int) -> WalkObject? {
        guard let room = plan.sections[plan.home(kind)] else { return nil }
        // A tall piece on a raised deck can project into the level above.
        // Express its whole column relative to the querying room.
        let base = point(kind).height+Double(room.level-level)
        guard base+kind.walkHeightPixels*WalkObject.pixel > 0, base < 1+WalkObject.body else { return nil }
        let p = room.gridPoint(point(kind)), size = kind.footprint
        let w = (flipped(kind) ? size.v : size.u)/Room.pixelsPerStep
        let h = (flipped(kind) ? size.u : size.v)/Room.pixelsPerStep
        // Reserve the union of touched grid columns as one rectangle.
        // A sliver over an edge counts, but floating point round-off does not.
        let x = floor(p.x-w/2+1e-8), y = floor(p.y-h/2+1e-8)
        let box = CGRect(x:x,y:y,width:ceil(p.x+w/2-1e-8)-x,height:ceil(p.y+h/2-1e-8)-y)
        return WalkObject(box:box,base:base,pixels:kind.walkHeightPixels)
    }

    /// A low top is usable only where the full standing sprite fits above
    /// it. Keep the actual solid's height for underwater and overhead swims.
    private func walkObjects(level: Int, above height: Double? = nil) -> [WalkObject] {
        var objects = placed.compactMap { walkObject($0,level:level) }
        if let height {
            // A deck is a zero-thickness ceiling. Test both the standing
            // body and the extra headroom needed to step onto low furniture.
            let limit = height+WalkObject.body+16*WalkObject.pixel
            for tile in plan.floors where tile.level == level && tile.height > height && tile.height < limit {
                let box = CGRect(x:tile.u,y:tile.v,width:1,height:1)
                objects.append(WalkObject(box:box,base:tile.height,pixels:0,obstructed:true))
            }
        }
        var result = objects
        for (index,low) in objects.enumerated() where !low.tall && !low.obstructed {
            if low.top+WalkObject.body > 1 && !plan.sections.values.contains(where:{ $0.level == level+1 }) {
                result[index].obstructed = true
                continue
            }
            func obstruct(_ area: CGRect) {
                let overlap = low.box.intersection(area)
                if !overlap.isEmpty {
                    result.append(WalkObject(box:overlap,base:low.base,pixels:low.pixels,obstructed:true))
                }
            }
            for upper in objects where upper.base >= low.base+WalkObject.body &&
                upper.base < low.top+WalkObject.body {
                obstruct(upper.box)
            }
            guard low.top+WalkObject.body > 1 else { continue }
            // An overlapping room above removes just that part of the roof.
            for u in Int(floor(low.box.minX))..<Int(ceil(low.box.maxX)) {
                for v in Int(floor(low.box.minY))..<Int(ceil(low.box.maxY)) {
                    if !plan.contains(FloorCell(level:level+1,step:0,u:u,v:v)) {
                        obstruct(CGRect(x:u,y:v,width:1,height:1))
                    }
                }
            }
        }
        return result
    }

    /// When lifted, draw Pip above the steps underfoot. A closer tall
    /// object can still hide him during that stride.
    func isStepping(on kind: Decoration, at foot: FloorPoint) -> Bool {
        guard let room = plan.sections[foot.site],
              let object = walkObject(kind,level:room.level) else { return false }
        let distance = object.distance(to:room.gridPoint(foot.point))
        return object.stepHeight(at:foot.point.height,distance:distance) > 0
    }

    /// Lift the feet independently of the route's support height. Start
    /// rising five source pixels before the edge and step down after it.
    func stepLift(at foot: FloorPoint) -> Double {
        guard let room = plan.sections[foot.site], plan.supports(foot) else { return 0 }
        let p = room.gridPoint(foot.point), height = foot.point.height
        var lift = 0.0, headroom = Double.infinity
        for object in walkObjects(level:room.level,above:height) {
            let distance = object.distance(to:p)
            if distance == 0 {
                if object.blocks(low:height,high:height) { return 0 }
                if object.base > height { headroom = min(headroom,object.base-height) }
            }
            lift = max(lift,object.stepHeight(at:height,distance:distance))
        }
        // The beveled approach starts outside the solid footprint.
        if lift > 0, height+lift*WalkObject.pixel+WalkObject.body > 1,
           !plan.contains(FloorCell(level:room.level+1,step:0,u:Int(floor(p.x)),v:Int(floor(p.y)))) {
            return 0
        }
        return min(lift*WalkObject.pixel,max(0,headroom-WalkObject.body))
    }

    /// Absolute foot height for clearing furniture between disconnected
    /// walking surfaces. Leave the ceiling check to the movement controller.
    func swimClearance(from: FloorPoint, to: FloorPoint, excluding host: Decoration? = nil) -> Double? {
        guard let start = plan.sections[from.site], let end = plan.sections[to.site],
              start.level == end.level else { return nil }
        let a = start.gridPoint(from.point), b = end.gridPoint(to.point)
        let rise = to.point.height-from.point.height
        var clearance: Double?
        // Unlike a grounded walk there is no step animation during a swim.
        // Even a duck or a low seat must be cleared by the whole body.
        for kind in placed where kind != host {
            guard let object = walkObject(kind,level:start.level),
                  let crossing = object.crossing(a,b) else { continue }
            let h0 = from.point.height+rise*crossing.lowerBound
            let h1 = from.point.height+rise*crossing.upperBound
            if object.intersects(low:min(h0,h1),high:max(h0,h1)) {
                clearance = max(clearance ?? 0,object.top+2*WalkObject.pixel)
            }
        }
        return clearance
    }

    /// Return the landing first, then a continuous walk at one height. Search
    /// from the tap so every candidate landing can actually reach the goal.
    func walkRoute(from: FloorPoint, to: FloorPoint) -> [FloorPoint]? {
        let layout = plan
        guard let source = layout.sections[from.site], let target = layout.sections[to.site],
              let step = FloorCell.step(at:to.point.height), layout.supports(to) else { return nil }
        let height = to.point.height
        var foot = from.point
        foot.height = height
        let landing = FloorPoint(site:from.site,point:foot)
        let sites = layout.sites.filter { layout.sections[$0]?.level == target.level }

        // In world grid units both the holes in this floor and the bases of
        // the furniture are axis-aligned, including across offset room joins.
        var blocks: [CGRect] = []
        for site in sites {
            guard let room = layout.sections[site] else { continue }
            // Combine each missing run into one rectangle. This also
            // prevents diagonal shortcuts over gaps in a painted walkway.
            for u in room.u..<room.u+room.side {
                var first: Int?
                for v in room.v...room.v+room.side {
                    let cell = FloorCell(level:room.level,step:step,u:u,v:v)
                    if v < room.v+room.side && !layout.supportedTile(cell) {
                        if first == nil { first = v }
                    } else if let start = first {
                        blocks.append(CGRect(x:u,y:start,width:1,height:v-start))
                        first = nil
                    }
                }
            }
        }
        for object in walkObjects(level:target.level,above:height) where object.blocks(low:height,high:height) {
            blocks.append(object.box)
        }
        func clear(_ a: CGPoint, _ b: CGPoint) -> Bool {
            // Separating axes of a segment and rectangle: x, y and the
            // segment normal. Reject even a shortcut grazing a hole's corner.
            let dx = b.x-a.x, dy = b.y-a.y
            // Feet can touch an edge at the start or end of the segment.
            let x0 = min(a.x,b.x)+abs(dx)*1e-8, x1 = max(a.x,b.x)-abs(dx)*1e-8
            let y0 = min(a.y,b.y)+abs(dy)*1e-8, y1 = max(a.y,b.y)-abs(dy)*1e-8
            for box in blocks {
                if x1 < box.minX || x0 > box.maxX || y1 < box.minY || y0 > box.maxY { continue }
                let offset = abs(dx*(box.midY-a.y)-dy*(box.midX-a.x))
                if 2*offset <= abs(dx)*box.height+abs(dy)*box.width { return false }
            }
            return true
        }

        let start = source.gridPoint(from.point), goal = target.gridPoint(to.point)
        if from.site == to.site, layout.supports(landing), clear(start,goal) {
            return landing == to ? [landing] : [landing,to]
        }

        var floor: [FloorTile:Site] = [:]
        var targets: [FloorTile] = []
        for site in sites {
            guard let room = layout.sections[site] else { continue }
            for u in room.u..<room.u+room.side {
                for v in room.v..<room.v+room.side {
                    let tile = FloorTile(u:u,v:v)
                    if clear(tile.center,tile.center) {
                        floor[tile] = site
                        if site == to.site { targets.append(tile) }
                    }
                }
            }
        }
        func closest(_ candidates: [FloorTile], in site: Site, to p: CGPoint,
                     visible: Bool = false) -> FloorTile? {
            var best: FloorTile?
            var distance = CGFloat.infinity
            for tile in candidates where floor[tile] == site {
                let c = tile.center, d = hypot(c.x-p.x,c.y-p.y)
                if d < distance && (!visible || clear(p,c)) { best = tile; distance = d }
            }
            return best
        }
        guard let end = closest(targets,in:to.site,to:goal,visible:true)
                ?? closest(targets,in:to.site,to:goal) else { return nil }
        var queue = [end], next = [end:end], i = 0
        while i < queue.count {
            let tile = queue[i]
            i += 1
            for (du,dv) in [(1,0),(0,1),(-1,0),(0,-1)] {
                let neighbor = FloorTile(u:tile.u+du,v:tile.v+dv)
                if floor[neighbor] != nil, next[neighbor] == nil, clear(tile.center,neighbor.center) {
                    next[neighbor] = tile
                    queue.append(neighbor)
                }
            }
        }

        let center = target.gridPoint(TankPoint(0,TankPoint.halfSpan))
        guard var tile = closest(queue,in:from.site,to:start,visible:true)
                ?? closest(queue,in:from.site,to:start) ?? closest(queue,in:to.site,to:center)
        else { return nil }
        var route: [FloorPoint] = []
        func append(_ p: FloorPoint) {
            guard route.last != p, let room = layout.sections[p.site] else { return }
            // A room is convex. Collapse tile steps only while the straight
            // segment stays clear of every obstacle and opening.
            while route.count >= 2, route[route.count-1].site == p.site,
                  route[route.count-2].site == p.site,
                  clear(room.gridPoint(route[route.count-2].point),room.gridPoint(p.point)) {
                route.removeLast()
            }
            if route.last != p { route.append(p) }
        }
        if floor[tile] == from.site, layout.supports(landing), clear(start,tile.center) {
            append(landing)
        }
        while let site = floor[tile], let room = layout.sections[site] {
            append(FloorPoint(site:site,point:room.floorPoint(tile.center,height:height)))
            guard tile != end, let step = next[tile], let other = floor[step] else { break }
            if site != other, let neighbor = layout.sections[other] {
                // Switch frames at one physical point on the shared edge.
                let edge = CGPoint(x:(tile.center.x+step.center.x)/2,y:(tile.center.y+step.center.y)/2)
                append(FloorPoint(site:site,point:room.floorPoint(edge,height:height)))
                append(FloorPoint(site:other,point:neighbor.floorPoint(edge,height:height)))
            }
            tile = step
        }
        if clear(end.center,goal) { append(to) }
        return route
    }
}

/// Combine perimeter segments on the integer grid before projecting them.
/// Partial joins cancel just the shared length, leaving clean outside edges.
struct GlassFootprint {
    struct Vertex: Hashable {
        let u, v: Int
        var x: Double { Double(u-v) * Room.unit }
        var y: Double { Double(u+v) * Room.unit / 2 }
    }
    private struct Edge: Hashable {
        let start, end: Vertex
        var reverse: Edge { Edge(start:end,end:start) }
    }
    static let height = 0.8
    let loops: [[Vertex]]

    /// Walls use the full footprint. For a floor or roof, skip every tile
    /// shared with the neighboring level before joining the exposed edges.
    init(_ plan: Habitat, level: Int = 0, subtracting neighbor: Int? = nil) {
        self.init { square in
            var covered = Set<Vertex>()
            if let neighbor {
                for room in plan.sections.values where room.level == neighbor {
                    for u in room.u..<room.u+room.side {
                        for v in room.v..<room.v+room.side { covered.insert(Vertex(u:u,v:v)) }
                    }
                }
            }
            for room in plan.sections.values where room.level == level {
                if covered.isEmpty {
                    square(room.u,room.v,room.side)
                } else {
                    for u in room.u..<room.u+room.side {
                        for v in room.v..<room.v+room.side where !covered.contains(Vertex(u:u,v:v)) {
                            square(u,v,1)
                        }
                    }
                }
            }
        }
    }

    /// Contour one painted plane, removing seams across room boundaries.
    init(cells: Set<FloorCell>) {
        self.init { square in
            for cell in cells { square(cell.u,cell.v,1) }
        }
    }

    private init(build: (_ square: (Int,Int,Int) -> Void) -> Void) {
        var edges = Set<Edge>()
        func edge(_ u: Int, _ v: Int, _ du: Int, _ dv: Int) {
            let e = Edge(start:Vertex(u:u,v:v),end:Vertex(u:u+du,v:v+dv))
            if edges.remove(e.reverse) == nil { edges.insert(e) }
        }
        func square(_ u: Int, _ v: Int, _ n: Int) {
            for k in 0..<n {
                edge(u+k,v,1,0)
                edge(u+n,v+k,0,1)
                edge(u+n-k,v+n,-1,0)
                edge(u,v+n-k,0,-1)
            }
        }
        build(square)

        var rings: [[Vertex]] = []
        while let first = edges.first {
            var ring = [Vertex]()
            var e = first
            // At a diagonal contact, follow the same empty quadrant. This
            // separates the inner and outer rings of a corner-touching hole.
            repeat {
                edges.remove(e)
                ring.append(e.start)
                let p = e.end, du = p.u-e.start.u, dv = p.v-e.start.v
                var next: Edge?
                for (x,y) in [(dv,-du),(du,dv),(-dv,du)] {
                    let candidate = Edge(start:p,end:Vertex(u:p.u+x,v:p.v+y))
                    if candidate == first || edges.contains(candidate) {
                        next = candidate
                        break
                    }
                }
                guard let next else { break }
                e = next
            } while e != first
            let corners = ring.indices.filter { i in
                let a = ring[(i+ring.count-1)%ring.count], b = ring[(i+1)%ring.count]
                return a.u != b.u && a.v != b.v
            }.map { ring[$0] }
            // Separate islands on this floor may meet at one vertex and
            // connect via another level. Split that figure eight into rings.
            var stack: [Vertex] = []
            var indices: [Vertex:Int] = [:]
            for vertex in corners {
                if let i = indices[vertex] {
                    rings.append(Array(stack[i...]))
                    while stack.count > i { indices[stack.removeLast()] = nil }
                }
                indices[vertex] = stack.count
                stack.append(vertex)
            }
            if stack.count >= 4 { rings.append(stack) }
        }
        loops = rings
    }
}

/// Unroll each physical wall loop independently. A runner can follow a
/// corner but never jumps between walls that merely overlap on screen.
struct WallPerimeter {
    static let width = 12
    static let height = 13
    private var rings: [[WallCell]] = []
    private var position: [WallCell:(ring:Int, index:Int)] = [:]

    init(_ plan: Habitat, level: Int) {
        for loop in GlassFootprint(plan,level:level).loops {
            var ring: [WallCell] = []
            for i in loop.indices {
                let a = loop[i], b = loop[(i+1)%loop.count]
                let du = (b.u-a.u).signum(), dv = (b.v-a.v).signum()
                for k in 0..<(abs(b.u-a.u)+abs(b.v-a.v)) {
                    let cell = WallCell(level:level,u:a.u+k*du+min(du,0),v:a.v+k*dv+min(dv,0),
                                        alongU:du != 0,front:du < 0 || dv > 0,row:0)
                    position[cell] = (rings.count,ring.count)
                    ring.append(cell)
                }
            }
            rings.append(ring)
        }
    }

    /// The center of the root is (0,0). The front half of a clockwise
    /// ring runs screen-left, so reverse columns when a vine turns onto it.
    func pixel(from root: WallCell, x: Int, y: Int) -> (cell:WallCell, index:Int)? {
        guard !root.isCeiling, (0..<WallCell.rows).contains(root.row),
              let start = position[root.neighbor(dx:0,dy:-root.row)] else { return nil }
        let ring = rings[start.ring]
        let left = Self.width/2+x
        let column = root.front ? Self.width-1-left : left
        let count = ring.count*Self.width
        let along = ((start.index*Self.width+column)%count+count)%count
        let target = ring[along/Self.width]
        let u = target.front ? Self.width-1-along%Self.width : along%Self.width
        let down = (WallCell.rows-1-root.row)*Self.height + Self.height/2+y
        guard (0..<(WallCell.rows*Self.height)).contains(down) else { return nil }
        let cell = target.neighbor(dx:0,dy:WallCell.rows-1-down/Self.height)
        return (cell,(down%Self.height)*Self.width+u)
    }

    /// Two adjacent art columns occupy one step of the 2:1 diagonal.
    /// Measure along the actual contour so a leaf straddling a corner
    /// keeps its shape when the slope reverses beneath it.
    func drop(from root: WallCell, x: Int) -> Int {
        guard let p = pixel(from:root,x:x,y:0) else { return 0 }
        func row(_ cell: WallCell, column: Int) -> Int {
            let step = cell.alongU ? column : Self.width-1-column
            return (cell.u+cell.v)*(Self.width/2)+step/2
        }
        return row(p.cell,column:p.index%Self.width) - row(root,column:Self.width/2)
    }
}

/// A single lens fits both the starter room and the complete floor plan.
/// The preview includes its whole travel range so sliding won't move the camera.
struct HabitatLens {
    let size: CGSize
    private(set) var plan: Habitat
    let radius: Double
    let origin: CGPoint
    // Adjacent levels share a plane regardless of their footprint or size.
    private static func elevation(_ level: Int) -> Double {
        Double(level) * GlassFootprint.height
    }
    func origin(for level: Int) -> CGPoint {
        CGPoint(x:origin.x,y:origin.y-Self.elevation(level)*radius)
    }

    init(_ size: CGSize, plan: Habitat, viewport: TankViewport = TankViewport(),
         building: Site? = nil, preview: Room? = nil, drawingBounds: CGRect? = nil) {
        // Fit and zoom in the clear area between the controls, but project
        // into the entire display so the scene continues behind the glass.
        let drawing = drawingBounds ?? CGRect(origin:.zero,size:size)
        self.size = drawing.size
        self.plan = plan
        var bounds = CGRect.null
        func include(_ room: Room) {
            let w = TankPoint.halfSpan * room.scale
            let h = (GlassFootprint.height+w)/2
            let y = room.y-Self.elevation(room.level)
            bounds = bounds.union(CGRect(x:room.x-w,y:y-h-0.04,width:2*w,height:2*h+0.16))
        }
        for room in plan.sections.values { include(room) }
        if let preview {
            include(preview)
            if let building, let source = plan.sections[building], source.level == preview.level {
                let face: Face
                if preview.u+preview.side == source.u { face = .upperLeft }
                else if preview.u == source.u+source.side { face = .lowerRight }
                else if preview.v+preview.side == source.v { face = .upperRight }
                else { face = .lowerLeft }
                include(source.attached(face,side:preview.side,offset:2-preview.side))
                include(source.attached(face,side:preview.side,offset:source.side-2))
            }
        }
        let canvas = viewport.referenceSize ?? size
        let padding = building == nil ? 0.09 * min(canvas.width,canvas.height) : 50.0
        let fitted = min((canvas.width-padding)/bounds.width,(canvas.height-padding)/bounds.height)
        let r = max(1,fitted) * viewport.zoom
        radius = r
        origin = CGPoint(x:size.width/2+canvas.width*viewport.x-bounds.midX*r-drawing.minX,
                         y:size.height/2+canvas.height*viewport.y-bounds.midY*r-drawing.minY)
    }

    /// Draw the proposed shell and every opening at commit coordinates.
    /// Keep the original lens for hit testing until the player taps Add.
    func includingPreview(_ room: Room?) -> Self {
        guard let room else { return self }
        var copy = self
        copy.plan.add(room)
        return copy
    }

    func center(_ site: Site) -> CGPoint {
        let room = plan.sections[site] ?? .starter
        let anchor = origin(for:room.level)
        return CGPoint(x:anchor.x+room.x*radius,y:anchor.y+room.y*radius)
    }
    func lens(_ site: Site) -> TankLens { previewLens(plan.sections[site] ?? .starter) }
    func previewLens(_ room: Room) -> TankLens {
        let anchor = origin(for:room.level)
        let c = CGPoint(x:anchor.x+room.x*radius,y:anchor.y+room.y*radius)
        return TankLens(size,center:c,radius:radius*room.scale,unit:radius)
    }
    func plus(_ from: Site, _ face: Face) -> CGPoint {
        let c = center(from)
        let w = lens(from).radius * TankPoint.halfSpan / 2
        let left = face == .upperLeft || face == .lowerLeft
        let back = face == .upperLeft || face == .upperRight
        return CGPoint(x:c.x+(left ? -1 : 1)*max(23,w),
                       y:c.y+radius*GlassFootprint.height/2+(back ? -1 : 1)*max(23,w/2))
    }

    /// Side joins cross at mid-height. Stacked joins use the same opening
    /// on the upper room's floor plane that the route planner chose.
    func portal(from: Site, to: Site) -> CGPoint {
        guard let a = plan.sections[from], let b = plan.sections[to],
              let p = plan.swimPortal(from:a,to:b) else { return center(from) }
        let anchor = origin(for:max(a.level,b.level))
        let drop = a.level == b.level ? 0 : GlassFootprint.height*radius/2
        return CGPoint(x:anchor.x+(p.x-p.y)*Room.unit*radius,
                       y:anchor.y+drop+(p.x+p.y)*Room.unit*radius/2)
    }

    /// Keep the entire placement plane selectable even when the join
    /// removes its glass. Projected planes on different levels can overlap.
    func nearest(_ pt: CGPoint, height: Double = 0) -> Site? {
        var nearest: Site?
        var distance = CGFloat.infinity
        for site in plan.sites.reversed() {
            let grid = lens(site)
            let c = grid.project(TankPoint(0,TankPoint.halfSpan,height))
            let dx = abs(pt.x-c.x), dy = abs(pt.y-c.y)
            guard dx+2*dy <= grid.radius*TankPoint.halfSpan else { continue }
            let d = dx*dx+dy*dy
            if d < distance {
                nearest = site
                distance = d
            }
        }
        return nearest
    }

    /// Preserve an out-of-bounds drag endpoint. The brush clips the
    /// rectangle to the level after combining both ends of the gesture.
    func floorCell(at pt: CGPoint, level: Int, step: Int) -> FloorCell? {
        guard FloorCell.steps.contains(step), let room = plan.sections.values.first(where:{ $0.level == level })
        else { return nil }
        let local = previewLens(room).onPlane(pt,height:FloorCell.height(step),clamp:false)
        let p = room.gridPoint(local)
        guard let u = Int(exactly:floor(p.x+1e-9)), let v = Int(exactly:floor(p.y+1e-9)) else { return nil }
        return FloorCell(level:level,step:step,u:u,v:v)
    }

    /// Highest drawn support wins. A virtual editor plane above open
    /// water cannot receive a walking tap.
    func floorHit(_ pt: CGPoint) -> FloorPoint? {
        let sites = plan.sites
        for level in plan.levels.reversed() {
            let rooms = sites.filter { plan.sections[$0]?.level == level }
            var steps: Set<Int> = [0]
            for cell in plan.floors where cell.level == level { steps.insert(cell.step) }
            for step in steps.sorted(by:>) {
                for site in rooms {
                    let p = lens(site).onPlane(pt,height:FloorCell.height(step),clamp:false)
                    let hit = FloorPoint(site:site,point:p)
                    if plan.supports(hit) { return hit }
                }
            }
        }
        return nil
    }
}
