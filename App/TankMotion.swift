import Foundation
import CoreGraphics

/// The jump edge survives a tap shorter than a simulation tick.
struct VisitInput {
    var stick = CGSize.zero
    var jump = false
    var held = false
}

/// Plan in support coordinates. A swimming waypoint stores the body center
/// instead, so the same sprite anchor crosses a portal in either direction.
struct TankMotion {
    enum Activity: Equatable { case roam, visit(Decoration), walk, greet }
    private enum Leg {
        case walk(FloorPoint), swim(FloorPoint), launch, land
    }

    var site = Site.main
    var position = TankPoint.home
    private(set) var pose = SpritePose()
    private(set) var activity = Activity.roam
    private(set) var arrived = false
    private(set) var grounded = false
    private(set) var stepLift = 0.0
    private(set) var walkTarget: FloorPoint?
    private(set) var until = 0.0
    private(set) var clock = 0.0
    private(set) var heartUntil = 0.0
    private(set) var activeUntil: [Decoration:Double] = [:]
    private(set) var lampLit = false
    private(set) var mirrorLook: Resident?
    private(set) var lastSuggestion: Decoration?
    private(set) var pearlGlints = Set<Decoration>()
    private(set) var companions: Set<Decoration> = []
    var allowsAutonomousVisits = true

    private var prepared = false
    private var visitDuration = 1.0
    private var legs: ArraySlice<Leg> = []
    private var transitionTime = 0.0
    private var strideDistance = 0.0
    private var strokeDistance = 0.0
    private var lastLearned = -10.0
    private var requestedMoment: Decoration?
    private var jumpUntil = 0.0
    private var lastActivity: Decoration?
    private var approachCenter = TankPoint.home
    private var dismount: (kind: Decoration, progress: Double)?
    private static let pixel = Room.pixel/GlassFootprint.height
    private static let ankle = 16*pixel
    private static let idlePause = 4.0

    var facingLeft: Bool { pose.facing == .left }
    var walkFrame: Int? {
        grounded && !arrived && (pose.action == .walk || pose.action == .climb) ? pose.frame : nil
    }
    var hidden: Bool { currentProp == .seaweed }
    var asleep: Bool { (currentProp == .bed || currentProp == .rock) && pose.action == .sleep && pose.frame == 3 && actionProgress < 0.82 }
    var chasing: Bool { currentProp == .fountain }
    var currentProp: Decoration? {
        if arrived, case let .visit(kind) = activity { return kind }
        return nil
    }
    var actionProgress: Double {
        guard currentProp != nil else { return 0 }
        return max(0,min(1,1 - (until-clock)/visitDuration))
    }
    var duckOffset: CGSize {
        guard currentProp == .duck else { return .zero }
        let t = actionProgress*2*Double.pi
        return CGSize(width:sin(t)*0.31, height:(cos(t)-1)*0.09)
    }
    var path: [Site] {
        guard case .swim = legs.first else { return [] }
        var result: [Site] = []
        for leg in legs {
            guard case .swim(let p) = leg else { break }
            if p.site != (result.last ?? site) { result.append(p.site) }
        }
        return result
    }

    func transitSize(_ map: HabitatLens) -> Double { map.lens(site).swimmerSize(position) }
    func screenPosition(_ map: HabitatLens) -> CGPoint { map.lens(site).project(position) }
    func sceneDepth(_ map: HabitatLens, in tank: Tank) -> SceneDepth {
        tank.residentDepth(position,in:site,visiting:currentProp ?? dismount?.kind,stepLift:stepLift)
    }

    private static func standing(at foot: FloorPoint, lift: Double = 0) -> TankPoint {
        var p = foot.point
        p.height += ankle + lift
        return p
    }

    private mutating func plant(_ foot: FloorPoint, in tank: Tank) {
        site = foot.site
        stepLift = tank.stepLift(at:foot)
        position = Self.standing(at:foot,lift:stepLift)
        grounded = true
    }

    mutating func prepare(in tank: Tank) {
        guard !prepared else { return }
        prepared = true
        site = tank.swimmerSite ?? .main
        position = tank.swimmer
        resetTrip(in:tank)
    }

