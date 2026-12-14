import SwiftUI

struct OceanView: View {
    @ObservedObject var model: AquariumStore
    let decorating: Bool
    @Binding var draft: Tank
    @Binding var selected: Decoration
    @Binding var viewport: TankViewport
    @Binding var builder: Builder
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var motion = TankMotion()
    @State private var slideOrigin: Int?
    @State private var drag: (item: Decoration, origin: CGPoint, original: TankPoint, previous: Decoration, placeOnTap: Bool, home: Site, startSite: Site)?
    private var tank: Tank { decorating ? draft : model.tank }

    var body: some View {
        GeometryReader { frame in
            let size = frame.size
            let preview = expanding ? builder.preview(tank.plan) : nil
            let map = HabitatLens(size, plan:tank.plan, viewport:viewport,
                                  building:expanding ? builder.selection : nil, preview:preview)
            let shell = map.includingPreview(preview)
            ZStack {
                HabitatGlass(map:shell,seed:tank.scenery).equatable()
                Drift(map:map,seed:tank.scenery,phase:reduced ? 0 : motion.clock)
                ForEach(tank.plan.rooms, id: \.self) { site in
                    room(site, map: shell)
                }
                if !motion.path.isEmpty && !decorating {
                    let point = motion.screenPosition(map)
                    let side = motion.transitSize(map)
                    ResidentSprite(resident:tank.residents[0],phase:motion.clock,facingLeft:motion.facingLeft,sleeping:false)
                        .frame(width:side,height:side).position(point)
                }
                if tank.showsFrontGlass {
                    FrontGlass(map:shell).equatable()
                }
                if let (pt,time)=motion.ripple, motion.clock-time < 0.62 {
                    let d=20+(motion.clock-time)*126
                    Circle().stroke(.white,lineWidth:2).frame(width:d,height:d)
                        .opacity(1-(motion.clock-time)/0.62).position(pt)
                }
            }
            .frame(width:frame.size.width,height:frame.size.height)
            .clipped()
            .overlay {
                TankTouchSurface { handle($0, size: size) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("tankSurface")
                    .accessibilityLabel("Aquarium view")
            }
            .overlay {
                if expanding {
                    AttachmentPoints(map:map,builder:$builder,draft:$draft,viewport:$viewport)
                        .clipped()
                }
            }
            .task(id: scenePhase == .active ? (decorating ? 1 : 0) : -1) {
                guard scenePhase == .active else { return }
                var previous=ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled {
                    do { try await Task.sleep(for:.milliseconds(33)) } catch { return }
                    let now=ProcessInfo.processInfo.systemUptime
                    let camera=HabitatLens(size,plan:model.tank.plan,viewport:viewport).lens(motion.site)
                    if let kind=motion.advance(min(now-previous,0.1),model.tank,lens:camera,editing:decorating) {
                        model.remember(motion.position,site:motion.site,moment:kind)
                    }
                    previous=now
                }
            }
        }
        .onChange(of: model.command) { _, command in
            if let command { motion.visit(command.target,model.tank,requested:true) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                motion.clearTouch()
                drag=nil
                if phase == .background { model.remember(motion.position,site:motion.site) }
            }
        }
        .onChange(of: decorating) { _,_ in motion.clearTouch(); drag=nil; motion.resetTrip(in:model.tank) }
    }

    private var expanding: Bool { decorating && builder.active }

    private func paradeOffset(_ lens: TankLens) -> CGSize {
        guard !reduced && !decorating else { return .zero }
        let side = lens.propSize(.duck)
        return CGSize(width:motion.duckOffset.width*side,height:motion.duckOffset.height*side)
    }

    private func room(_ site: Site, map: HabitatLens) -> some View {
        let lens = map.lens(site)
        return ZStack {
            if decorating && !expanding {
                PlacementPlane(lens:lens,position:draft.point(selected),
                               selected:tank.plan.home(selected) == site).zIndex(-2)
            }
            ForEach(tank.placed.filter { tank.plan.home($0) == site }) { kind in
                let p = tank.point(kind)
                if kind != .carpet, let room = map.plan.sections[site], map.plan.hasFloor(in:room,at:p) {
                    let foot = lens.project(TankPoint(p.x,p.depth))
                    let base = kind.footprint
                    let shadow = min(43,base.u+base.v)*lens.pixel
                    Ellipse().fill(Color(rgb:0x3e3843).opacity(0.27 - p.height*0.27))
                        .frame(width:shadow,height:shadow*0.27)
                        .blur(radius:1+6*p.height).position(foot)
                        .offset(x:kind == .duck ? paradeOffset(lens).width : 0).zIndex(-1)
                }
                prop(kind,p,lens)
            }
            if motion.site == site && motion.path.isEmpty { resident(lens) }
        }
        .frame(width:map.size.width,height:map.size.height)
    }

    private func handle(_ event: TankInput, size: CGSize) {
        let map = HabitatLens(size, plan:tank.plan, viewport:viewport, building: expanding ? builder.selection : nil, preview: expanding ? builder.preview(tank.plan) : nil)
        func roomAt(_ point: CGPoint) -> Site? {
            let frontToBack = tank.plan.rooms.reversed()
            if let objectSite = frontToBack.first(where:{ site in
                let lens = map.lens(site)
                return lens.hit(point,in:tank,preferred:decorating ? selected : nil,
                                room:site,duckShift:paradeOffset(lens)) != nil
            }) { return objectSite }
            if decorating { return map.nearest(point,height:draft.point(selected).height) }
            let stacked = map.plan.levels.count > 1
            if !stacked, let floor = map.nearest(point) { return floor }
            if stacked && motion.path.isEmpty {
                let lens = map.lens(motion.site)
                let pip = lens.project(motion.position)
                if hypot(point.x-pip.x,point.y-pip.y) < lens.swimmerSize(motion.position)*0.32 {
                    return motion.site
                }
            }
            guard WaterSilhouette(map:map).path(in:CGRect(origin:.zero,size:size)).contains(point) else { return nil }
            // A virtual placement plane must not steal a swim tap from the water below it.
            var best: Site?
            var distance = CGFloat.infinity
            for site in frontToBack {
                let lens = map.lens(site)
                let water = Path { $0.addLines(lens.waterOutline); $0.closeSubpath() }
                guard water.contains(point) else { continue }
                if !stacked { return site }
                let center = map.center(site)
                let d = hypot(point.x-center.x,point.y-center.y)
                if d < distance {
                    best = site
                    distance = d
                }
            }
            return best
        }
        func place(_ pt: CGPoint, height: Double, fallback: Site) {
            let site = map.nearest(pt,height:height) ?? fallback
            draft.plan.homes[selected] = site
            draft.place(selected, at:map.lens(site).onPlane(pt, height:height, clamp:false))
        }
        switch event {
        case .start(let pt):
            if expanding {
                slideOrigin = builder.face == nil ? nil : builder.offset
                return
            }
            guard let site = roomAt(pt) else { return }
            let lens = map.lens(site)
            if decorating {
                let hit = lens.hit(pt, in:draft, preferred:selected, room:site)
                let item = hit ?? selected
                let p = draft.point(item)
                drag = (item,hit == nil ? pt : lens.project(p),p,selected,hit == nil,draft.plan.home(item),site)
                selected = item
            } else if viewport.zoom <= 1 {
                motion.touch(pt, in:model.tank, lens:lens, room:site, duckShift:paradeOffset(lens))
            }
        case .move(let start, let pt, let delta):
            if expanding {
                if let edge = builder.face, let offset = slideOrigin {
                    let sign = edge == .upperRight || edge == .lowerLeft ? 1.0 : -1.0
                    let shift = ((pt.x-start.x)*sign+(pt.y-start.y)*0.5)/(1.25*Room.unit*map.radius)
                    builder.slide(to:offset+Int(shift.rounded()),in:tank.plan)
                } else { viewport.pan(by: delta, in: size) }
            } else if decorating {
                if let drag {
                    let target = CGPoint(x:drag.origin.x + pt.x-start.x, y:drag.origin.y + pt.y-start.y)
                    place(target,height:drag.original.height,fallback:draft.plan.home(drag.item))
                }
            } else if viewport.zoom > 1 {
                viewport.pan(by: delta, in: size)
            } else if tank.plan.sections.count == 1 {
                let lens = map.lens(.main)
                motion.touch(pt, in:model.tank, lens:lens, duckShift:paradeOffset(lens))
            }
        case .finish(let start, let moved):
            if expanding {
                slideOrigin = nil
                if !moved, let site = map.nearest(start) {
                    builder.cancelPreview()
                    builder.selection = site
                    viewport = TankViewport()
                }
            } else if decorating {
                if let drag, drag.placeOnTap && !moved {
                    place(start,height:drag.original.height,fallback:drag.startSite)
                }
                if let drag, draft.plan.home(drag.item) != drag.home {
                    // Structural undo must never silently undo a later object transfer.
                    builder.history.removeAll()
                }
                drag = nil
            } else {
                guard let site = roomAt(start) else { motion.clearTouch(); return }
                let lens = map.lens(site)
                if viewport.zoom > 1 {
                    guard !moved else { return }
                    motion.touch(start, in:model.tank, lens:lens, room:site, duckShift:paradeOffset(lens))
                }
                if let prop = motion.release(model.tank, lens:lens, room:site) { model.learn(from:prop) }
            }
        case .cancel:
            slideOrigin = nil
            motion.clearTouch()
            if let drag {
                draft.positions[drag.item] = drag.original
                draft.plan.homes[drag.item] = drag.home
                selected = drag.previous
            }
            drag = nil
        case .transform(let factor, let center, let delta):
            let anchor = CGPoint(x: center.x/max(1,size.width), y: center.y/max(1,size.height))
            var next = viewport
            next.resize(to: viewport.zoom * factor, around: anchor)
            next.pan(by: delta, in: size)
            viewport = next
        }
    }

    private func prop(_ kind: Decoration, _ p: TankPoint, _ lens: TankLens) -> some View {
        let active=(motion.activeUntil[kind] ?? 0) > motion.clock
        let chosen=decorating && !expanding && selected == kind
        let side=lens.propSize(kind)
        return TankProp(kind:kind,phase:reduced ? 0 : motion.clock,active:active)
            .frame(width:side,height:side)
            .overlay {
                if !decorating { PropAction(kind:kind,motion:motion,resident:model.tank.residents[0]) }
            }
            .scaleEffect(x:tank.flipped(kind) ? -1 : 1,y:1)
            .offset(kind == .duck ? paradeOffset(lens) : .zero)
            .rotationEffect(.degrees(kind == .seaweed && active && !reduced ? sin(motion.clock*12)*7 : 0),anchor:.bottom)
            .shadow(color:.white.opacity(chosen ? 0.95 : 0),radius:5)
            .opacity(decorating && !expanding && !chosen ? 0.67 : 1)
            .position(lens.center(p,kind))
            .zIndex(chosen ? 3 : kind.order(p))
            .accessibilityIdentifier(kind.rawValue)
    }

    private func resident(_ lens: TankLens) -> some View {
        let p=motion.position
        let side=lens.swimmerSize(p)
        let center=lens.project(p)
        let phase=motion.clock
        let peek=motion.hidden && !reduced ? sin(phase*2.7)*side*0.16 : 0
        let bob=reduced || motion.asleep ? 0 : sin(phase*2.2)*3
        let heart=motion.heartUntil>phase
        let person=model.tank.residents[0]
        return ResidentSprite(resident:person,phase:phase,facingLeft:motion.facingLeft,sleeping:motion.asleep)
            .frame(width:side,height:side)
            .scaleEffect(reduced ? 1 : motion.swimmerScale)
            .rotationEffect(.degrees(reduced ? 0 : motion.swimmerAngle))
            .overlay { outfitEffect(person.look.outfit, side:side) }
            .overlay(alignment:.top) {
                if !decorating && side > 56 {
                    Text(person.name)
                        .font(.system(size:12,weight:.semibold,design:.rounded))
                        .foregroundStyle(.white).padding(.horizontal,10).padding(.vertical,4).fixedSize()
                        .background(Color(rgb:0x093c56).opacity(0.58),in:Capsule()).offset(y:-12)
                }
            }
            .overlay {
                if heart || motion.asleep {
                    Image(systemName:heart ? "heart.fill" : "zzz").foregroundStyle(heart ? Color.pink : .white)
                        .shadow(radius:2).offset(x:side*0.32,y:-side*0.28)
                }
                if motion.chasing {
                    Circle().fill(.white.opacity(0.22)).stroke(.white,lineWidth:1.5)
                        .frame(width:16,height:16)
                        .scaleEffect(min(1,max(0,motion.until-phase)*3))
                        .offset(x:motion.facingLeft ? -24 : 24,y:-35)
                }
            }
            .opacity(decorating ? 0.35 : 1)
            .position(x:center.x+peek+(reduced ? 0 : motion.swimmerOffset.width*side),
                      y:center.y+bob+(reduced ? 0 : motion.swimmerOffset.height*side))
            .zIndex(motion.hidden ? lens.order(tank.point(.seaweed)) - 0.01 : lens.order(p) + (motion.asleep ? 0.03 : 0))
    }

    @ViewBuilder
    private func outfitEffect(_ outfit: Outfit, side: CGFloat) -> some View {
        if outfit == .tide && motion.chasing {
            Circle().fill(.cyan.opacity(0.1)).stroke(.white.opacity(0.78),lineWidth:1.5)
        } else if outfit == .slicker && motion.hidden {
            ForEach(0..<5,id:\.self) { i in
                let t = reduced ? 0.35 : (motion.clock*1.8+Double(i)*0.36).truncatingRemainder(dividingBy:1)
                Capsule().fill(.mint).frame(width:2,height:side*0.09)
                    .offset(x:Double(i-2)*side*0.18,y:side*(t-0.5))
            }
        } else if outfit == .courier && motion.asleep {
            Image(systemName:"envelope.fill").foregroundStyle(.yellow).shadow(radius:2)
                .rotationEffect(.degrees(-14)).offset(x:-side*0.36,y:-side*0.28)
        }
    }

}

private enum TankInput {
    case start(CGPoint)
    case move(CGPoint, CGPoint, CGSize)
    case finish(CGPoint, Bool)
    case cancel
    case transform(CGFloat, CGPoint, CGSize)
}

/// Own the entire touch sequence, including the transition from one to two
/// fingers. A pinch must never release as a tap or commit a half-finished move.
private struct TankTouchSurface: UIViewRepresentable {
    var send: (TankInput) -> Void
    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ view: TouchView, context: Context) { view.send = send }

