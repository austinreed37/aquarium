import SwiftUI

struct Builder {
    var active = false
    var selection = Site.main
    var history: [(Habitat, Site)] = []
    private enum Target {
        case edge(Face)
        case vertical(Int)
    }
    private var target: Target?
    var hasPreview: Bool { target != nil }
    var face: Face? {
        if case let .edge(edge) = target { return edge }
        return nil
    }
    var levelDelta: Int {
        if case let .vertical(delta) = target { return delta }
        return 0
    }
    var side = Room.standard
    var offset = 0

    func preview(_ plan: Habitat) -> Room? {
        switch target {
        case let .edge(face):
            plan.proposal(from:selection,face:face,side:side,offset:offset)
        case let .vertical(delta):
            plan.vertical(from:selection,delta:delta,side:side)
        case nil:
            nil
        }
    }
    mutating func cancelPreview() {
        target = nil
        offset = 0
    }
    func offsets(_ plan: Habitat) -> [Int] {
        guard let face else { return [] }
        return plan.offsets(from:selection,face:face,side:side)
    }
    func sizes(_ plan: Habitat, _ face: Face) -> [Int] {
        Room.sizes.filter { !plan.offsets(from:selection,face:face,side:$0).isEmpty }
    }
    func verticalSizes(_ plan: Habitat, delta: Int) -> [Int] {
        Room.sizes.filter { plan.vertical(from:selection,delta:delta,side:$0) != nil }
    }
    mutating func startVertical(_ delta: Int, in plan: Habitat) {
        guard let room = plan.sections[selection],
              let valid = verticalSizes(plan,delta:delta).min(by:{ abs($0-room.side) < abs($1-room.side) }) else { return }
        target = .vertical(delta)
        side = valid
        offset = 0
    }
    mutating func start(_ edge: Face, in plan: Habitat) {
        guard let room = plan.sections[selection] else { return }
        let preferred = hasPreview ? side : room.side
        guard let valid = sizes(plan,edge).min(by:{ abs($0-preferred) < abs($1-preferred) }) else { return }
        target = .edge(edge)
        side = valid
        slide(to:(room.side-side)/2,in:plan)
    }
    mutating func slide(to target: Int,in plan: Habitat) {
        if let initial = offsets(plan).min(by:{ abs($0-target) < abs($1-target) }) { offset = initial }
    }
    mutating func resize(_ new: Int,in plan: Habitat) {
        let middle = offset*2+side
        side = new
        guard face != nil else { return }
        slide(to:Int((Double(middle-new)/2).rounded(.towardZero)),in:plan)
    }
    mutating func attach(to tank: inout Tank) {
        var plan = tank.plan
        guard let proposal = preview(plan), let added = plan.add(proposal) else { return }
        history.append((tank.plan,selection))
        tank.plan = plan
        selection = added
        cancelPreview()
    }
}

private extension Face {
    var title: String {
        switch self {
        case .upperRight: "upper right"
        case .lowerRight: "lower right"
        case .lowerLeft: "lower left"
        case .upperLeft: "upper left"
        }
    }
}

struct ExpansionTools: View {
    @Binding var builder: Builder
    @Binding var draft: Tank
    @Binding var viewport: TankViewport
    private var reduced: Habitat? { draft.plan.removing(builder.selection) }
    private var level: Int { draft.plan.sections[builder.selection]?.level ?? 0 }

    var body: some View {
        VStack(spacing:10) {
            if builder.hasPreview {
                HStack {
                    Button("Cancel preview",systemImage:"xmark") { builder.cancelPreview() }
                        .labelStyle(.iconOnly).buttonStyle(.bordered).accessibilityIdentifier("cancelRoom")
                    Spacer()
                    heading(builder.side,level:level+builder.levelDelta)
                    Spacer()
                    Button("Add",systemImage:"plus") {
                        builder.attach(to:&draft)
                        viewport = TankViewport()
                    }.buttonStyle(.borderedProminent).tint(Color(rgb:0x086376)).foregroundStyle(.white)
                        .disabled(builder.preview(draft.plan) == nil)
                        .accessibilityIdentifier("attachRoom")
                }
                if let face = builder.face {
                    selector("Size",values:builder.sizes(draft.plan,face),current:builder.side) {
                        builder.resize($0,in:draft.plan)
                    }
                    selector("Slide",values:builder.offsets(draft.plan),current:builder.offset) {
                        builder.slide(to:$0,in:draft.plan)
                    }
                } else {
                    selector("Size",values:builder.verticalSizes(draft.plan,delta:builder.levelDelta),current:builder.side) {
                        builder.resize($0,in:draft.plan)
                    }
                    Text("The rooms share one open space.")
                        .font(.footnote)
                }
            } else {
                HStack {
                    Button("Undo",systemImage:"arrow.uturn.backward") {
                        if let (plan, site) = builder.history.popLast() {
                            draft.plan = plan
                            builder.selection = site
                            viewport = TankViewport()
                        }
                    }.disabled(builder.history.isEmpty).accessibilityIdentifier("undoSection")
                    Spacer()
                    let size = draft.plan.sections[builder.selection]?.side ?? Room.standard
                    heading(size,level:level)
                    Spacer()
                    Button("Remove room",systemImage:"trash") {
                        guard let reduced else { return }
                        builder.history.append((draft.plan,builder.selection))
                        draft.plan = reduced
                        builder.selection = .main
                        viewport = TankViewport()
                    }.disabled(reduced == nil).accessibilityIdentifier("removeSection")
                }.buttonStyle(.bordered).labelStyle(.iconOnly)
                HStack {
                    verticalButton(1)
                    verticalButton(-1)
                }
                Text("Tap a grid to select a room. Tap + to extend a side.")
                    .font(.footnote).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            }
        }.tint(Color(rgb:0x086376))
    }