    mutating func resetTrip(in tank: Tank) {
        prepared = true
        if !tank.plan.rooms.contains(site) { site = .main; position = .home }
        legs = []
        dismount = nil
        companions = []
        activeUntil = [:]
        walkTarget = nil
        requestedMoment = nil
        jumpUntil = 0
        pose = SpritePose()
        activity = .roam
        arrived = true
        until = clock+Self.idlePause
        // Preserve off-grid taps and mid-step saves exactly. Only search for
        // another standing spot if the support or its headroom disappeared.
        for step in FloorCell.steps.reversed() {
            let p = TankPoint(position.x,position.depth,FloorCell.height(step))
            let foot = FloorPoint(site:site,point:p)
            guard tank.plan.supports(foot), tank.walkRoute(from:foot,to:foot) == [foot] else { continue }
            let lift = tank.stepLift(at:foot)
            if abs(Self.standing(at:foot,lift:lift).height-position.height) < 1e-8 {
                stepLift = lift
                grounded = true
                return
            }
        }
        let local = tank.walkingSpots(in:site)
        if let room = tank.plan.sections[site] {
            // A small room can be entirely occupied after an edit. Recover
            // beside it instead of selecting the first room on the top level.
            let spots = local.isEmpty ? tank.plan.sites.filter { $0 != site }.flatMap { tank.walkingSpots(in:$0) } : local
            let origin = room.gridPoint(position)
            func distance(_ foot: FloorPoint) -> Double {
                guard let other = tank.plan.sections[foot.site] else { return .infinity }
                let p = other.gridPoint(foot.point)
                let dz = Double(other.level-room.level)+foot.point.height+Self.ankle-position.height
                return hypot(p.x-origin.x,p.y-origin.y)+abs(dz)*GlassFootprint.height/Room.unit
            }
            if let foot = spots.min(by:{ distance($0) < distance($1) }) {
                plant(foot,in:tank)
                return
            }
        }
        // No standable surface remains in a completely packed tank.
        grounded = false
        stepLift = 0
        pose.action = .swim
    }

    private static func heading(dx: Double, dy: Double, fallback: SpriteFacing) -> SpriteFacing {
        if abs(dx)+abs(dy) < 1e-8 { return fallback }
        if abs(dx) > abs(dy) { return dx < 0 ? .left : .right }
        return dy < 0 ? .up : .down
    }

    mutating func visit(_ prop: Decoration, _ tank: Tank, requested: Bool = false) {
        guard tank.placed.contains(prop) else { return }
        prepare(in:tank)
        // Use the actual seat as the depth and widget host. A blocked seat
        // never prevents Pip from watching beside the screen.
        if prop == .tv {
            for seat in [Decoration.armchair, .couch] where tank.companions(for:seat).contains(.tv) {
                guard let route = visitRoute(to:seat,in:tank) else { continue }
                begin(route,activity:.visit(seat))
                requestedMoment = requested ? prop : nil
                return
            }
        }
        guard let route = visitRoute(to:prop,in:tank) else { return }
        if requested && Decoration.starters.contains(prop) { lastSuggestion = prop }
        begin(route,activity:.visit(prop))
        requestedMoment = requested ? prop : nil
    }

    private func visitRoute(to prop: Decoration, in tank: Tank) -> [Leg]? {
        let home = tank.plan.home(prop)
        // Prefer a position reachable entirely on foot. A second valid side
        // can spare Pip a swim when the first is across a gap.
        var choice: [Leg]?
        for foot in tank.visitSpots(for:prop) {
            guard let route = plan(to:foot,in:tank) else { continue }
            if !route.contains(where:{ if case .swim = $0 { true } else { false } }) {
                choice = route
                break
            }
            if choice == nil { choice = route }
        }
        // A legacy prop may be suspended over an open stack. There is no
        // floor to invent beneath it. Swim to the interaction in that case.
        if choice == nil {
            for spot in tank.visitSpots(for:prop,supported:false) {
                var p = Self.standing(at:spot)
                p.height = min(p.height,1-Self.ankle)
                choice = swim(to:FloorPoint(site:home,point:p),in:tank)
                if choice != nil { break }
            }
        }
        // A large fountain can fill every column of a tiny room.
        // Try reaching from above, or from below a raised object.
        if choice == nil && tank.restingPose(for:prop).action == .reach {
            var p = tank.point(prop)
            for h in [p.height + (prop.walkHeightPixels+16)*Self.pixel,p.height-Self.ankle]
            where h >= Self.ankle && h <= 1-Self.ankle {
                p.height = h
                choice = swim(to:FloorPoint(site:home,point:p),in:tank)
                if choice != nil { break }
            }
        }
        return choice
    }

    mutating func tapProp(_ prop: Decoration, in tank: Tank) -> Decoration? {
        guard tank.placed.contains(prop) else { return nil }
        if let host = currentProp, host == prop || (prop == .tv && companions.contains(.tv)),
           asleep || host.isLoungePiece || prop == .tv {
            heartUntil = clock+1
            // Mirror an unfinished climb at its current frame too.
            until = min(until,clock + visitDuration*0.18*contactProgress)
            activeUntil[host] = until
            requestedMoment = nil
            if pose.action == .sleep { pose.frame = 2 }
            return nil
        }
        activeUntil[prop] = clock + 1.7
        visit(prop,tank,requested:true)
        if clock-lastLearned > 3 { lastLearned=clock; return prop }
        return nil
    }

    mutating func greet() {
        heartUntil = clock+1.25
        guard legs.isEmpty, currentProp == nil else { return }
        activity = .greet
        until = heartUntil
    }