    final class TouchView: UIView {
        var send: ((TankInput) -> Void)?
        private var fingers = Set<UITouch>()
        private var start = CGPoint.zero
        private var previous = CGPoint.zero
        private var distance: CGFloat = 0
        private var moved = false
        private var transforming = false

        private func pair() -> (CGPoint, CGFloat) {
            let pts = fingers.map { $0.location(in: self) }
            let a = pts[0], b = pts[1]
            return (CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2), max(1,hypot(a.x-b.x,a.y-b.y)))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            fingers.formUnion(touches)
            if fingers.count == 1, let touch = fingers.first {
                moved = false
                transforming = false
                start = touch.location(in: self)
                previous = start
                send?(.start(start))
            } else {
                if !transforming { send?(.cancel) }
                transforming = true
                if fingers.count == 2 { (previous, distance) = pair() }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if transforming {
                guard fingers.count == 2 else { return }
                let (center, span) = pair()
                let delta = CGSize(width: center.x-previous.x, height: center.y-previous.y)
                send?(.transform(span/distance, previous, delta))
                previous = center
                distance = span
            } else if let pt = fingers.first?.location(in: self) {
                if !moved && hypot(pt.x-start.x, pt.y-start.y) < 4 { return }
                moved = true
                send?(.move(start, pt, CGSize(width: pt.x-previous.x, height: pt.y-previous.y)))
                previous = pt
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            fingers.subtract(touches)
            if !transforming { send?(.finish(start, moved)) }
            if fingers.count == 2 { (previous, distance) = pair() }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            fingers.removeAll()
            transforming = true
            send?(.cancel)
        }
    }
}
