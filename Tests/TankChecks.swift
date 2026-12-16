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

    static func checkWalking() {
        var tank = Tank()
        let home = Room.starter
        let annex = Room(u:8,v:2,side:4)
        let side = tank.plan.add(annex)!
        let upper = tank.plan.add(Room(u:0,v:0,side:8,level:1))!
        let map = HabitatLens(CGSize(width:390,height:520),plan:tank.plan)
        var pip = TankMotion()
        func tick() {
            _ = pip.advance(1.0/30,tank,lens:map.lens(pip.site),editing:false)
        }
        // Go around a prop's footprint and across a seam between unequal rooms.
        // The camera must see a continuous stride through both frames.
        let shelf = CGPoint(x:4,y:4)
        tank.positions = [.bookshelf:home.floorPoint(shelf)]
        pip.position = home.floorPoint(CGPoint(x:1.5,y:4),height:0.6)
        let target = FloorPoint(site:side,point:annex.floorPoint(CGPoint(x:10,y:4)))
        pip.walk(to:target,in:tank)
        precondition(pip.walkTarget == target && pip.walkFrame == nil && !pip.grounded)
        var frames = Set<Int>()
        for _ in 0..<240 {
            let previous = pip.screenPosition(map)
            tick()
            let point = pip.screenPosition(map)
            precondition(hypot(point.x-previous.x,point.y-previous.y) < map.radius*0.025)
            if let frame = pip.walkFrame {
                frames.insert(frame)
                precondition(pip.grounded && pip.path.isEmpty)
                let p = tank.plan.sections[pip.site]!.gridPoint(pip.position)
                precondition(abs(p.x-shelf.x) > 40.0/24 || abs(p.y-shelf.y) > 12.0/24)
            }
            if pip.arrived { break }
        }
        precondition(frames == [0,1,2,3] && pip.arrived && pip.site == side)
        precondition(pip.walkFrame == nil && pip.walkTarget == nil && pip.grounded)
        let planted = pip.position
        let lens = map.lens(side)
        let foot = lens.project(target.point)
        precondition(abs(foot.y-lens.project(planted).y-16*lens.pixel) < 1e-8)
        for _ in 0..<90 { tick() }
        precondition(pip.grounded && pip.position == planted)
        for _ in 0..<36 { tick() }
        precondition(pip.activity == .roam && pip.walkTarget == nil && !pip.arrived)

        // A painted walkway supplies a floor above open water. No shortcut
        // can cross the missing corner. Change targets midway without a jump.
        pip = TankMotion()
        tank.positions = [.rock:home.floorPoint(shelf)]
        pip.site = upper
        pip.position = home.floorPoint(CGPoint(x:1.5,y:1.5),height:0.4)
        for n in 1...6 {
            tank.plan.floors.insert(FloorCell(level:1,step:15,u:n,v:1))
            tank.plan.floors.insert(FloorCell(level:1,step:15,u:6,v:n))
        }
        let platform = FloorPoint(site:upper,point:home.floorPoint(CGPoint(x:6.5,y:6.5),height:0.75))
        pip.walk(to:platform,in:tank)
        precondition(pip.walkTarget == platform)
        for _ in 0..<180 {
            tick()
            if pip.grounded {
                let p = home.gridPoint(pip.position)
                precondition(p.y <= 2 || p.x >= 6)
            }
            if pip.arrived { break }
        }
        precondition(pip.arrived && pip.grounded && pip.position.height > 0.75)
        pip.walk(to:FloorPoint(site:upper,point:home.floorPoint(CGPoint(x:1.5,y:1.5),height:0.75)),in:tank)
        for _ in 0..<8 { tick() }
        precondition(pip.walkFrame != nil)
        let midStride = pip.position
        pip.walk(to:platform,in:tank)
        precondition(pip.grounded && pip.position == midStride)
        precondition(pip.tapProp(.rock,in:tank) == .rock)
        precondition(pip.walkTarget == nil && pip.activity == .visit(.rock))
        precondition(pip.lastSuggestion == .rock && pip.tapProp(.rock,in:tank) == nil)
        for _ in 0..<180 {
            tick()
            if pip.asleep { break }
        }
        precondition(pip.asleep && pip.site == .main)
        precondition(pip.tapProp(.rock,in:tank) == nil && !pip.asleep)
        let previous = pip.position
        pip.greet()
        precondition(pip.heartUntil > pip.clock && pip.position == previous)

        // Redirect a swim in flight without resetting its current segment.
        pip.walk(to:platform,in:tank)
        for _ in 0..<150 {
            tick()
            if pip.path.first == upper { break }
        }
        precondition(pip.path.first == upper && pip.walkFrame == nil)
        let before = pip.screenPosition(map)
        pip.walk(to:target,in:tank)
        precondition(pip.screenPosition(map) == before && pip.walkTarget == target)
        for _ in 0..<300 {
            tick()
            if pip.arrived { break }
        }
        precondition(pip.arrived && pip.grounded && pip.site == side && pip.position == planted)
    }

    static func checkSteps() {
        var tank = Tank()
        let room = Room.starter
        let lens = TankLens(CGSize(width:390,height:520))
        let foot = 16*Room.pixel/GlassFootprint.height
        tank.positions = [.rock:room.floorPoint(CGPoint(x:4,y:4))]
        let map = HabitatLens(lens.size,plan:tank.plan)
        var withShelf = tank
        withShelf.positions[.bookshelf] = room.floorPoint(CGPoint(x:5.5,y:5.5))
        var pip = TankMotion()
        pip.position = room.floorPoint(CGPoint(x:1.5,y:4),height:foot)
        func target(_ u: Double) -> FloorPoint {
            FloorPoint(site:.main,point:room.floorPoint(CGPoint(x:u,y:4)))
        }
        pip.walk(to:target(6.6),in:tank)
        var ramp = false, redirected = false, climbed = false
        for _ in 0..<100 {
            _ = pip.advance(1.0/30,tank,lens:lens,editing:false)
            let p = room.gridPoint(pip.position)
            precondition(pip.grounded && abs(p.y-4) < 1e-8)
            precondition(abs(pip.position.height-foot-pip.stepLift) < 1e-8)
            if pip.stepLift > 0 && pip.stepLift < foot { ramp = true }
            if pip.pose.action == .climb { climbed = true }
            if pip.stepLift > 0 {
                let depth = pip.sceneDepth(map,in:withShelf)
                precondition(withShelf.propDepth(.rock) < depth && depth < withShelf.propDepth(.bookshelf))
            }
            if p.x > 3 && p.x < 5 {
                precondition(abs(pip.stepLift-foot) < 1e-8 && pip.walkFrame != nil)
                if !redirected {
                    let prior = pip.position
                    pip.walk(to:target(7),in:tank)
                    precondition(pip.position == prior && pip.grounded && pip.stepLift > 0)
                    redirected = true
                }
            }
            if pip.arrived { break }
        }
        precondition(ramp && climbed && redirected && pip.arrived && pip.stepLift == 0)
        precondition(abs(room.gridPoint(pip.position).x-7) < 1e-8)
    }

    static func checkRoutesAndPoses() {
        var tank = Tank()
        tank.positions = [:]
        let lens = TankLens(CGSize(width:390,height:520))
        let pixel = Room.pixel/GlassFootprint.height
        var pip = TankMotion()
        func advance() -> Decoration? {
            pip.advance(1.0/30,tank,lens:lens,editing:false)
        }
        tank.swimmer = TankPoint(0.073,0.632,16*pixel)
        pip.prepare(in:tank)
        precondition(pip.grounded && pip.position == tank.swimmer)
        for _ in 0..<97 { precondition(advance() == nil && pip.arrived && pip.pose.action == .stand) }
        pip.resetTrip(in:tank)
        precondition(pip.position == tank.swimmer)
        for facing in SpriteFacing.allCases {
            var goal = pip.position
            goal.height = 0
            switch facing {
            case .left: goal.x -= 0.22
            case .right: goal.x += 0.22
            case .up: goal.depth -= 0.22
            case .down: goal.depth += 0.22
            }
            pip.walk(to:FloorPoint(site:.main,point:goal),in:tank)
            for _ in 0..<80 {
                _ = advance()
                precondition(pip.grounded && pip.pose.facing == facing)
                if pip.arrived { break }
                precondition(pip.pose.action == .walk)
            }
            precondition(pip.arrived && pip.pose.action == .stand)
        }

        // Autonomous routes have no tap marker. Pip stays planted on a
        // connected empty floor during both the pause and the next route.
        let initial = pip.position
        var walked = false
        for _ in 0..<300 {
            precondition(advance() == nil)
            precondition(pip.grounded && pip.walkTarget == nil)
            precondition(abs(pip.position.height-16*pixel) < 1e-8)
            if pip.pose.action == .walk && pip.position != initial { walked = true }
        }
        precondition(walked)

        // Two separated decks. Approach the edge on foot, swim the gap
        // and land on the near edge of the second deck before walking on.
        tank.plan.floors = Set([0,1,2,5,6,7].map { FloorCell(level:0,step:5,u:$0,v:3) })
        func foot(_ u: Double) -> FloorPoint {
            FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:u,y:3.5),height:0.25))
        }
        tank.swimmer = foot(0.5).point
        tank.swimmer.height += 16*pixel
        pip = TankMotion()
        pip.prepare(in:tank)
        precondition(pip.position == tank.swimmer)
        pip.walk(to:foot(7.5),in:tank)
        var phases: [SpriteAction] = [], headings = Set<SpriteFacing>()
        for _ in 0..<220 {
            _ = advance()
            if phases.last != pip.pose.action { phases.append(pip.pose.action) }
            let grid = Room.starter.gridPoint(pip.position)
            if pip.pose.action == .transition && phases.count == 2 {
                precondition(pip.pose.facing == .up)
            }
            if pip.pose.action == .swim {
                headings.insert(pip.pose.facing)
                precondition((2.49...5.51).contains(grid.x) && !pip.grounded)
            }
            if (3.01...4.99).contains(grid.x) { precondition(pip.pose.action == .swim) }
            if pip.arrived { break }
        }
        precondition(pip.arrived && phases == [.walk,.transition,.swim,.transition,.walk,.stand])
        precondition(headings.isSuperset(of:[.up,.right,.down]))

        for item in [Decoration.bed,.rock,.couch,.beanbag,.lamp] {
            for flip in [true,false] {
                tank = Tank()
                tank.positions = [item:TankPoint(0,0.74)]
                tank.facing = [item:flip]
                pip = TankMotion()
                pip.visit(item,tank,requested:true)
                var events: [Decoration] = []
                var actions = Set<SpriteAction>()
                for _ in 0..<400 {
                    if let event = advance() {
                        events.append(event)
                        if item != .lamp { precondition(pip.position == tank.restingCenter(for:item)) }
                    }
                    precondition(pip.walkTarget == nil && (0..<4).contains(pip.pose.frame))
                    if pip.currentProp == item {
                        actions.insert(pip.pose.action)
                        if pip.actionProgress > 0.3 && pip.actionProgress < 0.7 {
                            if item == .lamp {
                                precondition(pip.pose.action == .reach && pip.pose.frame == 3)
                                let tip = pip.pose.facing == .right ? 16.0 : -16
                                precondition(abs(lens.project(pip.position).x+tip*lens.pixel-lens.project(tank.point(item)).x) < 1e-8)
                            } else {
                                precondition(pip.pose == tank.restingPose(for:item))
                                let pixels = item == .bed ? 12.0 : item == .rock ? 16 : 20
                                precondition(abs(pip.position.height-pixels*pixel) < 1e-8)
                                precondition(pip.position.x == 0 && pip.position.depth == 0.74)
                            }
                        }
                    } else if !events.isEmpty { break }
                }
                precondition(events == [item])
                if item != .lamp { precondition(actions.contains(.climb)) }
            }
        }

        tank.positions = [.couch:TankPoint(0,0.74)]
        tank.facing = [.couch:false]
        pip = TankMotion()
        pip.visit(.couch,tank,requested:true)
        for _ in 0..<240 { if advance() == .couch { break } }
        let seated = pip.position
        precondition(seated == tank.restingCenter(for:.couch))
        let exit = FloorPoint(site:.main,point:TankPoint(-0.3,0.85))
        pip.walk(to:exit,in:tank)
        precondition(pip.position == seated && pip.walkTarget == exit)
        for _ in 0..<200 {
            precondition(advance() == nil && pip.pose.action != .swim)
            if pip.arrived { break }
        }
        precondition(pip.arrived && pip.grounded && pip.position.x == exit.point.x)
    }

    static func checkContactClearance() {
        var tank = Tank()
        let room = Room.starter
        func point(_ u: Double, _ v: Double) -> TankPoint {
            room.floorPoint(CGPoint(x:u,y:v))
        }
        // Approach points can be clear even though the last climb or the
        // contact itself would land inside another object.
        for kind in [Decoration.couch,.beanbag,.bed,.rock] {
            tank.positions = [kind:point(4,4),.bookshelf:point(4,4)]
            var pip = TankMotion()
            pip.visit(kind,tank,requested:true)
            precondition(pip.activity == .roam)
            precondition(tank.visitSpots(for:kind).isEmpty)
            precondition(tank.visitSpots(for:kind,supported:false).isEmpty)
        }
        tank.positions = [.couch:point(4.5,4.5),.lamp:point(4.5,5.5)]
        let approaches = tank.visitSpots(for:.couch)
        precondition(!approaches.isEmpty)
        // The front edge at v=6.25 is outside the lamp, but using it
        // would cut through the column during the climb.
        let blocked = CGPoint(x:4.5,y:6.25)
        precondition(!approaches.contains(where: {
            let p = room.gridPoint($0.point)
            return hypot(p.x-blocked.x,p.y-blocked.y) < 1e-8
        }))
        // A glancing overlap can still leave a spot on the cushion.
        tank.positions = [.rock:point(4.9,4.5),.lamp:point(4.5,4.5)]
        precondition(room.gridPoint(tank.restingCenter(for:.rock)).x > 5)
        precondition(!tank.visitSpots(for:.rock).isEmpty)

        // Recreate the snapped furniture in the UI visit fixture. The
        // rock closes the middle of the only accessible couch edge.
        tank = Tank()
        let layout: [Decoration:TankPoint] = [
            .bed:TankPoint(0.36,0.69), .couch:TankPoint(-0.34,0.65),
            .lamp:TankPoint(0.02,1.27), .seaweed:TankPoint(-0.10,0.26),
            .rock:TankPoint(-0.26,1.13), .fountain:TankPoint(0.16,0.31)
        ]
        for (kind,p) in layout { tank.place(kind,at:p) }
        let lens = TankLens(CGSize(width:390,height:520))
        var pip = TankMotion()
        pip.prepare(in:tank)
        for kind in [Decoration.bed,.couch,.lamp] {
            _ = pip.tapProp(kind,in:tank)
            for _ in 0..<270 {
                if pip.advance(1.0/30,tank,lens:lens,editing:false) == kind { break }
            }
            precondition(pip.currentProp == kind)
        }
    }

    static func checkIdleWalks() {
        let pixel = Room.pixel/GlassFootprint.height
        var tank = Tank()
        let home = Room.starter
        let side = tank.plan.add(Room(u:8,v:2,side:4))!
        tank.swimmer = home.floorPoint(CGPoint(x:1.5,y:2.5),height:16*pixel)
        tank.plan.floors = [FloorCell(level:0,step:9,u:0,v:6)]
        var idle = TankMotion()
        idle.allowsAutonomousVisits = false
        idle.prepare(in:tank)

        // Replay each chosen destination as a tap from the same state. Only
        // the ring and the user-requested snapshot should differ.
        func replay(expected: Site? = nil, swimming: Bool = false) {
            let map = HabitatLens(CGSize(width:390,height:520),plan:tank.plan)
            func tick(_ motion: inout TankMotion, _ dt: Double = 1.0/30) {
                let event = motion.advance(dt,tank,lens:map.lens(motion.site),editing:false)
                precondition(event == nil && motion.currentProp == nil)
            }
            var tapped = idle
            precondition(idle.arrived && abs(idle.until-idle.clock-4) < 1e-8)
            tick(&idle,4)
            precondition(!idle.arrived && idle.activity == .roam)
            var samples: [TankMotion] = []
            for _ in 0..<500 {
                tick(&idle)
                precondition(idle.walkTarget == nil)
                if !swimming {
                    precondition(idle.grounded && [.walk,.climb,.stand].contains(idle.pose.action))
                }
                samples.append(idle)
                if idle.arrived { break }
            }
            precondition(idle.arrived && idle.grounded && (swimming || idle.stepLift == 0))
            precondition(samples.contains { $0.pose.action == .swim } == swimming)
            if let expected { precondition(idle.site == expected) }
            var point = idle.position
            point.height = FloorCell.height(FloorCell.step(at:point.height-16*pixel-idle.stepLift)!)
            let goal = FloorPoint(site:idle.site,point:point)
            precondition(tank.plan.supports(goal))
            tapped.walk(to:goal,in:tank)
            precondition(tapped.walkTarget == goal)
            for sample in samples {
                tick(&tapped)
                precondition(sample.site == tapped.site && sample.position == tapped.position)
                precondition(sample.pose == tapped.pose && sample.stepLift == tapped.stepLift)
                precondition(sample.grounded == tapped.grounded && sample.arrived == tapped.arrived)
            }
            precondition(tapped.walkTarget == nil && abs(tapped.until-tapped.clock-4) < 1e-8)
        }
        // Furnished rooms previously forced a visit on every idle timeout.
        for _ in 0..<5 { replay() }

        // The only connected destination is across a join. More than six
        // other supported tiles lie on a detached island at that same height.
        tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:0,step:10,u:0,v:0),
                                               through:FloorCell(level:0,step:10,u:3,v:4))
        tank.plan.floors.insert(FloorCell(level:0,step:10,u:7,v:3))
        let neighbor = FloorCell(level:0,step:10,u:8,v:3)
        tank.plan.floors.insert(neighbor)
        tank.swimmer = home.floorPoint(CGPoint(x:7.5,y:3.5),height:0.5+16*pixel)
        idle = TankMotion()
        idle.allowsAutonomousVisits = false
        idle.prepare(in:tank)
        replay(expected:side)
        replay(expected:.main)
        tank.plan.floors.remove(neighbor)
        replay(swimming:true)
    }

    static func checkLayers() throws {
        var tank = Tank()
        let room = Room.starter
        let annex = Room(u:8,v:3,side:4)
        let next = tank.plan.add(annex)!
        let map = HabitatLens(CGSize(width:390,height:520),plan:tank.plan)

        // The larger room's front can hide a prop in the later, smaller
        // room. Moving one anchor reverses global order across the join.
        tank.positions[.rock] = room.floorPoint(CGPoint(x:7,y:6.5))
        tank.positions[.fountain] = annex.floorPoint(CGPoint(x:9,y:4))
        tank.plan.homes[.fountain] = next
        precondition(tank.propDepth(.fountain) < tank.propDepth(.rock))
        tank.positions[.rock] = room.floorPoint(CGPoint(x:7,y:5.5))
        precondition(tank.propDepth(.rock) < tank.propDepth(.fountain))
        precondition(tank.point(.rock).depth > tank.point(.fountain).depth)

        var pip = TankMotion()
        pip.visit(.fountain,tank)
        for _ in 0..<200 {
            _ = pip.advance(1.0/30,tank,lens:map.lens(pip.site),editing:false)
            let transit = pip.sceneDepth(map,in:tank)
            let p = tank.plan.sections[pip.site]!.gridPoint(pip.position)
            precondition(abs(transit.depth-p.x-p.y) < 1e-8)
            precondition(pip.pose.action != .swim)
            if pip.arrived { break }
        }
        precondition(pip.site == next && pip.arrived)

        let upper = tank.plan.add(Room(u:0,v:0,side:8,level:1))!
        tank.plan.homes[.seaweed] = upper
        let stack = HabitatLens(map.size,plan:tank.plan)
        pip = TankMotion()
        pip.visit(.seaweed,tank)
        for _ in 0..<300 {
            _ = pip.advance(1.0/30,tank,lens:stack.lens(pip.site),editing:false)
            if pip.site == upper { break }
        }
        let crossing = pip.sceneDepth(stack,in:tank)
        precondition(abs(crossing.depth-8) < 1e-8 && abs(crossing.altitude-1) < 0.03)
        precondition(pip.pose.action == .swim && pip.pose.facing == .up)

        tank = Tank()
        let pose = TankPoint(0,0.74)
        tank.positions[.seaweed] = pose
        tank.positions[.rock] = pose
        tank.positions[.fountain] = TankPoint(0,0.74,0.15)
        precondition(tank.ordered() == [.seaweed,.rock,.fountain])
        let lens = map.lens(.main)
        let tap = lens.center(pose,.rock)
        precondition(lens.hit(tap,in:tank) == .fountain)
        let plain = try JSONEncoder().encode(tank)
        precondition(Tank.decode(plain)!.layer(.rock) == .automatic)
        tank.setLayer(.front,for:.rock)
        tank.setLayer(.front,for:.seaweed)
        precondition(lens.hit(tap,in:tank) == .seaweed)
        tank.setLayer(.front,for:.rock)
        precondition(tank.ordered() == [.fountain,.seaweed,.rock])
        precondition(lens.hit(tap,in:tank) == .rock)
        precondition(lens.hit(tap,in:tank,preferred:.seaweed) == .seaweed)
        let hidden = tank.residentDepth(pose,in:.main,visiting:.seaweed)
        precondition(hidden < tank.propDepth(.seaweed))
        precondition(tank.propDepth(.rock) < tank.residentDepth(pose,in:.main,visiting:.rock))
        tank.setLayer(.back,for:.seaweed)
        tank.setLayer(.back,for:.fountain)
        tank.setLayer(.back,for:.seaweed)
        precondition(tank.ordered() == [.seaweed,.fountain,.rock])
        let saved = try JSONEncoder().encode(tank)
        precondition(Tank.decode(saved) == tank)
        precondition(Tank.decode(saved)!.ordered(angle:0.61) == tank.ordered())
        for kind in tank.placed { tank.setLayer(.automatic,for:kind) }
        precondition(tank == Tank.decode(plain))
        tank.addObject(.carpet,in:.main)
        tank.positions[.carpet] = TankPoint(0,0.95,0.15)
        precondition(tank.ordered().first == .carpet)
        tank.setLayer(.front,for:.carpet)
        precondition(tank.ordered().last == .carpet)
        tank.putAway(.carpet)
        precondition(tank.layers == nil)

        tank.positions[.seaweed] = TankPoint(-0.25,0.74)
        tank.positions[.rock] = TankPoint(0.25,0.74)
        precondition(tank.ordered(angle:0.61).first == .seaweed)
        precondition(tank.ordered(angle:-0.61).first == .rock)
        let angle = -0.61
        let resident = tank.residentDepth(pose,in:.main,angle:angle)
        precondition(tank.propDepth(.rock,angle:angle) < resident && resident < tank.propDepth(.seaweed,angle:angle))
    }

    static func checkPaintedPortal() {
        var tank = Tank()
        tank.positions = [:]
        let room = Room(u:0,v:0,side:8,level:1)
        let upper = tank.plan.add(room)!
        tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:1,step:0,u:0,v:0),
                                                through:FloorCell(level:1,step:0,u:7,v:7))
        let destination = FloorPoint(site:upper,point:room.floorPoint(CGPoint(x:6.5,y:6.5)))
        var pip = TankMotion()
        pip.prepare(in:tank)
        let initial = pip.position
        pip.walk(to:destination,in:tank)
        precondition(pip.walkTarget == nil && pip.site == .main && pip.position == initial)
        tank.plan.floors.remove(FloorCell(level:1,step:0,u:2,v:5))
        // A floating prop can seal that exact column even though the room
        // layout is connected. Removing it permits travel both ways.
        tank.positions = [.duck:room.floorPoint(CGPoint(x:2.5,y:5.5))]
        tank.plan.homes[.duck] = upper
        pip.walk(to:destination,in:tank)
        precondition(pip.walkTarget == nil && pip.position == initial)
        tank.positions = [:]
        tank.plan.homes = [:]
        let map = HabitatLens(CGSize(width:390,height:520),plan:tank.plan)
        let home = FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:1.5,y:1.5)))
        for goal in [destination,home] {
            pip.walk(to:goal,in:tank)
            precondition(pip.walkTarget == goal)
            var crossed = false
            for _ in 0..<360 {
                _ = pip.advance(1.0/30,tank,lens:map.lens(pip.site),editing:false)
                let depth = pip.sceneDepth(map,in:tank)
                if pip.pose.action == .swim && abs(depth.altitude-1) < 16*Room.pixel/GlassFootprint.height {
                    let grid = room.gridPoint(pip.position)
                    precondition(abs(grid.x-2.5)+abs(grid.y-5.5) < 1e-8)
                    crossed = true
                }
                if pip.arrived { break }
            }
            precondition(crossed && pip.site == goal.site && pip.arrived && pip.grounded)
        }
    }

    // Below the narrow shaft a fountain occupies most of the bottom
    // room. A straight glide toward the room center would hit it.
    static func checkStackedSwim() {
        var tank = Tank()
        let shaft = tank.plan.add(Room(u:2,v:2,side:3,level:-1))!
        let lower = Room(u:2,v:2,side:3,level:-2)
        let bottom = tank.plan.add(lower)!
        let annex = Room(u:5,v:2,side:4,level:-2)
        let exit = tank.plan.add(annex)!
        tank.positions = [.fountain:lower.floorPoint(CGPoint(x:3.5,y:3.5))]
        tank.plan.homes[.fountain] = bottom
        var trapped = tank
        trapped.swimmerSite = bottom
        trapped.swimmer = trapped.point(.fountain)
        var recovered = TankMotion()
        recovered.prepare(in:trapped)
        precondition(recovered.grounded && recovered.site == exit)
        let map = HabitatLens(CGSize(width:390,height:520),plan:tank.plan)
        let start = FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:1.5,y:1.5)))
        let goal = FloorPoint(site:exit,point:annex.floorPoint(CGPoint(x:7.5,y:3.5)))
        let ankle = 16*Room.pixel/GlassFootprint.height
        var pip = TankMotion()
        pip.prepare(in:tank)
        for destination in [goal,start] {
            pip.walk(to:destination,in:tank)
            precondition(pip.walkTarget == destination)
            var seen = Set<Site>()
            for _ in 0..<480 {
                let previous = pip.screenPosition(map)
                _ = pip.advance(1.0/30,tank,lens:map.lens(pip.site),editing:false)
                let now = pip.screenPosition(map)
                precondition(hypot(now.x-previous.x,now.y-previous.y) < map.radius*0.03)
                seen.insert(pip.site)
                if pip.site == bottom {
                    precondition(pip.position.height-ankle >= Decoration.fountain.walkHeightPixels*Room.pixel/GlassFootprint.height)
                }
                if pip.arrived { break }
            }
            precondition(seen.contains(shaft) && seen.contains(bottom))
            precondition(pip.arrived && pip.grounded && pip.site == destination.site)
        }
    }

    static func checkSwimFallback() {
        // The rotated bookshelf fills the width of a 3 × 3 corridor.
        // A low shelf needs an overflight, a raised one an underpass.
        for step in [0,8,6] {
            var tank = Tank()
            let room = Room(u:8,v:2,side:3)
            let key = tank.plan.add(room)!
            let height = FloorCell.height(step)
            if step > 0 {
                tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:0,step:step,u:8,v:2),
                                                        through:FloorCell(level:0,step:step,u:10,v:4))
            }
            func point(_ u: Double) -> TankPoint {
                room.floorPoint(CGPoint(x:u,y:3.5),height:height)
            }
            tank.positions = [.bookshelf:point(9.5)]
            tank.plan.homes[.bookshelf] = key
            tank.facing = [.bookshelf:true]
            let lens = HabitatLens(CGSize(width:390,height:520),plan:tank.plan).lens(key)
            let pixel = Room.pixel/GlassFootprint.height
            var pip = TankMotion()
            pip.site = key
            pip.position = point(8.4)
            pip.position.height += 16*pixel
            let initial = pip.position
            pip.walk(to:FloorPoint(site:key,point:point(10.7)),in:tank)
            if step == 6 {
                // No space on either side, over or under. Never teleport.
                precondition(pip.walkTarget == nil && pip.position == initial)
                continue
            }
            var crossed = false
            for _ in 0..<120 {
                _ = pip.advance(1.0/30,tank,lens:lens,editing:false)
                let p = room.gridPoint(pip.position)
                precondition(pip.position.height+16*pixel <= 1+1e-8)
                if (9...10).contains(p.x) {
                    crossed = true
                    precondition(!pip.grounded && pip.walkFrame == nil)
                    if step == 0 {
                        precondition(pip.position.height-16*pixel > Decoration.bookshelf.walkHeightPixels*pixel)
                    } else {
                        precondition(pip.position.height+16*pixel < height)
                    }
                }
                if pip.arrived { break }
            }
            precondition(crossed && pip.arrived && pip.grounded)
            precondition(abs(room.gridPoint(pip.position).x-10.7) < 1e-8)
        }
    }

    static func checkShelfDeparture() {
        // Test the same three-tile deck as the UI, starting both inside the
        // shelf (after an edit) and just above it.
        var tank = Tank()
        let room = Room.starter
        let lens = TankLens(CGSize(width:390,height:520))
        let pixel = Room.pixel/GlassFootprint.height
        tank.positions = [.bookshelf:TankPoint(-0.0555,0.7955,0.15),
                          .rock:TankPoint(0.01,1.24),.seaweed:TankPoint(-0.09,0.31),
                          .fountain:TankPoint(0.12,0.32)]
        tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:0,step:3,u:0,v:3),
                                                through:FloorCell(level:0,step:3,u:7,v:5))
        let first = FloorPoint(site:.main,point:room.floorPoint(CGPoint(x:1.1,y:5.2),height:0.15))
        let second = FloorPoint(site:.main,point:room.floorPoint(CGPoint(x:7.1,y:3.25),height:0.15))
        for height in [0.35,0.8] {
            var pip = TankMotion()
            pip.position = room.floorPoint(CGPoint(x:4,y:4.6),height:height)
            let start = pip.position
            for target in [first,second] {
                pip.walk(to:target,in:tank)
                precondition(pip.walkTarget == target)
                for _ in 0..<220 {
                    _ = pip.advance(1.0/30,tank,lens:lens,editing:false)
                    let p = room.gridPoint(pip.position)
                    if (3.5...4.5).contains(p.x) && (3...6.2).contains(p.y) {
                        precondition(!pip.grounded)
                        if pip.position.height < 0.15+(43+16)*pixel {
                            precondition(pip.position.x == start.x && pip.position.depth == start.depth)
                        }
                    }
                    if pip.arrived { break }
                }
                precondition(pip.arrived && pip.grounded)
            }
        }

        // A high object can leave enough water underneath to walk there.
        // Descending at identical grid coordinates would cross its body.
        tank = Tank()
        tank.positions = [.camera:TankPoint(0,0.74,0.4)]
        var pip = TankMotion()
        pip.position = TankPoint(0,0.74,0.81)
        pip.walk(to:FloorPoint(site:.main,point:TankPoint(0,0.74)),in:tank)
        precondition(pip.walkTarget != nil)
        for _ in 0..<120 {
            _ = pip.advance(1.0/30,tank,lens:lens,editing:false)
            let p = room.gridPoint(pip.position)
            if abs(p.x-4) <= 7.0/12 && abs(p.y-4) <= 6.0/12 {
                precondition(pip.position.height-16*pixel >= 0.4+18*pixel || pip.position.height+16*pixel <= 0.4)
            }
            if pip.arrived { break }
        }
        precondition(pip.arrived && pip.grounded)

        // A shelf in an upper room must never receive a swimmer inside
        // its body. If the center is blocked, use another open column.
        for step in [8,6] {
            tank = Tank()
            let upper = tank.plan.add(Room(u:0,v:0,side:8,level:1))!
            let height = FloorCell.height(step)
            tank.plan.floors = tank.plan.floorPatch(from:FloorCell(level:1,step:step,u:1,v:2),
                                                    through:FloorCell(level:1,step:step,u:6,v:5))
            tank.positions = [.bookshelf:TankPoint(0,0.74,height)]
            tank.plan.homes[.bookshelf] = upper
            let target = FloorPoint(site:upper,point:room.floorPoint(CGPoint(x:6.6,y:4),height:height))
            pip = TankMotion()
            pip.walk(to:target,in:tank)
            precondition(pip.walkTarget == target)
            for _ in 0..<260 {
                _ = pip.advance(1.0/30,tank,lens:lens,editing:false)
                if pip.site != upper { continue }
                var p = pip.position
                p.height -= 16*pixel
                let foot = FloorPoint(site:upper,point:p)
                precondition(tank.swimClearance(from:foot,to:foot) == nil)
                if pip.arrived { break }
            }
            precondition(pip.site == upper && pip.arrived && pip.grounded)
        }
    }

    static func checkFloorEdits() throws {
        var tank = Tank()
        tank.positions[.fountain]?.height = 0.437
        let legacy = tank.point(.fountain)
        let tile = FloorCell(level:0,step:10,u:4,v:4)
        tank.plan.floors.insert(tile)
        let hit = FloorPoint(site:.main,point:Room.starter.floorPoint(CGPoint(x:4.5,y:4.5),height:tile.height))
        tank.placeOnFloor(.rock,at:hit)
        precondition(tank.point(.rock) == hit.point)
        let data = try JSONEncoder().encode(tank)
        var restored = Tank.decode(data)!
        precondition(restored == tank)
        var layout = restored.plan
        layout.floors.remove(tile)
        restored.applyLayout(layout)
        precondition(restored.point(.rock).height == 0 && restored.point(.fountain) == legacy)
        let lower = layout.add(Room(u:0,v:0,side:8,level:-1))!
        restored.applyLayout(layout)
        precondition(restored.plan.home(.rock) == lower && restored.point(.rock).height == 0)
        precondition(restored.point(.fountain) == legacy)
    }

    static func checkWallPlants() throws {
        let old = Data(#"{"started":90,"floors":[],"walls":[]}"#.utf8)
        var care = try JSONDecoder().decode(SurfaceCare.self,from:old)
        precondition(care.plants.isEmpty)
        let rear = WallCell(level:0,u:2,v:0,alongU:true,front:false,row:6)
        let front = WallCell(level:0,u:8,v:2,alongU:false,front:true,row:5)
        precondition(!care.plant(.pearlVines,on:.ceiling(level:0,u:1,v:1)))
        for species in WallSpecies.allCases {
            precondition(care.plant(species,on:rear,hour:100))
            precondition(!care.plant(species,on:rear,hour:107))
            let root = care.plants[rear]!
            precondition(root.growth(at:99) == 0 && root.growth(at:112) == 0.5)
            precondition(root.growth(at:124) == 1 && root.growth(at:2000) == 1)
            care.applyAlgae(to:rear,adding:true,seed:42,hour:102,strength:1)
            care.applyAlgae(to:rear,adding:false,seed:42,hour:103,strength:1)
            precondition(care.plants[rear] == root)
            let algae = care.walls
            precondition(care.plant(species,on:rear,hour:107,ageHours:100))
            precondition(care.plants[rear]!.growth(at:107) == 1)
            precondition(!care.plant(species,on:rear,hour:150,ageHours:24))
            precondition(care.plant(species,on:rear,hour:150,ageHours:-1))
            precondition(care.plants[rear]!.growth(at:150) == 0)
            precondition(care.plant(species,on:rear,hour:150,ageHours:12))
            precondition(!care.plant(species,on:rear,hour:153))
            precondition(care.plants[rear]!.growth(at:156) == 0.75 && care.walls == algae)
        }
        precondition(care.plant(.mossLedges,on:front,hour:121,ageHours:6))
        var tank = Tank()
        tank.care = care
        let data = try JSONEncoder().encode(tank)
        var restored = Tank.decode(data)!
        precondition(restored == tank && restored.care!.plants[front]!.growth(at:127) == 0.5)
        precondition(restored.care!.plants[rear]!.growth(at:162) == 1)
        var plan = tank.plan
        precondition(plan.add(Room(u:8,v:0,side:8)) != nil)
        restored.applyLayout(plan)
        precondition(restored.care!.plants[front] == nil && restored.care!.plants[rear] != nil)
        precondition(restored.care!.plant(nil,on:rear))
        precondition(!restored.care!.plant(nil,on:rear) && restored.care!.plants.isEmpty)
        precondition(restored.care!.walls == care.walls)
    }

    static func checkGrassLength() throws {
        let legacy = Data(#"{"material":"grass","rgb":65280,"coverage":0.5,"reefOpacity":0.25}"#.utf8)
        let decoded = try JSONDecoder().decode(FloorFinish.self,from:legacy)
        precondition(decoded == FloorFinish(material:.grass,rgb:0x00ff00,coverage:0.5,reefOpacity:0.25))
        precondition(decoded.grassPixels(at:100) == 10 && decoded.grassPixels(at:400) == 10)

        let cell = FloorCell(level:0,step:0,u:4,v:3)
        let other = FloorCell(level:0,step:0,u:4,v:4)
        var care = SurfaceCare(started:100)
        let seed = FloorFinish(material:.grass,rgb:0x00ff00,grassLength:.grow)
        let tint = FloorFinish(material:.grass,rgb:0xff0000,grassLength:.grow)
        let clean = FloorFinish(material:.bare,rgb:0)
        care.applyFloor(to:cell,finish:seed,strength:0.25,hour:120)
        care.applyFloor(to:cell,finish:tint,strength:0.25,hour:128)
        care.applyFloor(to:other,finish:seed,strength:0.25,hour:128)
        let patch = care.floors[cell]!
        precondition(patch.rgb == 0x40bf00 && patch.coverage == 0.5 && patch.reefOpacity == 0.5)
        precondition(patch.grassPixels(at:119) == 5 && patch.grassPixels(at:121) == 5.5)
        precondition(patch.grassPixels(at:128) == 9 && care.floors[other]?.grassPixels(at:128) == 5)
        precondition(patch.grassPixels(at:144) == 17 && patch.grassPixels(at:1000) == 17)

        // Both fade tools preserve growth as long as any grass survives.
        care.applyFloor(to:cell,finish:clean,strength:0.125,hour:130)
        care.applyFloor(to:cell,finish:nil,strength:0.125,hour:131)
        precondition(care.floors[cell]?.grassPixels(at:132) == 11 && care.floors[cell]?.coverage == 0.25)
        var tank = Tank()
        tank.care = care
        let data = try JSONEncoder().encode(tank)
        precondition(Tank.decode(data) == tank)
        care.applyFloor(to:cell,finish:clean,strength:0.25,hour:145)
        care.applyFloor(to:cell,finish:seed,strength:0.25,hour:146)
        precondition(care.floors[cell]?.grassPixels(at:146) == 5)

        // Changing only the length on a solid patch still counts as a brush edit.
        for (length,pixels) in [(GrassLength.short,5.0),(.tall,17.0),(.medium,10.0)] {
            let fixed = FloorFinish(material:.grass,rgb:seed.rgb,grassLength:length)
            precondition(care.applyFloor(to:cell,finish:fixed,strength:1,hour:150))
            precondition(care.floors[cell] == fixed && fixed.grassPixels(at:2000) == pixels)
            precondition(!care.applyFloor(to:cell,finish:fixed,strength:0.25,hour:151))
        }
    }

    static func checkEditorCamera() {
        var plan = Habitat()
        _ = plan.add(plan.vertical(from:.main,delta:1,side:8)!)
        let play = CGSize(width:390,height:654)
        let editor = CGSize(width:390,height:474)
        var view = TankViewport()
        view.referenceSize = editor
        view.resize(to:1.25)
        let start = HabitatLens(editor,plan:plan,viewport:view)
        view.resize(to:1)
        let back = HabitatLens(play,plan:plan,viewport:view)
        precondition(abs(back.radius*1.25-start.radius) < 1e-7)
        precondition(HabitatLens(play,plan:plan).radius > back.radius)
        view.resize(to:2)
        view.pan(by:CGSize(width:39,height:96),in:play)
        let a = HabitatLens(play,plan:plan,viewport:view)
        let b = HabitatLens(editor,plan:plan,viewport:view)
        precondition(a.radius == b.radius && a.origin.x == b.origin.x)
        precondition(abs((a.origin.y-play.height/2)-(b.origin.y-editor.height/2)) < 1e-7)
        let point = a.center(.main)
        view.pinch(by:1.1,around:point,in:play)
        let pinned = HabitatLens(play,plan:plan,viewport:view).center(.main)
        precondition(hypot(pinned.x-point.x,pinned.y-point.y) < 1e-7)
    }

    static func checkCoastalFurniture() throws {
        let ids: [Decoration] = [.armchair,.table,.tv,.stool,.nightstand,.nook,.rug,.tub,.hamper]
        precondition(Decoration.allCases.count == 26)
        let lens = TankLens(CGSize(width:390,height:520))
        func visit(_ kind: Decoration, in tank: Tank) -> TankMotion {
            var motion = TankMotion()
            motion.visit(kind,tank,requested:true)
            for _ in 0..<360 {
                if motion.advance(1/30.0,tank,lens:lens,editing:false) != nil { return motion }
            }
            preconditionFailure("Visit failed for \(kind)")
        }
        for id in ids {
            for flip in [false,true] {
                var tank = Tank()
                tank.positions = [id:TankPoint(0,0.74)]
                tank.facing = [id:flip]
                let pip = visit(id,in:tank)
                precondition(pip.currentProp == id)
                if id == .rug { precondition(pip.pose.sandAngel && !pip.asleep) }
                if id == .armchair { precondition(pip.pose.frame == SpritePose.crossedAnkles) }
                let artwork = tank.residents[0].look.pixels(closedEyes:false,pose:pip.pose.still)
                precondition(artwork.contains { $0 != 0 })
                if tank.restingPose(for:id).action == .sit {
                    precondition(pip.position == tank.restingCenter(for:id))
                    precondition(pip.pose.facing == (flip ? .right : .left))
                }
            }
        }
        for host in [Decoration.table,.desk,.nightstand,.bookshelf] {
            var tank = Tank()
            let side = tank.plan.add(Room(u:8,v:0,side:6))!
            tank.addObject(host,in:.main)
            precondition(tank.attach(.duck,to:host,slot:0))
            precondition(!tank.attach(.lamp,to:host,slot:0))
            precondition(!tank.attach(.armchair,to:host,slot:1))
            precondition(tank.attach(.lamp,to:host,slot:1))
            let a = tank.point(.duck)
            tank.turn(host)
            precondition(a != tank.point(.duck) && tank.displayed(on:host).count == 2)
            tank.placeOnFloor(host,at:FloorPoint(site:side,point:TankPoint(0,0.74)))
            tank.setLayer(.front,for:host)
            precondition(tank.plan.home(.lamp) == side)
            precondition(tank.point(.duck) == tank.displayPoint(on:host,slot:0))
            for angle: Double? in [nil,-0.5,0.8] {
                precondition(tank.propDepth(.lamp,angle:angle) > tank.propDepth(host,angle:angle))
            }
            precondition(tank.attach(.oyster,to:host,slot:Attachment.drawer) == host.hasDrawer)
            if host.hasDrawer {
                precondition(!tank.canSteal(host) && !tank.placed.contains(.oyster))
                let before = tank
                tank.addObject(.oyster,in:.main)
                tank.putAway(host)
                precondition(tank == before)
                let data = try JSONEncoder().encode(tank)
                precondition(Tank.decode(data) == tank)
                tank.putAway(.oyster)
                precondition(tank.drawerContents(of:host).isEmpty)
            }
            precondition(tank.canSteal(host))
            tank.placeOnFloor(.duck,at:FloorPoint(site:.main,point:TankPoint(0,0.64)))
            precondition(tank.attachments?[.duck] == nil && tank.placed.contains(.duck))
            tank.putAway(host)
            precondition(tank.attachments == nil && !tank.placed.contains(.lamp))
        }
        var high = Tank()
        high.place(.bookshelf,at:TankPoint(0,0.74,0.75))
        precondition(!high.attach(.duck,to:.bookshelf,slot:0))
        high.place(.bookshelf,at:TankPoint(0,0.74))
        precondition(high.attach(.duck,to:.bookshelf,slot:0))
        let lower = high
        high.place(.bookshelf,at:TankPoint(0,0.74,0.75))
        precondition(high == lower)
        var room = Tank()
        room.positions = [.armchair:TankPoint(0.23,0.54),.tv:TankPoint(-0.25,0.56),.stool:TankPoint(0.08,0.69)]
        let watched = visit(.tv,in:room)
        precondition(watched.currentProp == .armchair && watched.companions == [.tv,.stool])
        precondition(watched.pose.frame == SpritePose.feetUp)
        let moment = Moment(kind:.armchair,started:.now,activitySource:.tv)
        precondition(moment.caption == Decoration.tv.activity && moment.kind == .armchair)
        room.turn(.armchair)
        precondition(room.companions(for:.armchair).isEmpty)
        room.positions = [.bed:TankPoint(0,0.55),.nightstand:TankPoint(0.2,0.63),.tub:TankPoint(0,0.74),
                          .nook:TankPoint(0.12,0.84),.bookshelf:TankPoint(0.29,0.73)]
        precondition(room.attach(.lamp,to:.nightstand,slot:0))
        precondition(room.attach(.duck,to:.nightstand,slot:1))
        precondition(room.companions(for:.bed) == [.nightstand])
        precondition(room.companions(for:.nook) == [.lamp,.bookshelf])
        precondition(room.companions(for:.tub) == [.duck])
        room.attach(.duck,to:.nightstand,slot:Attachment.drawer)
        precondition(room.companions(for:.tub).isEmpty)
        var home = Tank()
        home.addObject(.stool,in:.main)
        home.residents[0].respond(to:.stool)
        let data = try JSONEncoder().encode(home)
        precondition(Tank.decode(data)?.residents[0].favorites?[.stool] == 1)
        var motion = TankMotion()
        let person = home.residents[0]
        precondition(motion.idleWeight(for:.stool,person:person) > motion.idleWeight(for:.rug,person:person))
        for _ in 0..<12000 {
            let event = motion.advance(0.1,home,lens:lens,editing:false)
            precondition(event == nil)
            if motion.currentProp == .stool { return }
        }
        preconditionFailure("Pip never visits the only available furniture when idle")
    }

    static func main() throws {
        try checkCoastalFurniture()
        checkEditorCamera()
        try checkPropBounds()
        try checkFloorEdits()
        try checkGrassLength()
        try checkWallPlants()
        checkWalking()
        checkSteps()
        checkRoutesAndPoses()
        checkContactClearance()
        checkIdleWalks()
        try checkLayers()
        checkStackedSwim()
        checkSwimFallback()
        checkPaintedPortal()
        checkShelfDeparture()
        let legacy = try JSONEncoder().encode(OldSave())
        guard var tank = Tank.decode(legacy) else { fatalError("Migration failed") }
        precondition(tank.glass == GlassOpacity())
        let previous = try JSONEncoder().encode(tank)
        precondition(Tank.decode(previous)?.glass == GlassOpacity())
        tank.glass = GlassOpacity(front:0,back:0.72,floor:1,ceiling:0.18)
        let tuned = try JSONEncoder().encode(tank)
        precondition(Tank.decode(tuned) == tank)
        tank.glass = GlassOpacity(front:-1,back:3,floor:2,ceiling:-0.1)
        precondition(tank.glass == GlassOpacity(front:0,back:1,floor:1,ceiling:0))
        tank.glass = GlassOpacity()
        precondition(tank == Tank.decode(previous))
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
        precondition(camera.zoom == 0.7)
        for zoom in [0.7,1.0] {
            camera = TankViewport()
            camera.resize(to:zoom)
            camera.pan(by:CGSize(width:39,height:-52),in:size)
            precondition(camera.zoom == zoom && camera.x == 0.1 && camera.y == -0.1)
        }
        camera = TankViewport()
        precondition(camera.zoom == 1 && camera.x == 0 && camera.y == 0)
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
            // Exercise each hanging prop on its own. Stacking a shelf
            // directly on top of the bed now blocks access to that bed.
            for kind in Decoration.allCases {
                var tank = tank
                tank.positions = [kind:TankPoint(-0.59, 0.81, 0.76).inside()]
                var motion = TankMotion()
                motion.visit(kind, tank, requested: true)
                var events: [Decoration] = []
                for _ in 0..<150 {
                    if let event = motion.advance(1.0/30, tank, lens: lens, editing: false) {
                        events.append(event)
                    }
                }
                precondition(events == [kind],"\(kind) at zoom \(zoom) emitted \(events), ended \(motion.activity) \(motion.pose)")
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
        print("Glass, branches, loops, pan, zoom, placement, floor edits, persistence, expansion, walking, steps, swim clearance and visits passed.")
    }
}