    // Walk routes begin at the first reachable landing. When Pip is on the
    // wrong side of a barrier, swim there without dragging his feet through it.
    // The approach stores absolute foot heights, independent of the walk grid.
    private static func swimApproach(from origin: FloorPoint, to landing: FloorPoint,
                                     through rooms: [Site], in tank: Tank) -> [FloorPoint]? {
        func at(_ point: FloorPoint, _ height: Double) -> FloorPoint {
            var p = point.point
            p.height = height
            return FloorPoint(site:point.site,point:p)
        }
        let feet = at(origin,origin.point.height-ankle)
        let end = landing
        let ceiling = 1-2*ankle, low = 0.02
        func clear(_ a: FloorPoint, _ b: FloorPoint) -> Bool {
            tank.swimClearance(from:a,to:b) == nil
        }
        // A prop visit or edit can leave Pip inside furniture. Permit only
        // the initial vertical escape, then check every leg normally.
        var start = feet
        var escape: [FloorPoint] = []
        if let exit = tank.swimClearance(from:feet,to:feet) {
            // A high shelf may leave room only below it. Verify that Pip's
            // full body fits before committing to the downward escape.
            let h = exit <= ceiling ? exit : low
            start = at(feet,h)
            guard clear(start,start) else { return nil }
            escape = [start]
        }
        if start.site == end.site && start.point.x == end.point.x && start.point.depth == end.point.depth,
           clear(start,end) {
            return escape
        }
        var waypoints = [start]
        for next in rooms {
            let previous = waypoints.last!.site
            guard let a = tank.plan.sections[previous], let b = tank.plan.sections[next],
                  let mid = tank.plan.swimPortal(from:a,to:b) else { return nil }
            waypoints.append(FloorPoint(site:previous,point:a.floorPoint(mid)))
            waypoints.append(FloorPoint(site:next,point:b.floorPoint(mid)))
        }
        waypoints.append(end)

        var cruise = min(ceiling,max(0.3,start.point.height,end.point.height))
        for (a,b) in zip(waypoints,waypoints.dropFirst()) {
            if let height = tank.swimClearance(from:at(a,cruise),to:at(b,cruise)) {
                cruise = max(cruise,height)
            }
        }
        // Check the ascent and descent too. A raised obstacle may leave more
        // room underneath it than above it. Never exceed the water column.
        for h in [cruise,ceiling,low] where h <= ceiling {
            let path = waypoints.map { at($0,h) }
            let line = [start]+path+[end]
            if zip(line,line.dropFirst()).allSatisfy({ clear($0,$1) }) { return escape+path }
        }
        // A wall reaching the roof can still leave water around either end
        // even where the painted floor is too narrow to walk around it.
        guard rooms.isEmpty, let room = tank.plan.sections[start.site] else { return nil }
        let a = room.gridPoint(start.point), b = room.gridPoint(end.point)
        func point(_ x: Double, _ y: Double) -> FloorPoint {
            FloorPoint(site:start.site,point:room.floorPoint(CGPoint(x:x,y:y),height:0.3))
        }
        for offset in [0.5,Double(room.side)-0.5] {
            let u = Double(room.u)+offset, v = Double(room.v)+offset
            for (p,q) in [(point(u,a.y),point(u,b.y)),(point(a.x,v),point(b.x,v))] {
                // Leave the footprint before changing depth when swimming
                // from above to below a raised piece (or the reverse).
                for (h,k) in [(0.3,0.3),(start.point.height,end.point.height)] {
                    let path = [at(p,h),at(q,h),at(q,k)]
                    let line = [start]+path+[end]
                    if zip(line,line.dropFirst()).allSatisfy({ clear($0,$1) }) { return escape+path }
                }
            }
        }
        return nil
    }

    /// One route serves floor taps, interactions and autonomous movement.
    /// Search backwards from each island to walk all the way to its edge.
    private var departure: FloorPoint {
        FloorPoint(site:site,point:currentProp != nil || dismount != nil ? approachCenter : position)
    }

    private func plan(to target: FloorPoint, in tank: Tank, allowSwim: Bool = true) -> [Leg]? {
        let origin = departure
        guard let suffix = tank.walkRoute(from:origin,to:target),
              let landing = suffix.first, suffix.last == target else { return nil }
        let standing = Self.standing(at:landing,lift:tank.stepLift(at:landing))
        if landing.site == site && origin.point.x == standing.x && origin.point.depth == standing.depth
            && abs(origin.point.height-standing.height) < 1e-8 { return suffix.map(Leg.walk) }
        guard allowSwim else { return nil }

        var start = origin
        var result: [Leg] = []
        if grounded {
            var base = origin.point
            base.height -= Self.ankle+stepLift
            if let step = FloorCell.step(at:base.height) {
                base.height = FloorCell.height(step)
                let foot = FloorPoint(site:site,point:base)
                if let prefix = tank.walkRoute(from:landing,to:foot),
                   prefix.last == foot, let edge = prefix.first {
                    result += prefix.reversed().map(Leg.walk)
                    start = FloorPoint(site:edge.site,point:Self.standing(at:edge,lift:tank.stepLift(at:edge)))
                }
            }
        }
        let endpoint = FloorPoint(site:landing.site,point:standing)
        guard let crossing = swim(from:start,to:endpoint,in:tank) else { return nil }
        return result + crossing + [.land] + suffix.map(Leg.walk)
    }

