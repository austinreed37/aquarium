import Foundation
import CoreGraphics

/// Swim in tank coordinates. The camera never changes Pip’s destination.
struct TankMotion {
    enum Activity: Equatable { case swim, visit(Decoration), follow, greet }
    var site = Site.main
    private(set) var path: [Site] = []
    private(set) var progress = 0.0
    var position = TankPoint.home
    private var approaching = false
    private static let center = TankPoint(0,0.74,0.50)

    mutating func resetTrip(in tank: Tank) {
        if !tank.plan.rooms.contains(site) {
            site = .main
            position = .home
        }
        path = []
        progress = 0
        wander()
    }

    private mutating func travel(to next: Site, in tank: Tank) {
        if let first = path.first {
            path = [first] + tank.plan.route(from:first,to:next)
        } else {
            path = tank.plan.route(from:site,to:next)
            approaching = !path.isEmpty
        }
    }

    func transitSize(_ map: HabitatLens) -> Double {
        let from = map.lens(site).swimmerSize(position)
        guard !approaching, let next = path.first else { return from }
        let to = map.lens(next).swimmerSize(position)
        return from+(to-from)*progress
    }

    func screenPosition(_ map: HabitatLens) -> CGPoint {
        let a = map.lens(site).project(position)
        guard let next = path.first else { return a }
        func lerp(_ start: CGPoint,_ end: CGPoint,_ t: Double) -> CGPoint {
            CGPoint(x:start.x+(end.x-start.x)*t,y:start.y+(end.y-start.y)*t)
        }
        if approaching { return lerp(a,map.center(site),progress) }
        let join = map.portal(from:site,to:next), b = map.center(next)
        var split = 0.5
        if map.plan.sections[site]?.level != map.plan.sections[next]?.level {
            // Keep one projected speed across the shared plane, even when
            // the center of the overlap sits closer to one room's center.
            let first = hypot(join.x-a.x,join.y-a.y)
            let second = hypot(b.x-join.x,b.y-join.y)
            if first + second > 0 { split = first / (first + second) }
        }
        if progress < split { return lerp(a,join,progress/split) }
        return split < 1 ? lerp(join,b,(progress-split)/(1-split)) : b
    }
    var destination = TankPoint(0.11,0.68,0.55)
    var activity = Activity.swim
    var arrived = false
    var facingLeft = false
    var until = 4.5
    var clock = 0.0
    var heartUntil = 0.0
    var activeUntil: [Decoration:Double] = [:]
    var ripple: (CGPoint,Double)?
    var holding = false
    private var lastLearned = -10.0
    private var contact: (start:Double,pt:CGPoint,prop:Decoration?,pip:Bool)?
    private var requestedMoment = false
    var hidden: Bool { arrived && activity == .visit(.seaweed) }
    var asleep: Bool { arrived && (activity == .visit(.rock) || activity == .visit(.bed)) }
    private(set) var lampLit = false
    private(set) var mirrorLook: Resident?
    private(set) var lastSuggestion: Decoration?
    private(set) var pearlGlints = Set<Decoration>()
    private var lastActivity: Decoration?
    private var side = 1.0

    var currentProp: Decoration? {
        if arrived, case let .visit(kind) = activity { return kind }
        return nil
    }
    var actionProgress: Double {
        guard let kind = currentProp else { return 0 }
        return max(0,min(1,1 - (until-clock)/kind.actionDuration))
    }

