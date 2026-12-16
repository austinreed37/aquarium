import SwiftUI

struct OceanView: View {
    @ObservedObject var model: AquariumStore
    let decorating: Bool
    @Binding var draft: Tank
    @Binding var selected: Decoration
    @Binding var viewport: TankViewport
    @Binding var builder: Builder
    let screen: CGRect
    var glassPreview: GlassOpacity? = nil

    var body: some View {
        OceanScene(model:model,tank:decorating ? draft : model.tank,command:model.command,
                   decorating:decorating,draft:$draft,selected:$selected,viewport:$viewport,
                   builder:$builder,screen:screen,glassPreview:glassPreview,
                   input:.constant(VisitInput()),onEnjoy:model.learn)
    }
}

/// A pinned, already authorized room with the visitor's resident. Only an
/// enjoyment event can leave this scene. The visitor never gets a home store.
struct FriendVisit: View {
    let tank: Tank
    let onEnjoy: (Decoration) -> Void
    let onLeave: () -> Void
    @State private var viewport = TankViewport()
    @State private var input = VisitInput()
    @GestureState private var stick = CGSize.zero
    @GestureState private var holding = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { page in
            VStack(spacing:6) {
                HStack {
                    Button("Home",systemImage:"house.fill",action:onLeave)
                        .accessibilityIdentifier("visitHome")
                    Spacer()
                    Button("Fit",systemImage:"arrow.up.left.and.arrow.down.right") { viewport = TankViewport() }
                        .accessibilityIdentifier("visitFit")
                }.buttonStyle(.glass).controlSize(.large)
                OceanScene(model:nil,tank:tank,command:nil,decorating:false,
                           draft:.constant(tank),selected:.constant(.seaweed),viewport:$viewport,
                           builder:.constant(Builder()),screen:page.frame(in:.global),glassPreview:nil,
                           input:$input,onEnjoy:onEnjoy)
                HStack(spacing:12) {
                    joystick
                    Spacer(minLength:0)
                    Text("Tap furniture to use it.").font(.callout.weight(.medium))
                        .multilineTextAlignment(.center)
                    Spacer(minLength:0)
                    jump
                }
            }
            .padding(.horizontal,18).padding(.vertical,6)
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color(rgb:0x383856))
        .background { Studio().ignoresSafeArea() }
        .environment(\.colorScheme,.light)
        .onChange(of:scenePhase) { _, phase in
            if phase != .active { input = VisitInput() }
        }
    }

    private var joystick: some View {
        ZStack {
            Circle().strokeBorder(.white.opacity(0.6),lineWidth:2)
            Image(systemName:"arrow.up.and.down.and.arrow.left.and.right")
                .font(.title2.bold()).foregroundStyle(.white)
                .frame(width:48,height:48).background(Color(rgb:0x396a8b),in:Circle())
                .offset(x:stick.width*30,y:stick.height*30)
        }
        .frame(width:108,height:108).glassEffect(in:.circle).contentShape(Circle())
        .gesture(DragGesture(minimumDistance:0).updating($stick) { drag, value, _ in
            let x = drag.location.x-54, y = drag.location.y-54
            let length = hypot(x,y)
            value = length < 5 ? .zero : CGSize(width:x/max(30,length),height:y/max(30,length))
        })
        .onChange(of:stick) { _, value in input.stick = value }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Move Pip")
        .accessibilityIdentifier("visitJoystick")
    }

    private var jump: some View {
        VStack(spacing:3) {
            Image(systemName:"arrow.up").font(.headline.bold())
            Text("Jump").font(.subheadline.bold())
            Text("Hold to swim").font(.caption2)
        }
        .frame(width:96,height:96).foregroundStyle(.white)
        .background(Color(rgb:holding ? 0x285772 : 0x396a8b),in:Circle())
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance:0)
            .updating($holding) { _, value, _ in value = true }
            .onChanged { _ in
                if !input.held { input.jump = true; input.held = true }
            }
            .onEnded { _ in input.held = false })
        .onChange(of:holding) { _, pressed in if !pressed { input.held = false } }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Jump")
        .accessibilityHint("Hold to swim up")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { input.jump = true }
        .accessibilityIdentifier("visitJump")
    }
}

