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

    static func checkWalks() {
        let size = CGSize(width:390,height:550)
        var tank = Tank()
        tank.positions = [:]
        func foot(_ site: Site, _ u: Double, _ v: Double) -> FloorPoint {
            let step = TankPoint.halfSpan/Double(tank.plan.sections[site]!.side)
            return FloorPoint(site:site,point:TankPoint((u-v)*step,(u+v)*step))
        }
        let a = foot(.main,1.3,4), b = foot(.main,7.2,4)
        precondition(tank.walkRoute(from:a,to:b) == [a,b])
        tank.positions[.carpet] = foot(.main,4,4).point
        tank.positions[.bookshelf] = foot(.main,4,5.5).point
        tank.facing = [.bookshelf:false]
        precondition(tank.walkRoute(from:a,to:b) == [a,b])
        tank.facing = [.bookshelf:true]
        let around = tank.walkRoute(from:a,to:b)!
        precondition(around.count > 2 && around.first == a && around.last == b)
        let blocked = foot(.main,4,5)
        precondition(tank.walkRoute(from:a,to:blocked)!.last != blocked)
        tank.positions[.bookshelf]?.height = 0.5
        precondition(tank.walkRoute(from:a,to:b) == [a,b])

        let side = tank.plan.add(Room(u:8,v:6,side:3))!
        let across = foot(side,1.4,1.9)
        let route = tank.walkRoute(from:a,to:across)!
        precondition(route.first == a && route.last == across)
        let map = HabitatLens(size,plan:tank.plan)
        let i = route.firstIndex { $0.site == side }!
        let p = map.lens(.main).project(route[i-1].point)
        let q = map.lens(side).project(route[i].point)
        precondition(hypot(p.x-q.x,p.y-q.y) < 1e-8)

        // The upper room is an annulus. Its virtual center is open water.
        tank.plan = Habitat()
        let ledge = tank.plan.add(Room(u:-2,v:-2,side:12,level:1))!
        let left = foot(ledge,1,6), right = foot(ledge,11,6), hole = foot(ledge,6,6)
        precondition(tank.walkRoute(from:left,to:hole) == nil)
        let detour = tank.walkRoute(from:left,to:right)!
        precondition(detour.count > 2 && detour.first == left && detour.last == right)
        for (start,end) in zip(detour,detour.dropFirst()) {
            for j in 0...100 {
                let t = Double(j)/100
                let x = start.point.x*(1-t)+end.point.x*t
                let depth = start.point.depth*(1-t)+end.point.depth*t
                precondition(tank.plan.hasFloor(in:tank.plan.sections[ledge]!,at:TankPoint(x,depth)))
            }
        }
        let landing = tank.walkRoute(from:a,to:right)!
        precondition(landing.first?.site == ledge && landing.last == right && landing.count > 1)
        for zoom in [0.7,1,3] {
            var viewport = TankViewport()
            viewport.resize(to:zoom)
            let view = HabitatLens(size,plan:tank.plan,viewport:viewport)
            let lens = view.lens(ledge)
            precondition(view.floorHit(lens.project(hole.point)) == nil)
            for pt in [left,right,foot(ledge,0,0)] {
                let hit = view.floorHit(lens.project(pt.point))!
                precondition(hit.site == ledge && abs(hit.point.x-pt.point.x) < 1e-8)
                precondition(abs(hit.point.depth-pt.point.depth) < 1e-8)
            }
        }
        // A painted bridge at the level boundary fills just the opening.
        // The preexisting glass ledges at either end stay untouched.
        let bridge = tank.plan.floorPatch(from:FloorCell(level:1,step:0,u:12,v:4),
                                          through:FloorCell(level:1,step:0,u:-12,v:3))
        precondition(bridge.count == 16)
        tank.plan.floors = bridge
        precondition(tank.plan.supports(hole) && !tank.plan.hasFloor(in:tank.plan.sections[ledge]!,at:hole.point))
        precondition(tank.walkRoute(from:left,to:right) == [left,right])
        precondition(tank.plan.removing(ledge) == Habitat())

        // A corner touch cannot support a step, even when Pip can swim
        // through the water below to reach the second island.
        tank.plan = Habitat()
        let west = tank.plan.add(Room(u:-3,v:1,side:5,level:1))!
        let south = tank.plan.add(Room(u:2,v:6,side:5,level:1))!
        let islands = tank.walkRoute(from:foot(west,1,2),to:foot(south,2,4))!
        precondition(islands.allSatisfy { $0.site == south })
    }

    static func checkPaintedFloors() throws {
        var tank = Tank()
        func cell(_ u: Int, _ v: Int, _ step: Int = 10) -> FloorCell {
            FloorCell(level:0,step:step,u:u,v:v)
        }
        func foot(_ u: Double, _ v: Double, _ step: Int = 10, _ site: Site = .main) -> FloorPoint {
            let p = tank.plan.sections[site]!.floorPoint(CGPoint(x:u,y:v),height:FloorCell.height(step))
            return FloorPoint(site:site,point:p)
        }
        let size = CGSize(width:390,height:550)
        let center = foot(4.5,4.5)
        precondition(!tank.plan.supports(center))
        precondition(tank.plan.floorPatch(from:cell(0,0,0),through:cell(7,7,0)).isEmpty)
        precondition(tank.plan.floorPatch(from:cell(0,0,16),through:cell(7,7,16)).isEmpty)
        tank.plan.floors = tank.plan.floorPatch(from:cell(8,8),through:cell(-2,-3))
        precondition(tank.plan.floors.count == 64 && tank.plan.isValid)
        let data = try JSONEncoder().encode(tank)
        precondition(Tank.decode(data)?.plan == tank.plan)
        var bad = tank.plan
        bad.floors.insert(cell(8,8))
        precondition(!bad.isValid)
        let recovered = try JSONDecoder().decode(Habitat.self,from:JSONEncoder().encode(bad))
        precondition(recovered == tank.plan)

        for zoom in [0.7,1.0,3.0] {
            var viewport = TankViewport()
            viewport.resize(to:zoom)
            let map = HabitatLens(size,plan:tank.plan,viewport:viewport)
            let p = map.lens(.main).project(center.point)
            precondition(map.floorCell(at:p,level:0,step:10) == cell(4,4))
            precondition(map.floorHit(p)?.point.height == 0.5)
            let outside = map.lens(.main).project(foot(-2.5,1.5).point)
            precondition(map.floorCell(at:outside,level:0,step:10) == cell(-3,1))
        }

        // The same horizontal position is a safe landing when changing
        // height. Furniture entirely below this plane leaves it clear.
        let a = foot(0.5,4.5), b = foot(7.5,4.5)
        precondition(tank.walkRoute(from:foot(0.5,4.5,0),to:b) == [a,b])
        tank.positions[.bookshelf] = center.point
        precondition(tank.walkRoute(from:a,to:b)!.count > 2)
        tank.positions[.bookshelf]?.height = 0
        precondition(tank.walkRoute(from:a,to:b) == [a,b])
        let hole = tank.plan.floorPatch(from:cell(2,2),through:cell(5,5))
        tank.plan.floors.subtract(hole)
        precondition(GlassFootprint(cells:tank.plan.floors).loops.count == 2)
        precondition(!tank.plan.supports(center) && tank.walkRoute(from:a,to:center) == nil)
        let around = tank.walkRoute(from:a,to:b)!
        precondition(around.first == a && around.last == b && around.count > 2)
        for (p,q) in zip(around,around.dropFirst()) {
            for i in 0...100 {
                let t = Double(i)/100
                let x = p.point.x*(1-t)+q.point.x*t, d = p.point.depth*(1-t)+q.point.depth*t
                precondition(tank.plan.supports(FloorPoint(site:.main,point:TankPoint(x,d,0.5))))
            }
        }
        let next = tank.plan.add(Room(u:8,v:3,side:3))!
        tank.plan.floors = tank.plan.floorPatch(from:cell(0,4),through:cell(12,4))
        let shape = GlassFootprint(cells:tank.plan.floors)
        precondition(shape.loops.count == 1 && shape.loops[0].count == 4)
        let goal = foot(10.2,4.5,10,next)
        let across = tank.walkRoute(from:a,to:goal)!
        precondition(across.first == a && across.last == goal && across.allSatisfy(tank.plan.supports))
        precondition(across.allSatisfy { $0.point.height == 0.5 })
        let edge = foot(5.5,5)
        precondition(tank.walkRoute(from:a,to:edge)?.last == edge)
        precondition(tank.plan.removing(next)?.floors.count == 8)
        tank.plan.floors.remove(cell(6,4))
        let separate = tank.walkRoute(from:a,to:goal)!
        precondition(separate.first != a && separate.last == goal && separate.allSatisfy(tank.plan.supports))
    }

    static func checkOccupiedColumns() {
        var tank = Tank()
        func foot(_ u: Double, _ v: Double, _ height: Double = 0) -> FloorPoint {
            FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:u,y:v),height:height))
        }
        // The rotated footprint touches the far column even where the
        // center of that column lies outside the original art rectangle.
        tank.positions = [.bookshelf:foot(4.2,4.5).point]
        for flip in [false,true] {
            tank.facing = [.bookshelf:flip]
            let edge = flip ? foot(4.5,6.5) : foot(2.5,4.5)
            let outside = flip ? foot(2.5,4.5) : foot(4.5,6.5)
            precondition(tank.walkRoute(from:edge,to:edge)?.last != edge)
            precondition(tank.swimClearance(from:edge,to:edge) != nil)
            precondition(tank.walkRoute(from:outside,to:outside) == [outside])
            precondition(tank.swimClearance(from:outside,to:outside) == nil)
        }
        tank.positions = [.duck:foot(4.5,4.5,0.2).point]
        let center = foot(4.5,4.5)
        precondition(!tank.walkingSpots(in:.main).contains(center))
        precondition(tank.swimClearance(from:foot(2,4.5,0.4),to:foot(7,4.5)) != nil)
        let upstairs = tank.plan.add(Room(u:0,v:0,side:8,level:1))!
        tank.plan.floors = [FloorCell(level:1,step:0,u:4,v:4)]
        tank.positions = [.bookshelf:foot(4.5,4.5,0.75).point]
        precondition(tank.walkingSpots(in:upstairs).isEmpty)
        let landing = FloorPoint(site:upstairs,point:center.point)
        precondition(tank.swimClearance(from:landing,to:landing) != nil)
    }

    static func checkSteps() {
        var tank = Tank()
        tank.positions = [:]
        let pixel = Room.pixel/GlassFootprint.height
        func foot(_ u: Double, _ height: Double = 0.25) -> FloorPoint {
            FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:u,y:4.5),height:height))
        }
        let a = foot(0.5), b = foot(7.5), middle = foot(4)
        let start = FloorCell(level:0,step:5,u:0,v:4), end = FloorCell(level:0,step:5,u:7,v:4)
        precondition(tank.plan.contains(start))
        precondition(!tank.plan.contains(FloorCell(level:1,step:5,u:0,v:4)))
        precondition(!tank.plan.contains(FloorCell(level:0,step:5,u:8,v:4)))
        tank.plan.floors = tank.plan.floorPatch(from:start,through:end)
        for kind in [Decoration.carpet,.oyster,.duck,.bed,.beanbag,.rock] {
            tank.positions[kind] = middle.point
            precondition(tank.walkRoute(from:a,to:b) == [a,b])
            precondition(abs(tank.stepLift(at:middle)-kind.walkHeightPixels*pixel) < 1e-8)
            precondition(tank.swimClearance(from:a,to:b) != nil)
        }
        precondition(tank.stepLift(at:a) == 0 && tank.stepLift(at:b) == 0)
        precondition(tank.stepLift(at:foot(4,0)) == 0)
        // Retarget in mid-step without baking the lift into a floor height.
        tank.positions = [.rock:middle.point]
        tank.facing = [.rock:false]
        let halfway = foot(2-2.5/Room.pixelsPerStep)
        precondition(abs(tank.stepLift(at:halfway)-8*pixel) < 1e-8)
        precondition(tank.walkRoute(from:halfway,to:a) == [halfway,a])

        // A tall shelf wins even though a low object overlaps it.
        // Across this one-cell walkway the only landing is on the far side.
        tank.positions[.bookshelf] = middle.point
        tank.facing = [.bookshelf:true]
        let route = tank.walkRoute(from:a,to:b)!
        precondition(tank.stepLift(at:middle) == 0)
        precondition(route.first != a && route.last == b && route.allSatisfy(tank.plan.supports))
        let required = tank.swimClearance(from:a,to:route[0])!
        precondition(abs(required-(0.25+45*pixel)) < 1e-8)
        precondition(tank.swimClearance(from:route[0],to:a) == required)
        precondition(tank.swimClearance(from:route[0],to:b) == nil)

        // A shelf one deck higher still intersects Pip's head. Leave
        // unreachable clearance above the roof visible to the controller.
        tank.positions[.bookshelf]?.height = 0.4
        precondition(tank.walkRoute(from:a,to:b)!.first != a)
        precondition(tank.swimClearance(from:a,to:b)! > 0.4)
        tank.positions[.bookshelf]?.height = 0.75
        precondition(tank.walkRoute(from:a,to:b) == [a,b])
        // A foot-level swim would still intersect the rock, even though
        // a walker can step onto it and fit beneath the raised shelf.
        precondition(tank.swimClearance(from:a,to:b) != nil)
        tank.positions.removeValue(forKey:.rock)
        precondition(tank.swimClearance(from:a,to:b) == nil)
        precondition(tank.swimClearance(from:foot(0.5,0.75),to:foot(7.5,0.75))! > 1)

        // Even a small duck on a raised deck can leave too little room
        // to stand on a rock below. Only their common footprint closes.
        let left = foot(0.5,0), right = foot(7.5,0)
        // Remove the 25% walkway from the preceding fixture. It would
        // already be too low to walk under without any furniture.
        tank.plan.floors = []
        for overhead in [Decoration.bookshelf,.duck] {
            tank.positions = [.rock:foot(4,0).point,overhead:foot(4,0.4).point]
            tank.facing = [.rock:false,overhead:true]
            precondition(tank.stepLift(at:foot(4,0)) == 0)
            precondition(tank.stepLift(at:foot(3,0)) == 16*pixel)
            let detour = tank.walkRoute(from:left,to:right)!
            precondition(detour.first == left && detour.last == right && detour.count > 2)
            precondition(tank.swimClearance(from:left,to:right) != nil)
            tank.positions[overhead]?.height = 0.5
            precondition(tank.walkRoute(from:left,to:right) == [left,right])
            precondition(tank.stepLift(at:foot(4,0)) == 16*pixel)
        }

        // Preserve a flat high walk, but never lift Pip onto a rock through
        // a closed roof. Stacking another room above restores clearance.
        tank.positions = [:]
        tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:0,step:15,u:0,v:0),
                                                through:FloorCell(level:0,step:15,u:7,v:7))
        let highA = foot(0.5,0.75), highB = foot(7.5,0.75), highRock = foot(4,0.75)
        precondition(tank.walkRoute(from:highA,to:highB) == [highA,highB])
        tank.positions[.rock] = highRock.point
        precondition(tank.stepLift(at:highRock) == 0)
        precondition(tank.walkRoute(from:highA,to:highB)!.count > 2)
        precondition(tank.swimClearance(from:highA,to:highB) != nil)
        tank.plan.add(Room(u:0,v:0,side:8,level:1))
        precondition(tank.walkRoute(from:highA,to:highB) == [highA,highB])
        precondition(tank.stepLift(at:highRock) == 16*pixel)
    }

    static func checkDeckClearance() throws {
        var tank = Tank()
        tank.positions = [:]
        func foot(_ u: Double) -> FloorPoint {
            FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:u,y:3.5)))
        }
        let start = foot(1.5), middle = foot(3.5), end = foot(6.5)
        tank.plan.floors = [FloorCell(level:0,step:1,u:3,v:3)]
        precondition(tank.plan.supports(middle) && !tank.walkingSpots(in:.main).contains(middle))
        let detour = tank.walkRoute(from:start,to:end)!
        precondition(detour.first == start && detour.last == end && detour.count > 2)
        tank.plan.floors = [FloorCell(level:0,step:7,u:3,v:3)]
        precondition(tank.walkRoute(from:start,to:end) == [start,end])
        tank.positions[.rock] = middle.point
        precondition(tank.stepLift(at:middle) == 0 && tank.walkRoute(from:start,to:end)!.count > 2)

        var plan = Habitat()
        let above = Room(u:0,v:0,side:8,level:1)
        let upper = plan.add(above)!
        let sealed = plan.floorPatch(from:FloorCell(level:1,step:0,u:0,v:0),
                                     through:FloorCell(level:1,step:0,u:7,v:7))
        plan.floors = sealed
        precondition(plan.isValid && plan.route(from:.main,to:upper).isEmpty)
        precondition(plan.swimPortal(from:above,to:.starter) == nil)
        let restored = try JSONDecoder().decode(Habitat.self,from:JSONEncoder().encode(plan))
        precondition(restored == plan && restored.isValid)
        plan.floors.remove(FloorCell(level:1,step:0,u:0,v:0))
        plan.floors.remove(FloorCell(level:1,step:0,u:5,v:3))
        let nearest = CGPoint(x:5.5,y:3.5)
        precondition(plan.swimPortal(from:above,to:.starter) == nearest)
        precondition(plan.swimPortal(from:.starter,to:above) == nearest)
        plan.floors = sealed
        let side = plan.add(Room(u:8,v:0,side:4))!
        let highSide = plan.add(Room(u:8,v:0,side:4,level:1))!
        precondition(plan.route(from:.main,to:upper) == [side,highSide,upper])
    }

    static func checkWallClearance() {
        var plan = Habitat()
        func foot(_ x: Double, _ y: Double, _ site: Site = .main, step: Int = 0) -> FloorPoint {
            let room = plan.sections[site]!
            return FloorPoint(site:site,point:room.floorPoint(CGPoint(x:x,y:y),height:FloorCell.height(step)))
        }
        func verify(_ hit: FloorPoint, _ expected: FloorPoint) {
            let goal = plan.walkingTarget(for:hit)
            let room = plan.sections[hit.site]!
            let a = room.gridPoint(goal.point), b = room.gridPoint(expected.point)
            precondition(goal.site == hit.site && goal.point.height == hit.point.height)
            precondition(hypot(a.x-b.x,a.y-b.y) < 1e-8 && plan.supports(goal))
            precondition(plan.walkingTarget(for:goal) == goal)
        }
        for x in [0.02,7.98] {
            for y in [0.02,7.98] {
                verify(foot(x,y),foot(x < 4 ? 0.5 : 7.5,y < 4 ? 0.5 : 7.5))
            }
        }
        let side = plan.add(Room(u:8,v:2,side:3))!
        verify(foot(7.9,1.7),foot(7.5,1.7))
        verify(foot(7.9,2.2),foot(7.9,2.5))
        verify(foot(7.9,3.25),foot(7.9,3.25))
        verify(foot(8,3.5,side),foot(8,3.5,side))
        verify(foot(10.98,3.4,side),foot(10.5,3.4,side))
        // A deck edge does not create vertical glass. Painting still gets
        // the raw outermost hit even when a walking tap would move inward.
        plan.floors.insert(FloorCell(level:0,step:6,u:0,v:3))
        let edge = foot(0.02,3.94,step:6)
        verify(edge,foot(0.5,3.94,step:6))
        for scale in [0.7,1,3] {
            var view = TankViewport()
            view.resize(to:scale)
            let map = HabitatLens(CGSize(width:390,height:520),plan:plan,viewport:view)
            let raw = map.floorHit(map.lens(.main).project(edge.point))!
            precondition(abs(Room.starter.gridPoint(raw.point).x-0.02) < 1e-8)
            verify(raw,foot(0.5,3.94,step:6))
        }
    }

    static func checkEditorProjection() {
        let clear = CGSize(width:402,height:476)
        let screen = CGRect(x:0,y:-124,width:402,height:874)
        var plan = Habitat()
        let tile = FloorCell(level:0,step:8,u:3,v:4)
        plan.floors.insert(tile)
        let edge = Room.starter.floorPoint(CGPoint(x:4,y:4.5),height:tile.height)
        precondition(plan.supportCell(at:FloorPoint(site:.main,point:edge)) == tile)
        for zoom in [0.7,1,1.25,2.25,3] {
            for delta in [CGSize(width:-230,height:120),CGSize(width:222,height:-270)] {
                var viewport = TankViewport()
                viewport.resize(to:zoom)
                viewport.pan(by:delta,in:clear)
                let a = HabitatLens(clear,plan:plan,viewport:viewport)
                let b = HabitatLens(clear,plan:plan,viewport:viewport,drawingBounds:screen)
                precondition(a.radius == b.radius && b.size == screen.size)
                let local = a.lens(.main).project(edge), full = b.lens(.main).project(edge)
                precondition(hypot(full.x+screen.minX-local.x,full.y+screen.minY-local.y) < 1e-6)
                precondition(b.floorHit(full).flatMap { plan.supportCell(at:$0) } == tile)
            }
        }
    }

    static func checkFrameDepth() {
        let tank = Tank()
        let room = Room.starter
        func depth(_ u: Double, _ v: Double, _ height: Double) -> SceneDepth {
            tank.sceneDepth(room.floorPoint(CGPoint(x:u,y:v),height:height),in:.main)
        }
        let post = SceneDepth.post(.init(u:4,v:4),level:0)
        // Same screen column, on opposite sides of a recessed corner.
        // The tuft root and the swimmer share the same depth rule.
        for h in [0.0, 16*Room.pixel/GlassFootprint.height, 0.76] {
            precondition(depth(3.5,3.5,h) < post)
            precondition(post < depth(5.25,5.25,h))
        }
        // In an 8x8 room the front rim projects across a swimmer near the
        // rear tip, even though the swimmer's center is lower on screen.
        let lens = HabitatLens(CGSize(width:390,height:550),plan:tank.plan).lens(.main)
        let rim = lens.project(room.floorPoint(CGPoint(x:8,y:8),height:1))
        let foot = lens.project(room.floorPoint(CGPoint(x:0.5,y:0.5)))
        precondition(abs(rim.x-foot.x) < 1e-6 && rim.y < foot.y && rim.y > foot.y-17*lens.pixel)
        precondition(depth(0.5,0.5,0) < SceneDepth.post(.init(u:8,v:8),level:0))
        var plan = tank.plan
        let front = FloorCell(level:0,step:0,u:7,v:7)
        let inside = FloorCell(level:0,step:0,u:3,v:3)
        precondition(plan.grassRootLimit(front) == CGPoint(x:8,y:8))
        precondition(plan.grassRootLimit(inside) == CGPoint(x:12,y:12))
        let deck = FloorCell(level:0,step:4,u:3,v:3)
        plan.floors = [deck, FloorCell(level:0,step:4,u:4,v:3)]
        precondition(plan.grassRootLimit(deck) == CGPoint(x:12,y:8))
        let annex = plan.proposal(from:.main,face:.lowerRight,side:8,offset:0)!
        precondition(plan.add(annex) != nil)
        precondition(plan.grassRootLimit(front) == CGPoint(x:12,y:8))
    }

    static func checkWallGardens() {
        var plan = Habitat()
        let perimeter = WallPerimeter(plan,level:0)
        let left = WallCell(level:0,u:0,v:0,alongU:false,front:false,row:7)
        let right = WallCell(level:0,u:0,v:0,alongU:true,front:false,row:7)
        let front = WallCell(level:0,u:8,v:0,alongU:false,front:true,row:7)
        let before = perimeter.pixel(from:left,x:5,y:0)!
        let after = perimeter.pixel(from:left,x:6,y:0)!
        precondition(before.cell == left && before.index%12 == 11)
        precondition(after.cell == right && after.index%12 == 0)
        precondition(perimeter.drop(from:left,x:5) == perimeter.drop(from:left,x:6))
        precondition(perimeter.drop(from:left,x:0) == 0)
        precondition(perimeter.drop(from:left,x:4) == -2)
        precondition(perimeter.drop(from:left,x:12) == 1)
        precondition(perimeter.drop(from:right,x:-1) == -1)
        precondition(perimeter.pixel(from:right,x:-7,y:0)?.cell == left)
        let turn = perimeter.pixel(from:right,x:90,y:0)!
        precondition(turn.cell == front && turn.index%12 == 11)
        precondition(perimeter.pixel(from:front,x:6,y:0)?.cell == right.neighbor(dx:7,dy:0))
        precondition(perimeter.pixel(from:front,x:0,y:-7) == nil)
        precondition(perimeter.pixel(from:front,x:0,y:7)?.cell.row == 6)
        precondition(plan.add(Room(u:8,v:0,side:8)) != nil)
        let longer = WallPerimeter(plan,level:0)
        precondition(longer.pixel(from:front,x:0,y:0) == nil)
        precondition(longer.pixel(from:right,x:90,y:0)?.cell == right.neighbor(dx:8,dy:0))
    }

    static func main() throws {
        checkWallGardens()
        checkFrameDepth()
        checkWallClearance()
        checkEditorProjection()
        checkWalks()
        try checkPaintedFloors()
        checkOccupiedColumns()
        checkSteps()
        try checkDeckClearance()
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
        print("Checked \(cases) face attachments, 20 vertical sizes and directions, open joins, exposed surfaces, painted floors, virtual grids, walks, routes, loops, previews and saves.")
    }
}
