import Foundation
import CoreGraphics

/// A stable key for saves, furniture and pinned cameras. Legacy keys were
/// lattice coordinates. Geometry always comes from the associated Room.
struct Site: Hashable, Codable {
    var u: Int
    var v: Int
    static let main = Site(u:0,v:0)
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
    fileprivate func portal(to b: Room) -> CGRect? {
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
}

struct Habitat: Codable, Equatable {
    private(set) var sections: [Site:Room] = [.main:.starter]
    var homes: [Decoration:Site] = [:]
    init() {}

    private enum Legacy: String, Decodable { case room, tunnel, alcove }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        homes = try c.decode([Decoration:Site].self,forKey:.homes)
        if let rooms = try? c.decode([Site:Room].self,forKey:.sections) {
            sections = rooms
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
        let scale = Double(room.side) / (2*TankPoint.halfSpan)
        let u = Double(room.u) + (point.depth+point.x)*scale
        let v = Double(room.v) + (point.depth-point.x)*scale
        for lower in sections.values where lower.level == room.level-1 {
            if let area = room.portal(to:lower), area.minX <= u, u <= area.maxX,
               area.minY <= v, v <= area.maxY { return false }
        }
        return true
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

    private func parents(from start: Site) -> [Site:Site] {
        guard sections[start] != nil else { return [:] }
        let order = sites
        var queue = [start], seen = [start:start], i = 0
        while i < queue.count {
            let site = queue[i]
            for next in order where seen[next] == nil {
                if let a = sections[site], let b = sections[next], a.portal(to:b) != nil {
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
        let seen = parents(from:start)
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
        return copy.isValid ? copy : nil
    }
    var isValid: Bool {
        guard sections[.main] == .starter, sections.values.allSatisfy(\.valid),
              homes.values.allSatisfy({ sections[$0] != nil }) else { return false }
        let rooms = Array(sections.values)
        for i in rooms.indices where rooms.prefix(i).contains(where:rooms[i].overlaps) { return false }
        return parents(from:.main).count == sections.count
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
         building: Site? = nil, preview: Room? = nil) {
        self.size = size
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
        let padding = building == nil ? 0.09 * min(size.width,size.height) : 50.0
        let fitted = min((size.width-padding)/bounds.width,(size.height-padding)/bounds.height)
        let r = max(1,fitted) * viewport.zoom
        radius = r
        origin = CGPoint(x:size.width*(0.5+viewport.x)-bounds.midX*r,
                         y:size.height*(0.5+viewport.y)-bounds.midY*r)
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

    /// Side joins cross at mid-height. Stacked joins cross at the center
    /// of the shared area on the upper room's floor plane.
    func portal(from: Site, to: Site) -> CGPoint {
        guard let a = plan.sections[from], let b = plan.sections[to],
              let p = a.portal(to:b) else { return center(from) }
        let anchor = origin(for:max(a.level,b.level))
        let drop = a.level == b.level ? 0 : GlassFootprint.height*radius/2
        return CGPoint(x:anchor.x+(p.midX-p.midY)*Room.unit*radius,
                       y:anchor.y+drop+(p.midX+p.midY)*Room.unit*radius/2)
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
}