    // Let the pose settle in and out without jumping as visits finish.
    private var pose: Double {
        let t = actionProgress
        return min(1, min(t, 1-t)*6)
    }
    var swimmerAngle: Double {
        switch currentProp {
        case .bed: return 64 * pose
        case .couch: return -54 * pose
        case .ladder: return 180 * pose
        case .beanbag: return sin(actionProgress * 2 * .pi)*19
        case .camera: return -13 * pose
        case .mirror: return sin(actionProgress * 4 * .pi)*11
        case .desk: return side * pose * 13
        case .carpet: return sin(actionProgress * 8 * .pi)*7
        case .bubbler: return sin(actionProgress * 6 * .pi)*9
        default: return 0
        }
    }
    var swimmerScale: Double {
        switch currentProp {
        case .bed, .couch: return 1 - 0.28 * pose
        case .beanbag: return 1 - 0.42 * pose
        case .ladder: return 1 - 0.25 * pose
        default: return 1
        }
    }
    var duckOffset: CGSize {
        guard currentProp == .duck else { return .zero }
        let t = actionProgress*2*Double.pi
        return CGSize(width:sin(t)*0.31, height:(cos(t)-1)*0.09)
    }
    var swimmerOffset: CGSize {
        let t = actionProgress*2*Double.pi
        switch currentProp {
        case .bed, .couch: return CGSize(width:0, height:pose*0.07)
        case .beanbag: return CGSize(width:0, height:pose*0.20 - max(0,-sin(t))*0.21)
        case .carpet: return CGSize(width:sin(t)*0.25, height:-abs(sin(2*t))*0.05)
        case .duck: return CGSize(width:duckOffset.width*0.73, height:duckOffset.height*0.73)
        case .ladder: return CGSize(width:0, height:-pose*0.13)
        case .bubbler: return CGSize(width:0, height:-abs(sin(1.5*t))*0.12)
        default: return .zero
        }
    }
    var chasing: Bool { arrived && activity == .visit(.fountain) }

    mutating func start(_ next: Activity, _ point: TankPoint, _ duration: Double) {
        destination = point
        activity = next
        until = clock + duration
        arrived = false
        requestedMoment = false
    }
    mutating func wander() {
        let depth = Double.random(in:0.35...1.12)
        let spread = min(depth-0.16, 2*TankPoint.halfSpan-depth-0.16, 0.46)
        start(.swim, TankPoint(.random(in: -spread...spread),depth,.random(in:0.26...0.75)).inside(),.random(in:3.6...5.8))
    }
    mutating func visit(_ prop: Decoration, _ tank: Tank, requested: Bool = false) {
        guard tank.placed.contains(prop) else { return }
        var target = tank.point(prop)
        side = target.x > 0 ? 1 : -1
        switch prop {
        case .seaweed: target.height += 0.105
        case .rock, .beanbag, .ladder: target.height += 0.18
        case .fountain: target.height += 0.235
        case .bed, .couch: target.height += 0.12
        case .carpet: target.height += 0.15
        default:
            target.height += 0.17
            target.x -= side * 0.205
        }
        if requested && Decoration.starters.contains(prop) { lastSuggestion = prop }
        target.depth += (prop == .seaweed || prop == .beanbag) ? -0.012 : 0.012
        start(.visit(prop),target.inside(maxHeight:0.84),7)
        requestedMoment = requested
        travel(to:tank.plan.home(prop), in:tank)
    }
    mutating func clearTouch() {
        if holding { wander() }
        contact = nil
        holding = false
    }
    mutating func touch(_ pt: CGPoint, in tank: Tank, lens: TankLens, room: Site = .main, duckShift: CGSize = .zero) {
        if contact == nil {
            let p=lens.project(position)
            let pip=site == room && path.isEmpty && hypot(pt.x-p.x,pt.y-p.y) < lens.swimmerSize(position)*0.32
            contact = (clock,pt,lens.hit(pt,in:tank,room:room,duckShift:duckShift),pip)
        }
        contact?.pt = pt
    }
    mutating func release(_ tank: Tank, lens: TankLens, room: Site = .main) -> Decoration? {
        guard let c=contact else { return nil }
        defer { clearTouch() }
        if holding { return nil }
        if let prop=c.prop {
            activeUntil[prop] = clock + 1.7
            if currentProp == prop && asleep { wander(); heartUntil=clock+1; return nil }
            visit(prop,tank,requested:true)
            if clock-lastLearned > 3 { lastLearned=clock; return prop }
        } else if c.pip {
            heartUntil=clock+1.25
            var target=position
            target.height=min(0.84,target.height+0.06)
            start(.greet,target,1.25)
        } else {
            ripple=(c.pt,clock)
            start(.greet,lens.swimTarget(c.pt),3)
            travel(to:room,in:tank)
        }
        return nil
    }