    /// A portal has two coordinate descriptions at one physical point.
    /// No simultaneous change of site and visible position is necessary.
    private func swim(from start: FloorPoint? = nil, to end: FloorPoint, in tank: Tank) -> [Leg]? {
        let origin = start ?? departure
        let rooms = tank.plan.route(from:origin.site,to:end.site)
        guard origin.site == end.site || !rooms.isEmpty else { return nil }
        let launch: [Leg] = grounded ? [.launch] : []
        func feet(_ center: FloorPoint) -> FloorPoint {
            var p = center.point
            p.height -= Self.ankle
            return FloorPoint(site:center.site,point:p)
        }
        func approach(_ start: FloorPoint, _ finish: FloorPoint, through sites: [Site] = []) -> [Leg]? {
            guard let path = Self.swimApproach(from:start,to:feet(finish),through:sites,in:tank) else { return nil }
            return path.map { Leg.swim(FloorPoint(site:$0.site,point:Self.standing(at:$0))) } + [.swim(finish)]
        }
        let level = tank.plan.sections[origin.site]?.level
        if rooms.allSatisfy({ tank.plan.sections[$0]?.level == level }) {
            if let path = approach(origin,end,through:rooms) { return launch+path }
            if rooms.isEmpty { return nil }
        }

        // Never travel via an unchecked room center. Each portal is a pair
        // of equal world coordinates, with a straight approach and exit
        // until the entire body has crossed a floor. Backtrack if an exit
        // cannot reach the next opening. Try each outgoing column just once.
        var rejected = Array(repeating:Set<Int>(),count:rooms.count)
        func cross(_ index: Int, _ entry: FloorPoint) -> [Leg]? {
            guard index < rooms.count else { return approach(entry,end) }
            let next = rooms[index]
            guard let a = tank.plan.sections[entry.site], let b = tank.plan.sections[next] else { return nil }
            let delta = Double(b.level-a.level)
            let heights = delta == 0 ? [0.5,1-Self.ankle,Self.ankle+0.02] : [max(0,delta)]
            let openings = tank.plan.swimOpenings(from:a,to:b)
            for (i,mid) in openings.enumerated() {
                for (j,h) in heights.enumerated() {
                    let key = i*heights.count+j
                    if rejected[index].contains(key) { continue }
                    func point(_ room: Room, _ site: Site, _ height: Double) -> FloorPoint {
                        FloorPoint(site:site,point:room.floorPoint(mid,height:height))
                    }
                    let before = point(a,entry.site,h-delta*Self.ankle)
                    let after = point(b,next,h-delta*(1-Self.ankle))
                    guard tank.swimClearance(from:feet(before),to:feet(before)) == nil,
                          tank.swimClearance(from:feet(after),to:feet(after)) == nil else {
                        rejected[index].insert(key)
                        continue
                    }
                    guard let path = approach(entry,before) else { continue }
                    guard let tail = cross(index+1,after) else {
                        rejected[index].insert(key)
                        continue
                    }
                    if delta == 0 { return path+[.swim(after)]+tail }
                    let seam = [Leg.swim(point(a,entry.site,h)),.swim(point(b,next,h-delta))]
                    return path+seam+[.swim(after)]+tail
                }
            }
            return nil
        }
        guard let path = cross(0,origin) else { return nil }
        return launch+path
    }

    private mutating func begin(_ route: [Leg], activity: Activity, target: FloorPoint? = nil) {
        if let kind = currentProp {
            activeUntil[kind] = nil
            if position != approachCenter { dismount = (kind,contactProgress) }
        }
        companions = []
        prepared = true
        legs = route[...]
        transitionTime = 0
        walkTarget = target
        self.activity = activity
        arrived = false
        requestedMoment = nil
        until = .infinity
    }

    mutating func walkFromTap(to hit: FloorPoint, in tank: Tank) {
        walk(to:tank.plan.walkingTarget(for:hit),in:tank)
    }

    mutating func walk(to target: FloorPoint, in tank: Tank) {
        _ = startWalk(to:target,in:tank,requested:true,allowSwim:true)
    }

    private mutating func startWalk(to target: FloorPoint, in tank: Tank, requested: Bool, allowSwim: Bool) -> Bool {
        guard let route = plan(to:target,in:tank,allowSwim:allowSwim) else { return false }
        // Only a tap should draw the destination ring or save a completed walk.
        begin(route,activity:requested ? .walk : .roam,target:requested ? target : nil)
        return true
    }