private struct OceanScene: View {
    let model: AquariumStore?
    let tank: Tank
    let command: ActivityCommand?
    let decorating: Bool
    @Binding var draft: Tank
    @Binding var selected: Decoration
    @Binding var viewport: TankViewport
    @Binding var builder: Builder
    let screen: CGRect
    let glassPreview: GlassOpacity?
    @Binding var input: VisitInput
    let onEnjoy: (Decoration) -> Void
    private var glass: GlassOpacity { glassPreview ?? tank.glass }
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var motion = TankMotion()
    @State private var slideOrigin: Int?
    @State private var drag: (origin: CGPoint, snapshot: Tank, previous: Decoration, placeOnTap: Bool)?
    @State private var stroke: (start: FloorCell, patch: Set<FloorCell>)?
    @State private var brushing: BrushStroke?
    @State private var bubbles: [ScrubBurst] = []
    @State private var brushFeedback: (text: String, until: Double)?
    private var swimming: FloorPoint? {
        motion.pose.action == .swim ? FloorPoint(site:motion.site,point:motion.position) : nil
    }

    var body: some View {
        GeometryReader { frame in
            let size = frame.size
            let clear = frame.frame(in:.global)
            let canvas = screen.offsetBy(dx:-clear.minX,dy:-clear.minY)
            let preview = expanding ? builder.preview(tank.plan) : nil
            let map = HabitatLens(size,plan:tank.plan,viewport:viewport,
                                  building:preview == nil ? nil : builder.selection,
                                  preview:preview,drawingBounds:canvas)
            let shell = map.includingPreview(preview)
            ZStack {
                HabitatGlass(map:shell,seed:tank.scenery,care:tank.care,hour:SurfaceCare.hour,glass:glass).equatable()
                Drift(map:map,seed:tank.scenery,phase:reduced ? 0 : motion.clock)
                if !decorating, let target = motion.walkTarget {
                    let lens = map.lens(target.site)
                    let width = max(15,15*lens.pixel)
                    PixelOval(color:Color(rgb:0xccffec),rim:Color(rgb:0x087c83))
                        .frame(width:width,height:width/2)
                        .position(lens.project(target.point))
                }
                contents(shell).opacity(drawing ? 0.36 : 1)
                FrontGlass(map:shell,seed:tank.scenery,care:tank.care,hour:SurfaceCare.hour,glass:glass).equatable()
                if painting {
                    BrushGuide(map:map,target:builder.brush.target,roots:plantRoots,
                               activeRoot:builder.brush.activeRoot).equatable()
                    ScrubFeedback(bursts:bubbles,clock:motion.clock,reduced:reduced)
                }
                if drawing {
                    FloorDrawingGuide(map:map,level:builder.level(in:tank.plan),step:builder.floorStep,
                                      preview:stroke?.patch ?? [],erasing:builder.erasing)
                }
            }
            .frame(width:canvas.width,height:canvas.height)
            .position(x:canvas.midX,y:canvas.midY)
            .overlay {
                // Only the drawing extends under the menus. Let the controls
                // receive their own touches, even through transparent glass.
                TankTouchSurface(origin:canvas.origin) { handle($0,size:size,map:map,canvas:canvas) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier(model == nil ? "visitSurface" : "tankSurface")
                    .accessibilityLabel("Aquarium view")
                    .accessibilityValue(surfaceDescription)
            }
            .overlay {
                if expanding {
                    AttachmentPoints(map:map,builder:$builder)
                        .frame(width:canvas.width,height:canvas.height)
                        .position(x:canvas.midX,y:canvas.midY)
                }
            }
            .overlay(alignment:.top) {
                if painting, let brushFeedback, brushFeedback.until > motion.clock {
                    Text(brushFeedback.text)
                        .font(.caption.bold().monospacedDigit())
                        .padding(.horizontal,13).padding(.vertical,7)
                        .glassEffect().padding(.top,4).allowsHitTesting(false)
                }
            }
            .onChange(of:viewport != TankViewport()) { _,manual in
                if manual { viewport.referenceSize = size }
            }
            .onChange(of:size.width) { _,_ in
                if viewport.referenceSize != nil { viewport.referenceSize = size }
            }
            .task(id: scenePhase == .active ? (decorating ? 1 : 0) : -1) {
                guard scenePhase == .active else { return }
                var previous=ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled {
                    do { try await Task.sleep(for:.milliseconds(33)) } catch { return }
                    let now=ProcessInfo.processInfo.systemUptime
                    let room = model?.tank ?? tank
                    let camera=HabitatLens(size,plan:room.plan,viewport:viewport).lens(motion.site)
                    let wasWalking = motion.walkTarget != nil
                    let controls = model == nil ? input : nil
                    if controls?.jump == true { input.jump = false }
                    if let kind=motion.advance(min(now-previous,0.1),room,lens:camera,
                                               editing:decorating,reducedMotion:reduced,visitInput:controls) {
                        if let model { model.remember(motion,moment:kind) }
                        else { onEnjoy(kind) }
                    } else if let model, wasWalking && motion.grounded && motion.walkTarget == nil && !decorating {
                        model.remember(motion,finishedWalk:true)
                    }
                    previous=now
                }
            }
        }
        .onAppear { motion.prepare(in:model?.tank ?? tank) }
        .onChange(of: command) { _, command in
            if let model, let command { motion.visit(command.target,model.tank,requested:true) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                cancelBrush()
                stroke = nil
                drag=nil
                if phase == .background { model?.remember(motion) }
            }
        }
        .onChange(of: decorating) { _,_ in brushing=nil; bubbles=[]; brushFeedback=nil; stroke=nil; drag=nil; motion.resetTrip(in:model?.tank ?? tank) }
        .onChange(of: builder.tool) { _,_ in cancelBrush(); stroke=nil; drag=nil; slideOrigin=nil }
        .onChange(of: builder.brush.target) { _,_ in cancelBrush() }
        .onChange(of: builder.brush.glassStyle) { _,_ in cancelBrush() }
        .onChange(of: builder.brush.species) { _,_ in brushFeedback = nil }
    }

    private var expanding: Bool { decorating && builder.active }
    private var drawing: Bool { decorating && builder.tool == .floors }
    private var painting: Bool { decorating && builder.tool == .brush }
    private var plantRoots: Set<WallCell> {
        guard builder.brush.planting, let care = draft.care else { return [] }
        return Set(care.plants.keys)
    }

    private var surfaceDescription: String {
        if painting {
            let count = draft.care?.floors.count ?? 0
            let glass = draft.care?.walls.count ?? 0
            let value = "\(builder.brush.target.rawValue), \(count) floor tiles, \(glass) glass tiles"
            guard builder.brush.planting else { return value }
            let plants = draft.care?.plants.count ?? 0
            return value + (plants == 1 ? ", 1 wall plant" : ", \(plants) wall plants")
        }
        if drawing { return builder.erasing ? "Erase floor" : "Draw floor" }
        if expanding { return "Expand" }
        if decorating { return selected.title }
        let state: String
        switch motion.pose.action {
        case .sit: state = "Sitting"
        case .reach: state = "Reaching"
        case .sleep: state = motion.asleep ? "Sleeping" : "Lying down"
        case .climb: state = motion.currentProp == nil ? "Stepping up" : "Climbing"
        case .walk: state = motion.stepLift > 0 ? "Stepping up" : "Walking"
        case .stand: state = "Standing"
        case .swim, .transition: state = motion.walkTarget == nil ? "Swimming" : "Approaching floor"
        }
        let offset = abs(viewport.x)+abs(viewport.y) > 0.001 ? ", view moved" : ""
        return state + offset
    }

    private func paradeOffset(_ lens: TankLens) -> CGSize {
        guard !reduced && !decorating else { return .zero }
        let side = lens.propSize(.duck)
        return CGSize(width:motion.duckOffset.width*side,height:motion.duckOffset.height*side)
    }

    // The bath foreground draws the borrowed duck during the seated pose.
    private func inBath(_ kind: Decoration) -> Bool {
        kind == .duck && !decorating && motion.currentProp == .tub && motion.companions.contains(.duck)
            && motion.pose.action == .sit && motion.pose.frame == 3
    }

    private func contents(_ map: HabitatLens) -> some View {
        let floors = FloorOcclusion(map,care:tank.care,opacity:glass.floor,swimming:swimming)
        let pip = motion.sceneDepth(map,in:tank)
        return ZStack {
            if decorating && builder.tool == .objects {
                ObjectAnchor(lens:map.lens(tank.plan.home(selected)),position:draft.point(selected))
            }
            ForEach(tank.placed) { kind in
                let site = tank.plan.home(kind)
                let lens = map.lens(site)
                let p = tank.point(kind)
                if !inBath(kind) && !kind.isRug && tank.attachments?[kind] == nil && map.plan.supports(FloorPoint(site:site,point:p)) {
                    let base = kind.footprint
                    let shadow = min(43,base.u+base.v)*lens.pixel
                    PixelOval(color:Color(rgb:0x3e3843).opacity(0.27))
                        .frame(width:shadow,height:shadow*0.27)
                        .position(lens.project(p))
                        .offset(x:kind == .duck ? paradeOffset(lens).width : 0)
                        .visibleThrough(floors.visible(tank.propDepth(kind)))
                }
            }
            SpriteStack(tank:tank,map:map,floors:floors,pip:pip,grassPhase:reduced ? 0 : motion.clock) { kind,lens in
                if !inBath(kind) { prop(kind,tank.point(kind),lens) }
            } resident: {
                let lens = map.lens(motion.site)
                ZStack {
                    if motion.grounded && [.stand,.walk,.climb,.reach].contains(motion.pose.action) {
                        let point = lens.project(motion.position)
                        PixelOval(color:Color(rgb:0x3b5167).opacity(0.24))
                            .frame(width:13*lens.pixel,height:3*lens.pixel)
                            .position(x:point.x,y:point.y+16*lens.pixel)
                    }
                    resident(lens,map:map)
                }
            }
        }
    }

    private func artPixel(_ pt: CGPoint, kind: Decoration, lens: TankLens) -> CGPoint {
        let center = lens.center(tank.point(kind),kind)
        let shift = kind == .duck ? paradeOffset(lens) : .zero
        let dx = (pt.x-center.x-shift.width)/lens.pixel
        let dy = (pt.y-center.y-shift.height)/lens.pixel
        return CGPoint(x:32+(tank.flipped(kind) ? -dx : dx),y:32+dy)
    }

    // Breathing changes only the upper-body pixels. Both feet stay planted.
    private var displayedPose: SpritePose {
        var pose = motion.pose
        if reduced || decorating { return pose.still }
        if pose.action == .stand { pose.frame = SpritePose.breathingFrame(at:motion.clock) }
        return pose
    }

    private var quilt: QuiltEdge? {
        guard motion.currentProp == .bed, motion.asleep else { return nil }
        return QuiltEdge(flipped:tank.flipped(.bed))
    }

    private func touchesPip(_ pt: CGPoint, lens: TankLens) -> Bool {
        let center = lens.project(motion.position)
        let x = Int(floor(20+(pt.x-center.x)/lens.pixel))
        let y = Int(floor(20+(pt.y-center.y)/lens.pixel))
        guard (0..<40).contains(x), (0..<40).contains(y), y < (quilt?.height(at:x) ?? 40) else { return false }
        let blink = !reduced && motion.clock.truncatingRemainder(dividingBy:4.4) > 4.23
        return tank.residents[0].look.pixels(closedEyes:blink,pose:displayedPose)[y*40+x] != 0
    }

    // Try every visible pixel before offering any enlarged tap target.
    private func objectHit(_ pt: CGPoint, map: HabitatLens, floors: FloorOcclusion,
                           above pip: SceneDepth? = nil, ignoring dragged: Decoration? = nil) -> Decoration? {
        var fallback: Decoration?
        for kind in tank.ordered().reversed() where kind != dragged && !inBath(kind) {
            let depth = tank.propDepth(kind)
            if let pip, depth < pip { break }
            let lens = map.lens(tank.plan.home(kind))
            guard floors.visible(depth)?.contains(pt) != false else { continue }
            let pixel = artPixel(pt,kind:kind,lens:lens)
            if TankProp.contains(kind,pixel:pixel) { return kind }
            if fallback == nil && pip == nil && dragged == nil {
                let near = decorating ? lens.hits(pt,kind:kind,in:tank)
                                      : TankProp.contains(kind,pixel:pixel,tolerance:2)
                if near { fallback = kind }
            }
        }
        return fallback
    }

    // Snap the base of the dragged item, not the finger, to a visible
    // tabletop. Never snap through an intervening object or opaque floor.
    private func displayTarget(_ pt: CGPoint, map: HabitatLens) -> Attachment? {
        guard let host = objectHit(pt,map:map,floors:FloorOcclusion(map,care:tank.care),ignoring:selected),
              host.surfaceHeight != nil else { return nil }
        let lens = map.lens(tank.plan.home(host))
        let slots = (0...1).filter { tank.canAttach(selected,to:host,slot:$0) }
        func distance(_ slot: Int) -> CGFloat {
            let target = lens.project(tank.displayPoint(on:host,slot:slot))
            return hypot(pt.x-target.x,pt.y-target.y)
        }
        guard let nearest = slots.min(by:{ distance($0) < distance($1) }),
              distance(nearest) <= 7*lens.pixel else { return nil }
        return Attachment(host:host,slot:nearest)
    }

    private func playTap(_ pt: CGPoint, map: HabitatLens) {
        let floors = FloorOcclusion(map,care:tank.care,swimming:swimming)
        let pip = motion.sceneDepth(map,in:tank)
        let onPip = touchesPip(pt,lens:map.lens(motion.site))
            && WaterSilhouette(map:map).path(in:.zero).contains(pt)
            && floors.visible(pip,resident:true)?.contains(pt) != false
        if let kind = objectHit(pt,map:map,floors:floors,above:onPip ? pip : nil) {
            if let learned = motion.tapProp(kind,in:tank), model != nil { onEnjoy(learned) }
        } else if onPip { motion.greet() }
        else if model != nil, let floor = map.floorHit(pt) { motion.walkFromTap(to:floor,in:tank) }
    }

    private func cancelBrush() {
        if let brushing { draft = brushing.snapshot }
        brushing = nil
        bubbles = []
        brushFeedback = nil
    }

    private func plant(at p: CGPoint, map: HabitatLens) {
        let brush = builder.brush
        var care = draft.care ?? SurfaceCare()
        // Tiles arrive nearest first. Keep a marked root reachable through
        // empty panes, even if a room was added in front of it later.
        let hits = brush.target.tiles(in:map).filter { $0.path.contains(p) }
        let marked = hits.first { care.plants[$0.cell] != nil }
        guard let tile = marked ?? (brush.species == nil ? nil : hits.first) else { return }
        let hour = SurfaceCare.hour
        let inspecting = care.plants[tile.cell]?.species == brush.species
        if care.plant(brush.species,on:tile.cell,hour:hour,ageHours:inspecting ? nil : brush.plantAge) {
            builder.history.append((draft,builder.selection))
            draft.care = care
        }
        if let plant = care.plants[tile.cell] {
            builder.brush.activeRoot = tile.cell
            builder.brush.plantAge = plant.ageHours(at:hour)
            brushFeedback = ("\(plant.species.rawValue) · Adjust growth below",motion.clock+1.4)
        } else {
            brushFeedback = ("Plant removed",motion.clock+1.2)
        }
    }

    private func paint(to point: CGPoint, map: HabitatLens) {
        guard var line = brushing else { return }
        var care = draft.care ?? SurfaceCare()
        let hour = SurfaceCare.hour
        let brush = builder.brush
        func floorCell(_ p: CGPoint) -> FloorCell? {
            map.floorHit(p).flatMap { map.plan.supportCell(at:$0) }
        }
        func report(_ name: String, _ amount: Double, bubblesAt center: CGPoint?) {
            brushFeedback = ("\(name) \(Int((amount*100).rounded()))%",motion.clock+1.2)
            if let center {
                bubbles.removeAll { motion.clock-$0.start > 0.7 }
                bubbles.append(ScrubBurst(center:center,start:motion.clock))
            }
        }
        // Interpolate faster swipes at a fraction of the projected tile pitch.
        let a = line.last
        let steps = max(1,Int(ceil(hypot(point.x-a.x,point.y-a.y)/max(1,map.radius*Room.unit/4))))
        for i in 1...steps {
            let t = CGFloat(i)/CGFloat(steps)
            let p = CGPoint(x:a.x+t*(point.x-a.x),y:a.y+t*(point.y-a.y))
            if brush.target == .floor {
                guard let key = floorCell(p) else {
                    line.lastFloor = nil
                    line.floorPass = BrushPass()
                    continue
                }
                guard line.lastFloor != key else { continue }
                line.lastFloor = key
                let changes = line.floorPass.dab(at:key) { dx,dy in
                    let near = FloorCell(level:key.level,step:key.step,u:key.u+dx,v:key.v+dy)
                    let a = map.floorVertex(.init(u:near.u,v:near.v),level:key.level,height:key.height)
                    let b = map.floorVertex(.init(u:near.u+1,v:near.v+1),level:key.level,height:key.height)
                    // Stop at holes, raised surfaces and other rooms in front.
                    let middle = CGPoint(x:(a.x+b.x)/2,y:(a.y+b.y)/2)
                    return floorCell(middle) == near ? near : nil
                }
                var changed = false
                for (tile,strength) in changes {
                    if care.applyFloor(to:tile,finish:brush.finish,strength:strength,hour:hour) { changed = true }
                }
                let finish = care.floors[key]
                let amount = finish?.coverage ?? 0
                let reef = finish?.reefOpacity ?? 1
                switch brush.style {
                case .clean: report("Clean",1-max(amount,reef),bubblesAt:changed ? p : nil)
                case .reef: report("Reef",reef,bubblesAt:nil)
                default: report(brush.style.rawValue,amount,bubblesAt:nil)
                }
            } else {
                // Stay on this square until the pointer leaves it, even if
                // the last scrub just revealed another pane behind it.
                if let last = line.lastPane, line.panes[last].tile.path.contains(p) { continue }
                var nearest: Int?
                for (i,pane) in line.panes.enumerated() where pane.box.contains(p) && pane.tile.path.contains(p) {
                    if nearest == nil { nearest = i }
                    if brush.addAlgae || care.canScrub(pane.tile.cell,seed:draft.scenery,hour:hour) {
                        nearest = i
                        break
                    }
                }
                line.lastPane = nearest
                guard let index = nearest else { line.glassPass = BrushPass(); continue }
                let pane = line.panes[index]
                let key = pane.tile.cell
                let available = line.available
                let changes = line.glassPass.dab(at:key) { dx,dy in
                    let near = key.neighbor(dx:dx,dy:dy)
                    return available.contains(near) ? near : nil
                }
                var changed = false
                for (tile,strength) in changes {
                    if care.applyAlgae(to:tile,adding:brush.addAlgae,seed:draft.scenery,
                                       hour:hour,strength:strength) { changed = true }
                }
                report("Algae",care.algae(key,seed:draft.scenery,hour:hour),
                       bubblesAt:changed && !brush.addAlgae ? p : nil)
            }
        }
        if care != draft.care { draft.care = care }
        line.last = point
        brushing = line
    }

    private func handle(_ event: TankInput, size: CGSize, map: HabitatLens, canvas: CGRect) {
        func cell(_ pt: CGPoint) -> FloorCell? {
            map.floorCell(at:pt,level:builder.level(in:tank.plan),step:builder.floorStep)
        }
        func place(_ pt: CGPoint) {
            if let drag, !drag.placeOnTap, let link = displayTarget(pt,map:map) {
                if draft.attachments?[selected] != link {
                    draft.attach(selected,to:link.host,slot:link.slot)
                }
            } else if let floor = map.floorHit(pt) {
                // A brief pass across a tabletop must not change the layer
                // or ownership of an item dropped on the floor.
                if let drag, draft.attachments?[selected] != drag.snapshot.attachments?[selected] {
                    draft = drag.snapshot
                }
                draft.placeOnFloor(selected,at:floor)
            } else if let drag, draft.attachments?[selected] != drag.snapshot.attachments?[selected] {
                draft = drag.snapshot
            }
        }
        switch event {
        case .start(let pt):
            guard decorating else { return }
            if painting {
                // Only commit individual plants on tap release. A drag or
                // pinch must never leave a trail of new roots.
                guard !builder.brush.planting else { return }
                let target = builder.brush.target
                let visible = CGRect(origin:.zero,size:map.size)
                let tiles = target.tiles(in:map)
                brushing = BrushStroke(snapshot:draft,last:pt,available:Set(tiles.map(\.cell)),panes:tiles.compactMap {
                    let box = $0.path.boundingRect
                    return box.intersects(visible) ? ($0,box) : nil
                })
                paint(to:pt,map:map)
            } else if expanding {
                slideOrigin = builder.face == nil ? nil : builder.offset
            } else if drawing {
                guard let first = cell(pt), tank.plan.contains(first) else { return }
                stroke = (first,tank.plan.floorPatch(from:first,through:first))
            } else {
                if let hit = objectHit(pt,map:map,floors:FloorOcclusion(map,care:tank.care)) {
                    let lens = map.lens(tank.plan.home(hit))
                    drag = (lens.project(draft.point(hit)),draft,selected,false)
                    selected = hit
                    return
                }
                if map.floorHit(pt) != nil { drag = (pt,draft,selected,true) }
            }
        case .move(let start, let pt, let delta):
            if painting {
                paint(to:pt,map:map)
            } else if expanding, let edge = builder.face, let offset = slideOrigin {
                let sign = edge == .upperRight || edge == .lowerLeft ? 1.0 : -1.0
                let shift = ((pt.x-start.x)*sign+(pt.y-start.y)*0.5)/(1.25*Room.unit*map.radius)
                builder.slide(to:offset+Int(shift.rounded()),in:tank.plan)
            } else if !decorating || expanding {
                viewport.pan(by:delta,in:size)
            } else if drawing {
                if let first = stroke?.start, let end = cell(pt) {
                    stroke = (first,tank.plan.floorPatch(from:first,through:end))
                }
            } else if let drag {
                place(CGPoint(x:drag.origin.x+pt.x-start.x,y:drag.origin.y+pt.y-start.y))
            }
        case .finish(let start, let moved):
            if painting {
                if builder.brush.planting {
                    if !moved { plant(at:start,map:map) }
                    return
                }
                if let brushing, brushing.snapshot.care != draft.care {
                    builder.history.append((brushing.snapshot,builder.selection))
                }
                brushing = nil
            } else if expanding {
                slideOrigin = nil
                if !moved, let site = map.nearest(start) {
                    builder.cancelPreview()
                    builder.selection = site
                }
            } else if drawing {
                if let stroke { builder.paint(stroke.patch,in:&draft) }
                stroke = nil
            } else if decorating {
                if let drag {
                    if drag.placeOnTap && !moved { place(start) }
                    if draft != drag.snapshot { builder.history.removeAll() }
                }
                drag = nil
            } else if !moved {
                playTap(start,map:map)
            }
        case .cancel:
            cancelBrush()
            slideOrigin = nil
            stroke = nil
            if let drag {
                draft = drag.snapshot
                selected = drag.previous
            }
            drag = nil
        case .transform(let factor, let center, let delta):
            var next = viewport
            let focus = CGPoint(x:center.x+canvas.minX,y:center.y+canvas.minY)
            next.pinch(by:factor,around:focus,in:size)
            next.pan(by:delta,in:size)
            viewport = next
        }
    }

    private func prop(_ kind: Decoration, _ p: TankPoint, _ lens: TankLens) -> some View {
        let active=(motion.activeUntil[kind] ?? 0) > motion.clock
        let chosen=decorating && builder.tool == .objects && selected == kind
        let side=lens.propSize(kind)
        return TankProp(kind:kind,phase:reduced ? 0 : motion.clock,active:active)
            .frame(width:side,height:side)
            .overlay {
                if !decorating { PropAction(kind:kind,motion:motion,resident:tank.residents[0]) }
            }
            .scaleEffect(x:tank.flipped(kind) ? -1 : 1,y:1)
            .offset(kind == .duck ? paradeOffset(lens) : .zero)
            .brightness(chosen ? 0.10 : 0)
            .position(lens.center(p,kind))
            .accessibilityIdentifier(kind.rawValue)
    }

    private func resident(_ lens: TankLens,map: HabitatLens) -> some View {
        let p=motion.position
        let side=lens.swimmerSize(p)
        let phase=motion.clock
        let person=tank.residents[0]
        return ResidentSprite(resident:person,phase:phase,pose:displayedPose)
            .frame(width:side,height:side)
            .underQuilt(quilt)
            .clipShape(WaterSilhouette(map:map,center:lens.project(p)),style:FillStyle(antialiased:false))
            .overlay { ResidentReactions(motion:motion,outfit:person.look.outfit) }
            .opacity(decorating ? 0.35 : 1)
            .position(lens.project(p))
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
    let origin: CGPoint
    var send: (TankInput) -> Void
    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.backgroundColor = .clear
        return view
    }
    func updateUIView(_ view: TouchView, context: Context) {
        view.send = send
        view.origin = origin
    }

    final class TouchView: UIView {
        var send: ((TankInput) -> Void)?
        var origin = CGPoint.zero
        private var fingers = Set<UITouch>()
        private var start = CGPoint.zero
        private var previous = CGPoint.zero
        private var distance: CGFloat = 0
        private var moved = false
        private var transforming = false

        private func point(_ touch: UITouch) -> CGPoint {
            let p = touch.location(in:self)
            return CGPoint(x:p.x-origin.x,y:p.y-origin.y)
        }

        private func pair() -> (CGPoint, CGFloat) {
            let pts = fingers.map(point)
            let a = pts[0], b = pts[1]
            return (CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2), max(1,hypot(a.x-b.x,a.y-b.y)))
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            fingers.formUnion(touches)
            if fingers.count == 1, let touch = fingers.first {
                moved = false
                transforming = false
                start = point(touch)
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
            } else if let pt = fingers.first.map(point) {
                if !moved && hypot(pt.x-start.x, pt.y-start.y) < 4 { return }
                moved = true
                send?(.move(start, pt, CGSize(width: pt.x-previous.x, height: pt.y-previous.y)))
                previous = pt
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            // UIKit may deliver a final location beyond the last move. Include
            // that tile in a stroke and never turn a quick swipe into a tap.
            if !transforming, let point = touches.first.map(point), point != previous,
               moved || hypot(point.x-start.x,point.y-start.y) >= 4 {
                moved = true
                send?(.move(start,point,CGSize(width:point.x-previous.x,height:point.y-previous.y)))
            }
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

private struct BrushStroke {
    let snapshot: Tank
    var last: CGPoint
    let available: Set<WallCell>
    let panes: [(tile: WallTile,box: CGRect)]
    var lastPane: Int?
    var lastFloor: FloorCell?
    var floorPass = BrushPass<FloorCell>()
    var glassPass = BrushPass<WallCell>()
}

private struct BrushGuide: View, Equatable {
    let map: HabitatLens
    let target: SurfaceBrush.Target
    let roots: Set<WallCell>
    let activeRoot: WallCell?
    static func == (a: Self, b: Self) -> Bool {
        a.target == b.target && a.roots == b.roots && a.activeRoot == b.activeRoot &&
            a.map.plan == b.map.plan && a.map.radius == b.map.radius &&
            a.map.origin == b.map.origin && a.map.size == b.map.size
    }
    var body: some View {
        Canvas { ctx,_ in
            var grid = Path()
            var marks = Path()
            var selected = Path()
            if target == .floor {
                func outline(_ cell: FloorCell) {
                    grid.addPath(FloorArt.diamond(cell) {
                        map.floorVertex($0,level:cell.level,height:$1)
                    })
                }
                for room in map.plan.sections.values {
                    for u in room.u..<room.u+room.side {
                        for v in room.v..<room.v+room.side {
                            let center = room.floorPoint(CGPoint(x:Double(u)+0.5,y:Double(v)+0.5))
                            if map.plan.hasFloor(in:room,at:center) {
                                outline(FloorCell(level:room.level,step:0,u:u,v:v))
                            }
                        }
                    }
                }
                for cell in map.plan.floors { outline(cell) }
            } else {
                for tile in target.tiles(in:map) {
                    grid.addPath(tile.path)
                    if tile.cell == activeRoot { selected = tile.path }
                    else if roots.contains(tile.cell) { marks.addPath(tile.path) }
                }
            }
            ctx.stroke(grid,with:.color(.white.opacity(0.38)),lineWidth:0.7)
            if !marks.isEmpty {
                ctx.stroke(marks,with:.color(Color(rgb:0x13576b)),lineWidth:2.5)
                ctx.stroke(marks,with:.color(Color(rgb:0xfff5ae)),lineWidth:1.25)
            }
            if !selected.isEmpty {
                ctx.stroke(selected,with:.color(Color(rgb:0x13576b)),lineWidth:4)
                ctx.stroke(selected,with:.color(.white),lineWidth:2)
            }
        }.allowsHitTesting(false)
    }
}

private struct ScrubBurst {
    let center: CGPoint
    let start: Double
}

private struct ScrubFeedback: View {
    let bursts: [ScrubBurst]
    let clock: Double
    let reduced: Bool
    var body: some View {
        Canvas { ctx,_ in
            for burst in bursts {
                let t = (clock-burst.start)/0.7
                guard (0..<1).contains(t) else { continue }
                for i in -1...1 {
                    let drift = reduced ? 0 : t
                    let x = burst.center.x + Double(i)*(6+9*drift)
                    let y = burst.center.y - drift*(i == 0 ? 38 : 25)
                    ReefArt.bubble(CGPoint(x:x,y:y),pixel:i == 0 ? 2 : 1.4,alpha:1-t,in:&ctx)
                }
            }
        }.allowsHitTesting(false)
    }
}
