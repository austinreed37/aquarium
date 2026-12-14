import Foundation
import CoreGraphics

/// Run separately from TankChecks with Shared/{Tank,Habitat,Appearance,WardrobePixels}.swift.
@main
struct GeometryChecks {
    struct Legacy: Encodable {
        var sections: [Site:String]
        var homes: [Decoration:Site]
    }

    static func verify(_ plan: Habitat) {
        precondition(plan.isValid)
        for level in plan.levels {
            verifyFootprint(plan,level)
            if plan.levels.count > 1 {
                verifyFootprint(plan,level,subtracting:level-1)
                verifyFootprint(plan,level,subtracting:level+1)
            }
        }
        verifyProjection(plan)
    }

    static func footprint(_ room: Room) -> CGRect {
        CGRect(x:room.u,y:room.v,width:room.side,height:room.side)
    }

    static func verifyFootprint(_ plan: Habitat, _ level: Int, subtracting neighbor: Int? = nil) {
        let rings = GlassFootprint(plan,level:level,subtracting:neighbor).loops
        var twiceArea = 0
        let path = CGMutablePath()
        for ring in rings {
            precondition(ring.count >= 4 && Set(ring).count == ring.count)
            path.addLines(between:ring.map { CGPoint(x:$0.u,y:$0.v) })
            path.closeSubpath()
            for i in ring.indices {
                let a = ring[i], b = ring[(i+1) % ring.count]
                precondition((a.u == b.u) != (a.v == b.v))
                twiceArea += a.u*b.v-a.v*b.u
            }
        }
        let rooms = plan.sections.values.filter { $0.level == level }
        var area = rooms.reduce(0) { $0 + $1.side*$1.side }
        if let neighbor {
            // Sample every tile so an opening of the right size in the wrong
            // location cannot pass merely by preserving the total area.
            let other = plan.sections.values.filter { $0.level == neighbor }.map(footprint)
            for room in rooms {
                let step = TankPoint.halfSpan / Double(room.side)
                for u in 0..<room.side {
                    for v in 0..<room.side {
                        let p = CGPoint(x:Double(room.u+u)+0.5,y:Double(room.v+v)+0.5)
                        let exposed = !other.contains { $0.contains(p) }
                        if !exposed { area -= 1 }
                        precondition(path.contains(p) == exposed)
                        if neighbor == level-1 {
                            let local = TankPoint(Double(u-v)*step,Double(u+v+1)*step)
                            precondition(plan.hasFloor(in:room,at:local) == exposed)
                        }
                    }
                }
            }
        }
        precondition(twiceArea == 2 * area)
        if area == 0 { precondition(rings.isEmpty) }
    }

    // Check all pairs, including secondary contacts that aren't on a shortest route.
    static func verifyJoins(_ map: HabitatLens) {
        let sites = map.plan.sites
        for (i,upper) in sites.enumerated() {
            let a = map.plan.sections[upper]!
            for lower in sites.dropFirst(i+1) {
                let b = map.plan.sections[lower]!
                guard a.level != b.level else { continue }
                let overlap = footprint(a).intersection(footprint(b))
                let connected = a.level == b.level+1 && !overlap.isEmpty
                precondition((map.plan.route(from:upper,to:lower) == [lower]) == connected)
                guard connected else { continue }
                let point = map.portal(from:upper,to:lower)
                precondition(point == map.portal(from:lower,to:upper))
                // Project the overlap center through each room's local camera.
                for (site,room,height) in [(upper,a,0.0),(lower,b,1.0)] {
                    let step = TankPoint.halfSpan / Double(room.side)
                    let u = (overlap.midX - Double(room.u))*step
                    let v = (overlap.midY - Double(room.v))*step
                    let expected = map.lens(site).project(TankPoint(u-v,u+v,height))
                    precondition(hypot(expected.x-point.x,expected.y-point.y) < 0.0001)
                }
            }
        }
    }