    private mutating func travel(_ dt: Double, in tank: Tank) {
        var time = dt
        if let (kind,t) = dismount {
            let remaining = max(0,t-dt/0.45)
            interact(kind,in:tank,progress:remaining)
            if remaining > 0 {
                dismount = (kind,remaining)
                return
            }
            dismount = nil
            position = approachCenter
            time = max(0,time-t*0.45)
        }
        while let leg = legs.first {
            let next: FloorPoint
            let walking: Bool
            switch leg {
            case .launch, .land:
                let entering: Bool
                if case .launch = leg { entering = true } else { entering = false }
                let duration = 0.20
                let used = min(time,duration-transitionTime)
                transitionTime += used
                time -= used
                let frame = min(3,Int(transitionTime*4/duration))
                if entering, let room = tank.plan.sections[site] {
                    for waypoint in legs.dropFirst() {
                        guard case .swim(let p) = waypoint, p.site == site else { break }
                        let dx = p.point.x-position.x
                        let dy = (p.point.depth-position.depth)*0.5 -
                            (p.point.height-position.height)*GlassFootprint.height/room.scale
                        if abs(dx)+abs(dy) > 1e-8 {
                            pose.facing = Self.heading(dx:dx,dy:dy,fallback:pose.facing)
                            break
                        }
                    }
                }
                pose.action = .transition
                pose.frame = entering ? frame : 3-frame
                if transitionTime < duration { return }
                legs.removeFirst()
                transitionTime = 0
                continue
            case .swim(let p): next = p; walking = false
            case .walk(let p): next = p; walking = true
            }
            let lift = walking ? tank.stepLift(at:next) : 0
            let goal = walking ? Self.standing(at:next,lift:lift) : next.point
            if site != next.site {
                site = next.site
                position = goal
                stepLift = lift
                grounded = walking
                legs.removeFirst()
                continue
            }
            guard let room = tank.plan.sections[site] else { resetTrip(in:tank); return }
            let a = room.gridPoint(position), b = room.gridPoint(goal)
            let cells = hypot(a.x-b.x,a.y-b.y)
            let rise = (goal.height-position.height)*GlassFootprint.height/Room.unit
            let distance = walking ? cells : hypot(cells,rise)
            let speed = walking ? 3.6 : 6.0
            let duration = distance/speed
            let fraction = duration > 0 ? min(1,time/duration) : 1
            let dx = goal.x-position.x, dd = goal.depth-position.depth
            grounded = walking
            if distance > 1e-8 {
                let dy = dd*0.5 - (walking ? 0 : rise*Room.unit/room.scale)
                pose.facing = Self.heading(dx:dx,dy:dy,fallback:pose.facing)
            }
            position.x += dx*fraction
            position.depth += dd*fraction
            if walking {
                var foot = position
                foot.height = next.point.height
                let previous = stepLift
                stepLift = tank.stepLift(at:FloorPoint(site:site,point:foot))
                position.height = foot.height + (Self.ankle+stepLift)
                strideDistance += cells*fraction
                pose.action = .walk
                pose.frame = Int(strideDistance/0.45)%4
                if abs(stepLift-previous) > 1e-8, max(previous,stepLift) > Self.pixel {
                    pose.action = .climb
                    pose.frame = min(3,Int(stepLift/(4*Self.pixel)))
                }
            } else {
                stepLift = 0
                position.height += (goal.height-position.height)*fraction
                strokeDistance += distance*fraction
                pose.action = .swim
                pose.frame = Int(strokeDistance/0.6)%4
            }
            if fraction < 1 { return }
            time -= duration
            position = goal
            stepLift = lift
            legs.removeFirst()
        }
        walkTarget = nil
        arrived = true
        pose.action = .stand
        pose.frame = 0
        guard let kind = currentProp else {
            until = clock + Self.idlePause
            return
        }
        approachCenter = position
        companions = tank.companions(for:kind)
        // Draw once per arrival. The cue, pose, early exit and effects all
        // follow this same clock, including a TV visit from the couch.
        let varies = kind.isLoungePiece || companions.contains(.tv)
        visitDuration = kind.actionDuration * (varies ? Double.random(in:0.8...1.2) : 1)
        until = clock + visitDuration
        activeUntil[kind] = until
        if kind == .lamp { lampLit.toggle() }
    }

    private var contactProgress: Double { min(1,min(actionProgress,1-actionProgress)/0.18) }

