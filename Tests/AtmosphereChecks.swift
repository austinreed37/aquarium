import Foundation

@main
struct AtmosphereChecks {
    static func main() throws {
        let original = Tank()
        let old = try JSONEncoder().encode(original)
        let legacy = Tank.decode(old)!
        precondition(!legacy.showsFrontGlass && legacy.reefSeed == nil)
        var tank = original
        tank.frontGlass = true
        tank.reefSeed = 913
        let base = ReefDetail.scatter(in:.starter,seed:tank.scenery)
        var variants = Set<Int>()
        for side in Room.sizes {
            for level in -4...4 {
                let room = Room(u:-2,v:3,side:side,level:level)
                let details = ReefDetail.scatter(in:room,seed:tank.scenery)
                precondition(details != ReefDetail.scatter(in:room,seed:914))
                precondition(details.contains { (4...7).contains($0.cell) })
                precondition(details.contains { (0...3).contains($0.cell) })
                for detail in details {
                    variants.insert(detail.cell)
                    let p = detail.point
                    precondition(abs(p.x)+abs(p.depth-TankPoint.halfSpan) < TankPoint.halfSpan)
                }
            }
        }
        precondition(variants == Set(0...15).subtracting([8,9]))
        let up = tank.plan.vertical(from:.main,delta:1,side:8)!
        let down = tank.plan.vertical(from:.main,delta:-1,side:4)!
        let above = tank.plan.add(up)!
        let below = tank.plan.add(down)!
        precondition(base != ReefDetail.scatter(in:up,seed:tank.scenery))
        tank.plan.homes[.rock] = above
        tank.plan.homes[.seaweed] = below
        let data = try JSONEncoder().encode(tank)
        let saved = Tank.decode(data)!
        precondition(saved == tank && saved.showsFrontGlass)
        precondition(base == ReefDetail.scatter(in:saved.plan.sections[.main]!,seed:saved.scenery))
        for zoom in [0.7,1.0,2.25,3] {
            var view = TankViewport()
            view.resize(to:zoom)
            let map = HabitatLens(CGSize(width:400,height:600),plan:saved.plan,viewport:view)
            for site in saved.plan.sites {
                let lens = map.lens(site)
                precondition(abs(lens.pixel*12 - Room.unit*map.radius) < 1e-9)
                let room = saved.plan.sections[site]!
                for detail in ReefDetail.scatter(in:room,seed:saved.scenery) {
                    let anchor = lens.snapped(lens.project(detail.point))
                    let delta = (anchor.x-map.origin.x)/lens.pixel
                    precondition(abs(delta - delta.rounded()) < 1e-8)
                }
            }
        }
        var pip = TankMotion()
        let map = HabitatLens(CGSize(width:400,height:600),plan:saved.plan)
        for kind in [Decoration.rock,.seaweed] {
            pip.visit(kind,saved,requested:true)
            var reached = false
            for _ in 0..<300 {
                let point = pip.screenPosition(map)
                precondition(point.x.isFinite && point.y.isFinite)
                if pip.advance(1.0/30,saved,lens:map.lens(pip.site),editing:false) == kind {
                    reached = true
                    break
                }
            }
            precondition(reached && pip.site == saved.plan.home(kind))
        }
        checkVerticalSwim(up,through:TankPoint(0,TankPoint.halfSpan,1))
        // Only a 1 × 3 strip overlaps. Its midpoint is (7.5, 3.5) on the
        // home grid, away from the line connecting the two room centers.
        checkVerticalSwim(Room(u:7,v:2,side:3,level:1),through:TankPoint(4*Room.unit,11*Room.unit,1))
        print("Reef variants, saved glass, common pixel grid, multi-level visits and vertical swims passed.")
    }

    static func checkVerticalSwim(_ room: Room, through overlap: TankPoint) {
        var tank = Tank()
        let upper = tank.plan.add(room)!
        tank.plan.homes[.rock] = upper
        let map = HabitatLens(CGSize(width:400,height:600),plan:tank.plan)
        let join = map.lens(.main).project(overlap)
        var pip = TankMotion()
        for ascending in [true,false] {
            let target: Site = ascending ? upper : .main
            let start = map.center(pip.site), end = map.center(target)
            let lens = map.lens(pip.site)
            pip.visit(ascending ? .rock : .seaweed,tank)
            _ = pip.advance(0.55,tank,lens:lens,editing:false)
            let length = hypot(join.x-start.x,join.y-start.y) + hypot(end.x-join.x,end.y-join.y)
            var previous = start
            for point in [CGPoint(x:(start.x+join.x)/2,y:(start.y+join.y)/2), join,
                          CGPoint(x:(join.x+end.x)/2,y:(join.y+end.y)/2)] {
                let dt = 1.55 * hypot(point.x-previous.x,point.y-previous.y) / length
                _ = pip.advance(dt,tank,lens:lens,editing:false)
                let actual = pip.screenPosition(map)
                precondition(hypot(actual.x-point.x,actual.y-point.y) < 1e-8)
                previous = point
            }
            _ = pip.advance(1.55 * hypot(end.x-previous.x,end.y-previous.y) / length + 1e-9,
                            tank,lens:lens,editing:false)
            precondition(pip.site == target && pip.path.isEmpty)
        }
    }
}