    private func nextActivity(in tank: Tank) -> Decoration? {
        // Preserve the original preferences. Curiosity adds visits to new objects.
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

    mutating func advance(_ dt: Double, _ tank: Tank, lens: TankLens, editing: Bool) -> Decoration? {
        clock += dt
        if tank.plan.sections.count == 1, let c=contact, clock-c.start > 0.32 {
            holding=true
            start(.follow,lens.swimTarget(c.pt),1)
        }
        if let step = path.first {
            // Advance one connected segment at a time. Time spent traveling
            // never uses up the time for a visit at the destination.
            progress += dt / (approaching ? 0.55 : 1.55)
            facingLeft = approaching ? position.x > 0 : (tank.plan.sections[step]?.x ?? 0) < (tank.plan.sections[site]?.x ?? 0)
            until += dt
            if progress >= 1 {
                progress = 0
                if approaching { approaching = false }
                else { site = path.removeFirst() }
                position = Self.center
            }
            return nil
        }
        if clock >= until {
            if let finished = currentProp, !editing {
                lastActivity = finished
                if finished == .mirror { mirrorLook = tank.residents.first }
                if finished == .oyster {
                    if pearlGlints.count == 3 { pearlGlints.removeAll() }
                } else if tank.placed.contains(.oyster), pearlGlints.count < 3 {
                    pearlGlints.insert(finished)
                }
            }
            if !editing, currentProp == .bed, let next = lastSuggestion, tank.placed.contains(next) {
                visit(next,tank)
            } else if !editing, activity == .swim, let next = nextActivity(in:tank) {
                visit(next,tank)
            } else {
                wander()
                if !editing, tank.plan.sections.count > 1,
                   let next = tank.plan.rooms.filter({ $0 != site }).randomElement() {
                    travel(to:next,in:tank)
                }
            }
            if !path.isEmpty { return nil }
        }
        var goal=destination
        if chasing {
            let progress = max(0,1-(until-clock)/2.5)
            goal.height=min(0.84, goal.height + progress*0.30)
            goal.x += sin(progress*7)*0.058
            goal=goal.inside(maxHeight:0.84)
        }
        let dx=goal.x-position.x, dd=goal.depth-position.depth, dh=goal.height-position.height
        let dist=hypot(hypot(dx,dd),dh*1.85)
        let speed = holding ? 1.05 : activity == .swim ? 0.25 + tank.residents[0].playful*0.12 : 0.72
        let k=min(1,min(speed*dt/max(0.0001,dist),dt*5))
        position.x += dx*k
        position.depth += dd*k
        position.height += dh*k
        let screenX=lens.project(goal).x-lens.project(position).x
        if abs(screenX)>3 { facingLeft=screenX<0 }
        if !arrived && dist < 0.018 {
            arrived=true
            if case let .visit(prop)=activity {
                until = clock + prop.actionDuration
                activeUntil[prop] = until
                if prop == .lamp { lampLit.toggle() }
                switch prop {
                case .oyster, .mirror, .camera, .bubbler, .plant, .desk, .bookshelf, .lamp, .duck:
                    facingLeft = side < 0
                default: break
                }
                if requestedMoment { return prop }
            }
        }
        return nil
    }
}

extension TankLens {
    func hit(_ pt: CGPoint, in tank: Tank, preferred: Decoration? = nil,
             room: Site = .main, duckShift: CGSize = .zero) -> Decoration? {
        var candidates=Array(tank.ordered(self).reversed())
        if let preferred { candidates.insert(preferred,at:0) }
        return candidates.first { kind in
            guard tank.placed.contains(kind), tank.plan.home(kind) == room else { return false }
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
}

private extension Decoration {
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
        case .couch: 5
        }
    }
}