    private mutating func interact(_ kind: Decoration, in tank: Tank, progress t: Double, reducedMotion: Bool = false) {
        let rest = tank.restingPose(for:kind)
        if rest.action == .reach {
            let point = tank.point(kind)
            let dx = point.x-position.x, dy = (point.depth-position.depth)*0.5
            pose.facing = Self.heading(dx:dx,dy:dy,fallback:pose.facing)
            pose.action = .reach
            pose.frame = min(3,Int(t*4))
            if t == 1 {
                switch kind {
                case .tv:
                    pose.action = .stand
                    pose.frame = 0
                case .nightstand where !reducedMotion:
                    pose.frame = Int(actionProgress*10).isMultiple(of:2) ? 2 : 3
                case .hamper where !reducedMotion:
                    // Draw back before letting go of the sock.
                    if (0.25..<0.4).contains(actionProgress) { pose.frame = 1 }
                default: break
                }
            }
        } else {
            let center = tank.restingCenter(for:kind)
            // First pull up onto the front edge, then sit or lie down.
            let climb = min(1,t*2), settle = max(0,t*2-1)
            let top = tank.point(kind).height + (kind.contactHeightPixels+16)*Self.pixel
            position.x = approachCenter.x + (center.x-approachCenter.x)*climb
            position.depth = approachCenter.depth + (center.depth-approachCenter.depth)*climb
            position.height = approachCenter.height + (top-approachCenter.height)*climb
                + (center.height-top)*settle
            if t == 1 { position = center }
            pose.facing = rest.facing
            pose.action = t < 0.5 ? .climb : rest.action
            pose.frame = min(3,Int((t < 0.5 ? climb : settle)*4))
            guard t == 1 else { return }
            if kind == .armchair || kind == .couch {
                if companions.contains(.stool) { pose.frame = SpritePose.feetUp }
                else if kind == .armchair { pose.frame = SpritePose.crossedAnkles }
            }
            if kind == .rug {
                pose.frame = reducedMotion || Int(actionProgress*10).isMultiple(of:2)
                    ? SpritePose.angelWide : SpritePose.angelNarrow
            }
            guard !reducedMotion else { return }
            // Keep the first settled frame exactly on its saved contact.
            if kind == .stool && (0.22..<0.46).contains(actionProgress) {
                let phase = (actionProgress-0.22)/0.24
                position.height += abs(sin(2*Double.pi*phase))*(1-phase)*4*Self.pixel
            }
        }
    }

    func idleWeight(for kind: Decoration, person: Resident) -> Double {
        let affinity: Double
        switch kind {
        case .stool, .rug, .hamper, .duck, .bubbler, .ladder, .fountain, .beanbag:
            affinity = person.playful
        case .bed, .rock, .armchair, .couch, .tub:
            affinity = 1-person.playful
        default:
            affinity = person.curious
        }
        let weight = 1 + 2*affinity + Double(person.favorites?[kind] ?? 0)
        return kind == lastActivity ? weight*0.65 : weight
    }

    /// A player-taught favorite stays more likely, but never crowds out all
    /// unfamiliar furniture. A failed approach falls through to an idle walk.
    private func idleVisit(in tank: Tank) -> Decoration? {
        guard allowsAutonomousVisits, Double.random(in:0..<1) < 0.35,
              let person = tank.residents.first else { return nil }
        let options = tank.placed.filter {
            tank.plan.home($0) == site && (!Decoration.starters.contains($0) || (person.favorites?[$0] ?? 0) > 0)
        }
        var total = 0.0
        var chosen: Decoration?
        for kind in options {
            let weight = idleWeight(for:kind,person:person)
            total += weight
            if Double.random(in:0..<1)*total < weight { chosen = kind }
        }
        return chosen
    }

    private func preferredLandmark(in tank: Tank) -> Decoration? {
        // Habits can also influence the destination of a plain walk.
        let person = tank.residents[0]
        let placed = tank.placed
        let extras = placed.filter { !Decoration.starters.contains($0) && $0 != lastActivity }
        if !extras.isEmpty && Double.random(in:0..<1) < 0.36 + 0.36*person.curious {
            return extras.randomElement()
        }
        let playful = Double.random(in:0..<1) < 0.12 + 0.43*person.playful
        let rest = Double.random(in:0..<1) < 0.2 + 0.6*person.curious
        let preferred: Decoration = playful ? .fountain : rest ? .rock : .seaweed
        return placed.contains(preferred) ? preferred : placed.randomElement()
    }

    private func nearbySpots(in tank: Tank) -> [FloorPoint] {
        let layout = tank.plan
        guard grounded, let room = layout.sections[site],
              let step = FloorCell.step(at:position.height-Self.ankle-stepLift) else { return [] }
        let height = FloorCell.height(step)
        // A walk into a distant room passes a reachable tile in an adjoining
        // room first. Explore one join at a time without scanning every level.
        let nearby = layout.sections.compactMap { key, other in
            key == site || (room.level == other.level && room.portal(to:other) != nil) ? key : nil
        }
        var spots = nearby.flatMap { tank.walkingSpots(in:$0) }.filter {
            $0.point.height == height && ($0.site != site || hypot($0.point.x-position.x,$0.point.depth-position.depth) > 1e-8)
        }.shuffled()
        if Bool.random(), let kind = preferredLandmark(in:tank) {
            let home = layout.home(kind), prop = tank.point(kind)
            if let local = layout.sections[home], prop.height == height {
                let center = local.gridPoint(prop)
                _ = spots.partition { foot in
                    guard foot.site == home else { return true }
                    let grid = local.gridPoint(foot.point)
                    return hypot(grid.x-center.x,grid.y-center.y) > 2
                }
            }
        }
        return spots
    }