    private func heading(_ side: Int, level: Int) -> some View {
        VStack(spacing:1) {
            Text("\(side) × \(side) room").font(.headline)
            Text("Level \(level)").font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }.monospacedDigit()
    }

    private func verticalButton(_ delta: Int) -> some View {
        Button {
            builder.startVertical(delta,in:draft.plan)
            viewport = TankViewport()
        } label: {
            Label(delta > 0 ? "Above" : "Below",systemImage:delta > 0 ? "arrow.up" : "arrow.down")
                .font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:28)
        }
        .buttonStyle(.bordered)
        .disabled(builder.verticalSizes(draft.plan,delta:delta).isEmpty)
        .accessibilityIdentifier(delta > 0 ? "addAbove" : "addBelow")
    }

    private func selector(_ name:String,values:[Int],current:Int,action:@escaping (Int)->Void) -> some View {
        HStack {
            Text(name).font(.subheadline.weight(.semibold)).frame(width:44,alignment:.leading)
            Slider(value:Binding(get:{ Double(values.firstIndex(of:current) ?? 0) },
                                 set:{ i in if values.indices.contains(Int(i)) { action(values[Int(i)]) } }),
                   in:0...Double(max(1,values.count-1)),step:1)
                .accessibilityLabel(name).accessibilityValue(String(current))
                .disabled(values.count < 2)
        }
    }
}

struct AttachmentPoints: View {
    let map: HabitatLens
    @Binding var builder: Builder
    @Binding var draft: Tank
    @Binding var viewport: TankViewport

    var body: some View {
        let site = builder.selection
        let selection = diamond(map.lens(site))
        ZStack {
            // The water is open between levels. Show their selectable bases
            // only while building, including those without a physical floor.
            if map.plan.levels.count > 1 {
                ForEach(map.plan.sites.filter { $0 != site },id: \.self) { other in
                    diamond(map.lens(other))
                        .stroke(.white.opacity(0.88),style:StrokeStyle(lineWidth:1.5,dash:[5,4]))
                        .allowsHitTesting(false)
                }
            }
            selection.fill(Color.mint.opacity(0.22))
                .overlay { selection.stroke(.white,lineWidth:5) }
                .overlay { selection.stroke(Color(rgb:0x05757d),lineWidth:2) }
                .allowsHitTesting(false)
            if let room = builder.preview(map.plan) {
                let lens = map.previewLens(room)
                let shape = diamond(lens)
                shape.fill(Color(rgb:0x16b4ac).opacity(0.30))
                    .overlay { shape.stroke(.white,lineWidth:4) }
                    .overlay { shape.stroke(Color(rgb:0x046674),style:StrokeStyle(lineWidth:2,dash:[6,3])) }
                    .overlay {
                        previewMarker.position(lens.project(TankPoint(0,TankPoint.halfSpan)))
                    }
                    .allowsHitTesting(false)
            }
            ForEach(Face.allCases,id:\.rawValue) { edge in
                if builder.levelDelta == 0 && builder.face != edge && !builder.sizes(map.plan,edge).isEmpty {
                    Button {
                        builder.start(edge,in:map.plan)
                        viewport = TankViewport()
                    } label: {
                        Image(systemName:"plus").font(.headline.bold()).foregroundStyle(.white)
                            .frame(width:33,height:33)
                            .background(Color(rgb:0x066979),in:Circle())
                            .overlay { Circle().stroke(.white,lineWidth:2) }
                            .shadow(color:.black.opacity(0.13),radius:4,y:3)
                            .frame(width:44,height:44).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Extend " + edge.title)
                    .accessibilityIdentifier("edge-\(edge.rawValue)")
                    .position(map.plus(site,edge))
                }
            }
        }
    }

    private var previewMarker: some View {
        let icon = builder.levelDelta > 0 ? "arrow.up" : "arrow.down"
        let angle = builder.face == .upperRight || builder.face == .lowerLeft ? 26.565 : -26.565
        return Image(systemName:builder.face == nil ? icon : "arrow.left.and.right")
            .font(.title3.bold()).foregroundStyle(.white).padding(8)
            .background(Color(rgb:0x085c70),in:Circle())
            .rotationEffect(.degrees(builder.face == nil ? 0 : angle))
    }

    private func diamond(_ lens: TankLens) -> Path {
        Path { p in p.addLines(lens.diamond(0)); p.closeSubpath() }
    }
}
