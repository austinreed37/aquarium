import AppKit

/// Run with swiftc as described in README.md. Does not touch the shared save.
@main
struct TankChecks {
    struct OldSave: Encodable {
        var residents = [Resident(id: 0, name: "Pip", playful: 0.81)]
        var positions: [Decoration: Double] = [.fountain: 0.16, .seaweed: 0.50, .rock: 0.84]
    }

    static func checkPropBounds() throws {
        for kind in Decoration.allCases {
            let url = URL(fileURLWithPath:"Art/prop-\(kind.rawValue).png")
            let image = NSBitmapImageRep(data:try Data(contentsOf:url))!
            precondition(image.pixelsWide == 64 && image.pixelsHigh == 64)
            guard let bounds = kind.accessoryBounds else { continue }
            var visible = CGRect.null
            for y in 0..<64 {
                for x in 0..<64 where image.colorAt(x:x,y:y)!.alphaComponent > 0 {
                    visible = visible.union(CGRect(x:x,y:y,width:1,height:1))
                }
            }
            precondition(bounds == visible, "Update \(kind.title) picking and tray bounds")
            precondition(visible.contains(CGPoint(x:32,y:46)))
        }
    }

    static func main() throws {
        try checkPropBounds()
        let legacy = try JSONEncoder().encode(OldSave())
        guard var tank = Tank.decode(legacy) else { fatalError("Migration failed") }
        precondition(tank.residents == OldSave().residents)
        precondition(tank.point(.fountain).x < tank.point(.seaweed).x)
        precondition(tank.point(.seaweed).x < tank.point(.rock).x)
        tank.cameras[1].angle = -0.51
        tank.cameras[0].zoom = 1.92
        tank.moment = Moment(kind: .rock, started: Date())
        let size = CGSize(width: 390, height: 520)
        let normal = TankLens(size)
        let rock = tank.point(.rock)
        let pos = normal.project(rock)
        let anchor = CGPoint(x: pos.x / size.width, y: pos.y / size.height)
        var camera = TankViewport()
        camera.resize(to: 2.4, around: anchor)
        let pinned = TankLens(size, viewport: camera).project(rock)
        precondition(hypot(pos.x-pinned.x, pos.y-pinned.y) < 1e-7)
        camera.resize(to: 9)
        precondition(camera.zoom == 3)
        camera.resize(to: 0.1)
        precondition(camera.zoom == 0.7 && camera.x == 0 && camera.y == 0)
        for zoom in [0.7, 1, 1.25, 2.2, 3] {
            camera.resize(to: zoom)
            camera.pan(by: CGSize(width: 160, height: -85), in: size)
            let lens = TankLens(size, viewport: camera)
            let initial = Tank()
            for kind in initial.placed {
                precondition(lens.hit(lens.center(initial.point(kind),kind), in: initial) == kind)
            }
            precondition(lens.propSize(.rock) == lens.propSize(.bed))
            var toy = Tank()
            let base = TankPoint(0,0.74)
            toy.positions = [.duck:base]
            let foot = lens.snapped(lens.project(base))
            for _ in 0..<2 {
                let body = CGPoint(x:foot.x,y:foot.y-5*lens.pixel)
                precondition(lens.hit(body,in:toy) == .duck)
                precondition(lens.hit(CGPoint(x:foot.x,y:foot.y-26*lens.pixel),in:toy) == nil)
                let shift = CGSize(width:20*lens.pixel,height:-6*lens.pixel)
                let moving = CGPoint(x:body.x+shift.width,y:body.y+shift.height)
                precondition(lens.hit(moving,in:toy,duckShift:shift) == .duck)
                precondition(lens.hit(body,in:toy,duckShift:shift) == nil)
                toy.turn(.duck)
            }
            for x in -12...12 {
                for depth in 0...15 {
                    let p = TankPoint(Double(x)/10, Double(depth)/10, 0.68).inside()
                    precondition(p == p.inside())
                    let back = lens.onPlane(lens.project(p), height: p.height)
                    precondition(abs(p.x-back.x) + abs(p.depth-back.depth) < 1e-8)
                }
            }
            for kind in Decoration.allCases {
                tank.positions[kind] = TankPoint(-0.59, 0.81, 0.76).inside()
                var motion = TankMotion()
                motion.visit(kind, tank, requested: true)
                var events: [Decoration] = []
                for _ in 0..<150 {
                    if let event = motion.advance(1.0/30, tank, lens: lens, editing: false) {
                        events.append(event)
                    }
                }
                precondition(events == [kind])
            }
            let saved = try JSONEncoder().encode(tank)
            precondition(Tank.decode(saved) == tank)
        }
        let tunnel = Site(u:8, v:0), room = Site(u:8, v:8), alcove = Site(u:8, v:16)
        var world = Tank()
        world.plan.add(Room(u:8,v:8,side:8))
        precondition(world.plan.sections.count == 1)
        world.plan.add(Room(u:8,v:0,side:8))
        world.plan.add(Room(u:8,v:8,side:8))
        world.plan.add(Room(u:8,v:16,side:5))
        world.plan.homes[.rock] = alcove
        precondition(world.plan.isValid && world.plan.removing(tunnel) == nil)
        precondition(world.plan.removing(alcove)?.home(.rock) == .main)
        precondition(world.plan.route(from:.main,to:alcove) == [tunnel,room,alcove])
        let saved = try JSONEncoder().encode(world)
        precondition(Tank.decode(saved) == world)
        var furnished = world
        let portrait = Appearance(species:.fins,haircut:.braid,outfit:.courier,
                                  skin:.preset(.espresso),hair:.custom(0x428ae9),cloth:.preset(.pearl))
        furnished.residents[0].appearanceV1 = portrait
        furnished.cameras[0].room = alcove
        for kind in Decoration.allCases where !Decoration.starters.contains(kind) {
            furnished.addObject(kind,in:alcove)
            let newPosition = furnished.point(kind)
            precondition(abs(newPosition.x) + abs(newPosition.depth-TankPoint.halfSpan) <= TankPoint.halfSpan)
            precondition(furnished.placed.filter { furnished.point($0) == newPosition }.count == 1)
            furnished.addObject(kind,in:room)
            precondition(furnished.plan.home(kind) == alcove)
        }
        precondition(furnished.placed == Decoration.allCases)
        let snapshot = try JSONEncoder().encode(furnished)
        precondition(Tank.decode(snapshot) == furnished)
        furnished.moment = Moment(kind:.lamp, started:.now)
        furnished.putAway(.lamp)
        precondition(furnished.moment == nil && furnished.positions[.lamp] == nil && furnished.plan.homes[.lamp] == nil)
        furnished.putAway(.rock)
        precondition(furnished.placed.contains(.rock))
        var demo = Tank()
        var action = TankMotion()
        func perform(_ item: Decoration) {
            demo.addObject(item,in:.main)
            action.visit(item,demo,requested:true)
            for _ in 0..<160 {
                if action.advance(1.0/30,demo,lens:normal,editing:false) == item { break }
            }
            precondition(action.currentProp == item)
            while action.currentProp == item {
                _ = action.advance(1.0/30,demo,lens:normal,editing:false)
            }
        }
        demo.addObject(.oyster,in:.main)
        perform(.lamp)
        precondition(action.lampLit)
        perform(.lamp)
        precondition(!action.lampLit && action.pearlGlints.count == 1)
        perform(.mirror)
        precondition(action.mirrorLook == demo.residents[0])
        perform(.duck)
        precondition(action.pearlGlints.count == 3)
        perform(.oyster)
        precondition(action.pearlGlints.isEmpty)
        perform(.seaweed)
        perform(.bed)
        precondition(action.activity == .visit(.seaweed))
        let map = HabitatLens(size,plan:world.plan)
        let local = map.lens(alcove)
        precondition(local.hit(local.center(world.point(.rock),.rock), in:world, room:alcove) == .rock)
        precondition(local.gridSteps == 5 && map.lens(room).gridSteps == 8)
        precondition(local.propSize(.rock) == map.lens(room).propSize(.bed))
        precondition(abs(local.swimmerSize(.home)/40 - local.pixel) < 1e-9)
        var swimmer = TankMotion()
        swimmer.visit(.rock, world, requested:true)
        var reached = false
        for _ in 0..<300 {
            if swimmer.advance(1.0/30,world,lens:normal,editing:false) == .rock {
                precondition(swimmer.site == alcove)
                reached = true
                break
            }
        }
        precondition(reached)
        world.plan.add(Room(u:0,v:8,side:8))
        precondition(world.plan.removing(tunnel) != nil)
        precondition(GlassFootprint(world.plan).loops.count == 1)
        precondition(abs(local.column-map.lens(room).column) < 1e-8)
        for kind in Decoration.allCases {
            for x in [-0.7,0.7] {
                furnished.place(kind,at:TankPoint(x,0.2))
                let facing = furnished.flipped(kind)
                precondition(facing == (x < 0))
                furnished.turn(kind)
                precondition(furnished.flipped(kind) != facing)
                let q = furnished.point(kind)
                precondition(abs(q.x)+abs(q.depth-0.74) <= 0.74)
            }
        }
        let savedTurns = try JSONEncoder().encode(furnished)
        precondition(Tank.decode(savedTurns) == furnished)
        print("Continuous glass, branches, loops, zoom, placement, persistence, expansion, connectivity, routing and visits passed.")
    }
}