    private mutating func roam(in tank: Tank) {
        var steps: [FloorPoint] = []
        for foot in nearbySpots(in:tank) {
            if tank.stepLift(at:foot) > 0 {
                steps.append(foot)
            } else if startWalk(to:foot,in:tank,requested:false,allowSwim:false) {
                return
            }
        }
        for foot in steps {
            if startWalk(to:foot,in:tank,requested:false,allowSwim:false) { return }
        }
        // Only an isolated landing needs the same swimming fallback as a tap.
        let layout = tank.plan
        for candidate in layout.sites.shuffled() {
            guard candidate == site || !layout.route(from:site,to:candidate).isEmpty else { continue }
            for foot in tank.walkingSpots(in:candidate).shuffled() {
                if candidate == site && Self.standing(at:foot,lift:tank.stepLift(at:foot)) == position { continue }
                if startWalk(to:foot,in:tank,requested:false,allowSwim:true) { return }
            }
        }
        activity = .roam
        until = clock+Self.idlePause
    }

    mutating func advance(_ dt: Double, _ tank: Tank, lens: TankLens, editing: Bool,
                          reducedMotion: Bool = false, visitInput: VisitInput? = nil) -> Decoration? {
        prepare(in:tank)
        clock += dt
        guard !editing else { return nil }
        if let input = visitInput, input.jump || input.held || input.stick != .zero || (legs.isEmpty && currentProp == nil) {
            steer(input,dt:dt,in:tank)
            return nil
        }
        if !legs.isEmpty { travel(dt,in:tank) }
        if let kind = currentProp {
            interact(kind,in:tank,progress:contactProgress,reducedMotion:reducedMotion)
            // Visitors learn the tapped item on arrival, even when watching
            // TV from a chair. A widget moment still uses the seated pose.
            if let request = requestedMoment, visitInput != nil || contactProgress == 1 {
                requestedMoment = nil
                return visitInput == nil ? kind : request
            }
        }
        guard clock >= until else { return nil }
        if let finished = currentProp {
            lastActivity = finished
            companions = []
            position = approachCenter
            pose.action = .stand
            pose.frame = 0
            if finished == .mirror { mirrorLook = tank.residents.first }
            if finished == .oyster {
                if pearlGlints.count == 3 { pearlGlints.removeAll() }
            } else if tank.placed.contains(.oyster), pearlGlints.count < 3 {
                pearlGlints.insert(finished)
            }
            if visitInput != nil {
                activity = .roam
                return nil
            }
            if finished == .bed, let next = lastSuggestion, tank.placed.contains(next) {
                visit(next,tank)
                if !arrived { return nil }
            }
        } else if activity == .roam, let kind = idleVisit(in:tank) {
            // This path never calls tapProp or requests a widget moment.
            visit(kind,tank)
            if !arrived { return nil }
        }
        roam(in:tank)
        return nil
    }
}

private extension TankMotion {
    // Steer in floor units. Invert the isometric projection so that dragging
    // straight up moves toward the back corner, regardless of room size.
    mutating func steer(_ input: VisitInput, dt: Double, in tank: Tank) {
        if currentProp != nil || dismount != nil { position = approachCenter }
        if let host = currentProp { activeUntil[host] = nil }
        legs = []
        dismount = nil
        companions = []
        requestedMoment = nil
        activity = .roam
        arrived = true
        if input.jump { jumpUntil = clock+0.22 }
        let rising = clock < jumpUntil || input.held
        let x = input.stick.width, y = input.stick.height
        let amount = min(1,hypot(x,y))
        if amount > 0, let room = tank.plan.sections[site] {
            let distance = 3.6*amount*dt
            let scale = distance/hypot(x+2*y,2*y-x)
            let grid = room.gridPoint(position)
            let target = CGPoint(x:grid.x+(x+2*y)*scale,y:grid.y+(2*y-x)*scale)
            pose.facing = Self.heading(dx:x,dy:y,fallback:pose.facing)
            if move(to:target,vertical:0,in:tank) { strideDistance += distance }
        }
        if rising || !grounded, let room = tank.plan.sections[site] {
            let speed = clock < jumpUntil ? 0.85 : (rising ? 0.5 : -0.28)
            _ = move(to:room.gridPoint(position),vertical:speed*dt,in:tank)
        }
        if !grounded {
            pose.action = .swim
            pose.frame = Int(clock*8)%4
        } else if amount > 0 {
            pose.action = .walk
            pose.frame = Int(strideDistance/0.45)%4
            arrived = false
        } else {
            pose.action = .stand
            pose.frame = 0
        }
    }