    static func verifyProjection(_ plan: Habitat) {
        let lens = HabitatLens(CGSize(width:390,height:550),plan:plan)
        verifyJoins(lens)
        for key in plan.sites {
            let local = lens.lens(key)
            let footprint = local.project(TankPoint(0,TankPoint.halfSpan))
            precondition(lens.nearest(footprint) == key)
            let path = plan.route(from:.main,to:key)
            precondition(key == .main || path.last == key)
            var p = Site.main
            for q in path {
                let portal = lens.portal(from:p,to:q)
                precondition(portal == lens.portal(from:q,to:p))
                if plan.sections[p]?.level != plan.sections[q]?.level {
                    precondition(abs(plan.sections[p]!.level-plan.sections[q]!.level) == 1)
                    p = q
                    continue
                }
                for site in [p,q] {
                    let c = lens.center(site)
                    let delta = abs(portal.x-c.x) + 2*abs(portal.y-c.y)
                    precondition(abs(delta-lens.lens(site).radius*TankPoint.halfSpan) < 0.0001)
                }
                p = q
            }
        }
    }

    static func main() throws {
        let size = CGSize(width:380,height:480)
        var cases = 0
        for face in Face.allCases {
            for side in Room.sizes {
                let empty = Habitat()
                let offsets = empty.offsets(from:.main,face:face,side:side)
                precondition(offsets == Array((2-side)...6))
                var origin: CGPoint?
                for offset in offsets {
                    var plan = empty
                    let room = plan.proposal(from:.main,face:face,side:side,offset:offset)!
                    let lens = HabitatLens(size,plan:plan,building:.main,preview:room)
                    if let origin { precondition(hypot(origin.x-lens.origin.x,origin.y-lens.origin.y) < 0.0001) }
                    origin = lens.origin
                    let id = plan.add(room)!
                    precondition(plan.add(room) == nil)
                    precondition(plan.removing(id) == empty)
                    verify(plan)
                    let data = try JSONEncoder().encode(plan)
                    let decoded = try JSONDecoder().decode(Habitat.self,from:data)
                    precondition(decoded == plan)
                    cases += 1
                }
            }
        }
        var plan = Habitat()
        precondition(plan.add(Room(u:8,v:8,side:8)) == nil)
        precondition(plan.add(Room(u:7,v:1,side:8)) == nil)
        precondition(plan.add(Room(u:8,v:0,side:2)) == nil)
        let ids = [(1,0),(2,0),(2,1),(2,2),(1,2),(0,2),(0,1)]
        for (u,v) in ids {
            let id = plan.add(Room(u:u*8,v:v*8,side:8))
            precondition(id != nil)
            verify(plan)
        }
        precondition(GlassFootprint(plan).loops.count == 2)
        // The courtyard and the exterior meet at a single corner.
        let diagonal = plan.removing(Site(u:16,v:16))!
        for _ in 0..<100 {
            verify(diagonal)
            precondition(GlassFootprint(diagonal).loops.count == 2)
        }
        plan.add(Room(u:8,v:8,side:8))
        let solid = GlassFootprint(plan)
        precondition(solid.loops.count == 1 && solid.loops[0].count == 4)
        verify(plan)

        let tunnel = Site(u:1,v:0), room = Site(u:1,v:1), end = Site(u:1,v:2), leaf = Site(u:-1,v:0)
        let legacy = Legacy(sections:[.main:"room",tunnel:"tunnel",room:"room",end:"alcove",leaf:"tunnel"],homes:[.desk:end])
        let old = try JSONEncoder().encode(legacy)
        let migrated = try JSONDecoder().decode(Habitat.self,from:old)
        verify(migrated)
        precondition(migrated.route(from:.main,to:end) == [tunnel,room,end])
        precondition(migrated.home(.desk) == end)
        precondition(migrated.sections[end]?.side == 5 && migrated.sections[leaf]?.side == 4)
        precondition(migrated.removing(tunnel) == nil)
        precondition(migrated.removing(end)?.home(.desk) == .main)
        let oldCell = try JSONDecoder().decode(Room.self,from:Data(#"{"u":0,"v":0,"side":8}"#.utf8))
        precondition(oldCell == .starter)
        for delta in [-1,1] {
            for side in Room.sizes {
                var stack = Habitat()
                let preview = stack.vertical(from:.main,delta:delta,side:side)!
                let previewMap = HabitatLens(size,plan:stack,building:.main,preview:preview)
                let upstairs = stack.add(preview)!
                let confirmed = HabitatLens(size,plan:stack,building:.main)
                let shown = previewMap.includingPreview(preview)
                precondition(previewMap.plan == Habitat() && shown.plan == stack)
                verifyJoins(shown)
                verify(stack)
                precondition(shown.portal(from:.main,to:upstairs) == confirmed.portal(from:.main,to:upstairs))
                precondition(previewMap.previewLens(preview).corner == confirmed.lens(upstairs).corner)
                precondition(confirmed.center(upstairs).x == confirmed.center(.main).x)
                precondition((confirmed.center(.main).y-confirmed.center(upstairs).y)*Double(delta) > 0)
                precondition(stack.vertical(from:.main,delta:delta,side:side) == nil)
                let sideRoom = stack.proposal(from:upstairs,face:.lowerRight,side:side,offset:0)!
                precondition(sideRoom.level == delta)
                stack.add(sideRoom)
                verify(stack)
            }
        }
        // Two 12 × 12 virtual grids overlap on screen. Pick the closest grid
        // on each side of the bisector at both default and raised heights.
        var wide = Habitat()
        let first = wide.add(wide.vertical(from:.main,delta:1,side:12)!)!
        let second = wide.add(wide.vertical(from:first,delta:1,side:12)!)!
        verify(wide)
        precondition(GlassFootprint(wide,level:1,subtracting:0).loops.count == 2)
        let grids = HabitatLens(size,plan:wide)
        for h in [0.0,0.65] {
            let a = grids.lens(first).project(TankPoint(0,TankPoint.halfSpan,h))
            let b = grids.lens(second).project(TankPoint(0,TankPoint.halfSpan,h))
            let middle = (a.y+b.y)/2
            precondition(grids.nearest(CGPoint(x:a.x,y:middle+1),height:h) == first)
            precondition(grids.nearest(CGPoint(x:a.x,y:middle-1),height:h) == second)
        }
        // The 1 × 3 overlap is centered at (7.5, 3.5), away from the average
        // of the room centers. Its neighbor touches the home only at an edge.
        var offset = Habitat()
        let narrow = offset.add(Room(u:7,v:2,side:3,level:1))!
        let adjacent = offset.add(Room(u:8,v:5,side:3,level:1))!
        precondition(offset.route(from:.main,to:adjacent) == [narrow,adjacent])
        verify(offset)
        var stack = Habitat()
        precondition(stack.vertical(from:.main,delta:0,side:8) == nil)
        precondition(stack.vertical(from:.main,delta:2,side:8) == nil)
        precondition(stack.add(Room(u:0,v:0,side:8,level:2)) == nil)
        precondition(stack.add(Room(u:8,v:0,side:8,level:1)) == nil)
        let top = stack.add(stack.vertical(from:.main,delta:1,side:8)!)!
        let basement = stack.add(stack.vertical(from:.main,delta:-1,side:8)!)!
        let attic = stack.add(stack.vertical(from:top,delta:1,side:6)!)!
        precondition(stack.levels == [-1,0,1,2])
        precondition(stack.route(from:basement,to:attic) == [.main,top,attic])
        precondition(stack.removing(top) == nil && stack.removing(basement) != nil)
        let map = HabitatLens(size,plan:stack)
        precondition(map.origin(for:0) == map.origin)
        precondition(map.origin(for:1).y < map.origin.y && map.origin.y < map.origin(for:-1).y)
        let data = try JSONEncoder().encode(stack)
        let restored = try JSONDecoder().decode(Habitat.self,from:data)
        precondition(restored == stack)
        verify(restored)
        // Two disconnected islands with a common corner can join via a lower room.
        var islands = Habitat()
        islands.add(Room(u:0,v:0,side:4,level:1))
        islands.add(Room(u:4,v:4,side:4,level:1))
        verify(islands)
        precondition(GlassFootprint(islands,level:1).loops.count == 2)
        print("Checked \(cases) face attachments, 20 vertical sizes and directions, open joins, exposed surfaces, virtual grids, routes, loops, previews and saves.")
    }
}