    // Make one short move, checking the whole body against the neighboring
    // water columns. Only an actual join can change the owning room.
    mutating func move(to grid: CGPoint, vertical: Double, in tank: Tank) -> Bool {
        let plan = tank.plan
        guard let room = plan.sections[site] else { return false }
        let u = Int(floor(grid.x)), v = Int(floor(grid.y))
        func section(_ level: Int) -> (key: Site, value: Room)? {
            plan.sections.first { _, r in
                r.level == level && (r.u..<r.u+r.side).contains(u) && (r.v..<r.v+r.side).contains(v)
            }
        }
        guard let next = section(room.level),
              next.key == site || room.portal(to:next.value) != nil else { return false }
        let below = section(room.level-1), above = section(room.level+1)
        let ankle = Self.ankle
        let feet = position.height-ankle
        var start = position
        start.height = feet
        let from = FloorPoint(site:site, point:start)
        func target(_ height: Double) -> FloorPoint {
            FloorPoint(site:next.key,point:next.value.floorPoint(grid,height:height))
        }
        // Check painted decks on both sides of a vertical join. A missing
        // tile in a stacked room leaves an opening for a swim.
        var low = below == nil ? 0.0 : -1.0
        var high = above == nil ? 1.0 : 2.0
        for deck in plan.floors where deck.u == u && deck.v == v {
            let h = Double(deck.level-room.level)+deck.height
            if h <= feet+1e-8 { low = max(low,h) }
            else { high = min(high,h) }
        }
        var height = feet+vertical
        if vertical == 0, grounded, abs(feet-stepLift-low) < 1e-8 {
            height = low+tank.stepLift(at:target(low))
        }
        if vertical != 0 { height = min(high-2*ankle,max(low,height)) }
        guard height >= low-1e-8, height+2*ankle <= high+1e-8 else { return false }
        if let top = tank.swimClearance(from:from,to:target(height)) {
            // Settle on a solid piece until the joystick moves past it.
            guard vertical < 0, top-2*Self.pixel <= feet+1e-8 else { return false }
            height = top-2*Self.pixel
        }
        let center = height+ankle
        let destination = center >= 1 ? above : (center < 0 ? below : next)
        guard let destination else { return false }
        let delta = Double(destination.value.level-room.level)
        site = destination.key
        position = destination.value.floorPoint(grid,height:center-delta)
        let foot = FloorPoint(site:site,point:destination.value.floorPoint(grid,height:low-delta))
        let lift = tank.stepLift(at:foot)
        grounded = abs(height-low-lift) < 1e-8 && plan.supports(foot)
        stepLift = grounded ? lift : 0
        return true
    }
}

extension TankLens {
    func hit(_ pt: CGPoint, in tank: Tank, preferred: Decoration? = nil,
             room: Site = .main, duckShift: CGSize = .zero) -> Decoration? {
        var candidates=Array(tank.ordered().reversed())
        if let preferred { candidates.insert(preferred,at:0) }
        return candidates.first { kind in
            guard tank.placed.contains(kind), tank.plan.home(kind) == room else { return false }
            return hits(pt,kind:kind,in:tank,duckShift:duckShift)
        }
    }

    func hits(_ pt: CGPoint, kind: Decoration, in tank: Tank, duckShift: CGSize = .zero) -> Bool {
        let p=tank.point(kind), center=center(p,kind), side=propSize(kind)
        if let bounds = kind.accessoryBounds {
            let shift = kind == .duck ? duckShift : .zero
            let x = center.x + (bounds.midX-32)*pixel*(tank.flipped(kind) ? -1 : 1) + shift.width
            let y = center.y + (bounds.midY-32)*pixel + shift.height
            // Aim for a 44 pt target without covering nearby rooms at low zoom.
            let minimum = min(44, side*0.8)
            return abs(pt.x-x)*2 <= max(minimum, (bounds.width+4)*pixel)
                && abs(pt.y-y)*2 <= max(minimum, (bounds.height+4)*pixel)
        }
        let top = center.y - side * (kind == .rock || kind == .carpet ? 0.08 : 0.42)
        return abs(pt.x-center.x)<side*0.44 && pt.y>top && pt.y<center.y+side*0.43
    }
}

private extension Decoration {
    var isLoungePiece: Bool {
        switch self {
        case .armchair, .table, .tv, .stool, .nightstand, .nook, .rug, .tub, .hamper: true
        default: false
        }
    }

    var actionDuration: Double {
        switch self {
        case .rock: 4
        case .seaweed: 3.4
        case .fountain: 2.5
        case .oyster: 2
        case .mirror: 2.4
        case .bed: 6
        case .camera: 2.5
        case .bubbler: 3
        case .ladder: 3.5
        case .duck: 4
        case .lamp: 1.5
        case .plant: 2.8
        case .desk: 4
        case .carpet: 3
        case .bookshelf: 4.5
        case .beanbag: 2.6
        case .couch, .armchair, .tv: 5
        case .table, .stool, .nightstand, .hamper: 3
        case .nook, .tub: 6
        case .rug: 4
        }
    }
}
