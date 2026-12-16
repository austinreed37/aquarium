import SwiftUI

struct Builder {
    enum Tool { case objects, floors, brush, expand }
    var brush = SurfaceBrush()
    var tool = Tool.objects {
        didSet { if tool != oldValue { brush.activeRoot = nil } }
    }
    var active: Bool { tool == .expand }
    var selection = Site.main
    var history: [(Tank, Site)] = []
    var floorStep = 8
    var erasing = false

    func level(in plan: Habitat) -> Int { plan.sections[selection]?.level ?? 0 }

    mutating func paint(_ cells: Set<FloorCell>, in tank: inout Tank) {
        var plan = tank.plan
        if erasing { plan.floors.subtract(cells) }
        else { plan.floors.formUnion(cells) }
        guard plan != tank.plan else { return }
        history.append((tank,selection))
        tank.applyLayout(plan)
    }

    mutating func undo(in tank: inout Tank) {
        guard let (snapshot,site) = history.popLast() else { return }
        tank = snapshot
        selection = site
        if let root = brush.activeRoot {
            if let plant = tank.care?.plants[root], plant.species == brush.species {
                brush.plantAge = plant.ageHours(at:SurfaceCare.hour)
            } else {
                brush.activeRoot = nil
            }
        }
    }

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
        history.append((tank,selection))
        tank.applyLayout(plan)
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

struct FloorTools: View {
    @Binding var builder: Builder
    @Binding var draft: Tank

    private var level: Int { builder.level(in:draft.plan) }
    private var count: Int {
        draft.plan.floors.filter { $0.level == level && $0.step == builder.floorStep }.count
    }

    var body: some View {
        VStack(spacing:9) {
            HStack {
                Picker("Brush",selection:$builder.erasing) {
                    Text("Draw").tag(false)
                    Text("Erase").tag(true)
                }.pickerStyle(.segmented).frame(maxWidth:170)
                Spacer()
                if draft.plan.levels.count > 1 {
                    Menu {
                        ForEach(draft.plan.levels.reversed(),id:\.self) { z in
                            Button("Level \(z)") {
                                if let site = draft.plan.sites.first(where:{draft.plan.sections[$0]?.level == z}) {
                                    builder.selection = site
                                }
                            }
                        }
                    } label: {
                        HStack(spacing:3) {
                            Text("Level \(level)")
                            Image(systemName:"chevron.up.chevron.down").font(.caption)
                        }.font(.subheadline.bold())
                    }.accessibilityIdentifier("floorLevel")
                }
                Button("Undo",systemImage:"arrow.uturn.backward") { builder.undo(in:&draft) }
                    .labelStyle(.iconOnly).buttonStyle(.bordered)
                    .disabled(builder.history.isEmpty).accessibilityIdentifier("undoFloor")
            }
            HStack {
                Text("Height").font(.subheadline.weight(.medium))
                Slider(value:Binding(get:{Double(builder.floorStep)},set:{builder.floorStep = Int($0.rounded())}),
                       in:0...Double(FloorCell.steps.upperBound),step:1)
                    .accessibilityLabel("Height").accessibilityValue("\(builder.floorStep*5)%")
                Text("\(builder.floorStep*5)%").monospacedDigit().font(.subheadline.bold())
                    .frame(width:42,alignment:.trailing)
            }
            HStack {
                Text(builder.erasing ? "Drag to erase tiles at this height." :
                     builder.floorStep == 0 ? "Draw over an opening between levels." : "Drag across the grid or tap one tile.")
                    .minimumScaleFactor(0.8).lineLimit(1)
                Spacer()
                Text("\(count) \(count == 1 ? "tile" : "tiles")").bold().monospacedDigit()
                    .accessibilityIdentifier("floorTileCount")
            }.font(.footnote)
        }.tint(Color(rgb:0x086376))
    }
}

struct ExpansionTools: View {
    @Binding var builder: Builder
    @Binding var draft: Tank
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
                        builder.undo(in:&draft)
                    }.disabled(builder.history.isEmpty).accessibilityIdentifier("undoSection")
                    Spacer()
                    let size = draft.plan.sections[builder.selection]?.side ?? Room.standard
                    heading(size,level:level)
                    Spacer()
                    Button("Remove room",systemImage:"trash") {
                        guard let reduced else { return }
                        builder.history.append((draft,builder.selection))
                        draft.applyLayout(reduced)
                        builder.selection = .main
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

struct SurfaceBrush {
    enum Target: String, CaseIterable {
        case floor = "Floor", front = "Front", back = "Back", ceiling = "Ceiling"

        func tiles(in map: HabitatLens) -> [WallTile] {
            switch self {
            case .floor: []
            case .front, .back: map.wallTiles(front:self == .front)
            case .ceiling: map.ceilingTiles()
            }
        }
    }
    enum Style: String, CaseIterable {
        case clean = "Clean", reef = "Reef", moss = "Moss", grass = "Grass", pebbles = "Pebbles"

        var material: FloorMaterial? {
            switch self {
            case .clean: .bare
            case .reef: nil
            case .moss: .moss
            case .grass: .grass
            case .pebbles: .pebbles
            }
        }
        var icon: String {
            switch self {
            case .clean: "eraser.fill"
            case .reef: "water.waves"
            case .moss: "leaf.fill"
            case .grass: "leaf.circle.fill"
            case .pebbles: "circle.grid.2x2.fill"
            }
        }
    }
    enum GlassStyle { case scrub, algae, plants }
    var target = Target.floor {
        didSet {
            if target != oldValue { activeRoot = nil }
            if target == .ceiling && glassStyle == .plants { glassStyle = .scrub }
        }
    }
    var style = Style.moss
    var grassLength = GrassLength.medium
    var glassStyle = GlassStyle.scrub {
        didSet { if glassStyle != oldValue { activeRoot = nil } }
    }
    var addAlgae: Bool { glassStyle == .algae }
    var planting: Bool { glassStyle == .plants && (target == .front || target == .back) }
    var species: WallSpecies? = .pearlVines {
        didSet { activeRoot = nil }
    }
    var activeRoot: WallCell?
    var plantAge = 0
    var colors: [Style:Int] = [.moss:0x84bf53, .grass:0x60bd87, .pebbles:0xe0b790]
    var color: Int {
        get { colors[style] ?? 0 }
        set { colors[style] = newValue }
    }
    var finish: FloorFinish? {
        style.material.map { FloorFinish(material:$0,rgb:color,grassLength:grassLength) }
    }
}

struct BrushTools: View {
    @Binding var builder: Builder
    @Binding var draft: Tank
    @State private var editedRoot: WallCell?
    private let ocean = Color(rgb:0x106c70)
    private var brush: SurfaceBrush { builder.brush }

    var body: some View {
        VStack(spacing:brush.planting ? 3 : 8) {
            HStack {
                Picker("Surface",selection:$builder.brush.target) {
                    ForEach(SurfaceBrush.Target.allCases,id:\.self) { target in
                        Text(target.rawValue).tag(target)
                    }
                }.pickerStyle(.segmented)
                Button("Undo",systemImage:"arrow.uturn.backward") { builder.undo(in:&draft) }
                    .labelStyle(.iconOnly).buttonStyle(.bordered)
                    .disabled(builder.history.isEmpty).accessibilityIdentifier("undoBrush")
            }
            if brush.target == .floor {
                HStack(spacing:3) {
                    ForEach(SurfaceBrush.Style.allCases,id:\.self) { style in
                        let chosen = style == brush.style
                        Button { builder.brush.style = style } label: {
                            VStack(spacing:4) {
                                Image(systemName:style.icon).font(.body)
                                Text(style.rawValue).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                            }.frame(maxWidth:.infinity,minHeight:49)
                                .foregroundStyle(chosen ? .white : ocean)
                                .background(chosen ? ocean : .clear,in:.rect(cornerRadius:13))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(style.rawValue)
                            .accessibilityAddTraits(chosen ? .isSelected : [])
                    }
                }
                if brush.style == .clean || brush.style == .reef {
                    Text(brush.style == .clean ? "Brush repeatedly to clear the floor." : "Brush repeatedly to bring back the reef.")
                        .font(.footnote).frame(minHeight:40)
                } else {
                    palette
                }
            } else {
                Picker("Glass brush",selection:$builder.brush.glassStyle) {
                    Text("Scrub").tag(SurfaceBrush.GlassStyle.scrub)
                    Text("Algae").tag(SurfaceBrush.GlassStyle.algae)
                    if brush.target != .ceiling {
                        Text("Plants").tag(SurfaceBrush.GlassStyle.plants)
                    }
                }.pickerStyle(.segmented)
                if brush.planting {
                    HStack(spacing:3) {
                        ForEach(WallSpecies.allCases,id:\.self) { species in
                            plantButton(species)
                        }
                        plantButton(nil)
                    }
                    if brush.species == nil {
                        Text("Tap a marked square to remove its plant.")
                            .font(.caption).multilineTextAlignment(.center).frame(minHeight:32)
                    } else {
                        plantGrowth
                    }
                } else {
                    Text(brush.addAlgae ? "Paint in layers. Four passes cover clear glass." : "Rub back and forth to clear the glass.")
                        .font(.footnote).multilineTextAlignment(.center).frame(minHeight:36)
                }
            }
        }
    }

    private var plantGrowth: some View {
        let limit = Double(WallPlant.maturityHours)
        let hours = Binding<Double>(
            get: { Double(builder.brush.plantAge) },
            set: { newValue in
                let age = Int(newValue.rounded())
                builder.brush.plantAge = age
                guard let root = brush.activeRoot, let species = brush.species,
                      var care = draft.care, care.plants[root]?.species == species,
                      care.plant(species,on:root,ageHours:age) else { return }
                // Coalesce every tick in this gesture into one undo step.
                if editedRoot != root {
                    builder.history.append((draft,builder.selection))
                    editedRoot = root
                }
                draft.care = care
            })
        let percent = "\(Int((hours.wrappedValue*100/limit).rounded()))%"
        return HStack(spacing:9) {
            Text("Growth")
            Slider(value:hours,in:0...limit,step:1) { editing in
                if !editing { editedRoot = nil }
            }
            .tint(ocean)
            .accessibilityLabel("Plant growth").accessibilityValue(percent)
            .accessibilityIdentifier("plantGrowth")
            .accessibilityHint(brush.activeRoot == nil ? "Sets starting growth for new plants." : "Adjusts the highlighted plant and new plants.")
            .onDisappear { editedRoot = nil }
            Text(percent).monospacedDigit().frame(minWidth:41,alignment:.trailing)
        }
        .font(.footnote.bold()).padding(.horizontal,6)
    }

    private func plantButton(_ species: WallSpecies?) -> some View {
        let chosen = brush.species == species
        let title = species?.rawValue ?? "Remove"
        return Button { builder.brush.species = species } label: {
            VStack(spacing:2) {
                if let species {
                    WallPlantBadge(species:species).frame(width:42,height:28)
                } else {
                    Image(systemName:"eraser.fill").frame(height:28)
                }
                Text(title).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.72)
            }
            .frame(maxWidth:.infinity,minHeight:51)
            .foregroundStyle(chosen ? .white : ocean)
            .background(chosen ? ocean : .clear,in:.rect(cornerRadius:13))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var grassMenu: some View {
        Menu {
            Section("Grass length") {
                ForEach(GrassLength.allCases,id:\.self) { length in
                    Button {
                        builder.brush.grassLength = length
                    } label: {
                        let title = length == .grow ? "Grow over 24 hours" : length.rawValue
                        if brush.grassLength == length {
                            Label(title,systemImage:"checkmark")
                        } else {
                            Text(title)
                        }
                    }.accessibilityIdentifier("grassLength-"+length.rawValue)
                }
            }
        } label: {
            HStack(spacing:4) {
                Text(brush.grassLength.rawValue).lineLimit(1).minimumScaleFactor(0.7)
                Image(systemName:"chevron.down").font(.caption2.bold())
            }
            .font(.caption.bold()).foregroundStyle(ocean)
            .frame(width:76,height:40).background(ocean.opacity(0.1),in:Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Grass length").accessibilityValue(brush.grassLength.rawValue)
        .accessibilityIdentifier("grassLength")
    }

    private var palette: some View {
        let swatches = [(0x84bf53,"Fern"), (0x60bd87,"Mint"), (0x3d9692,"Lagoon"),
                        (0xe0b790,"Sand"), (0xe78d81,"Coral"), (0x9c94d4,"Lilac")]
        let diameter: CGFloat = brush.style == .grass ? 23 : 27
        return HStack(spacing:2) {
            if brush.style == .grass { grassMenu }
            ForEach(swatches,id:\.0) { ink,name in
                Button { builder.brush.color = ink } label: {
                    Circle().fill(Color(rgb:ink)).frame(width:diameter,height:diameter)
                        .overlay { if ink == brush.color { Circle().stroke(ocean,lineWidth:2).padding(-3) } }
                        .frame(maxWidth:.infinity,minHeight:40).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(name)
                    .accessibilityAddTraits(ink == brush.color ? .isSelected : [])
            }
            ColorPicker("Custom color",selection:Binding(get:{ Color(rgb:brush.color) },set:{ value in
                let c = value.resolve(in:EnvironmentValues())
                func byte(_ v: Float) -> Int { Int((min(1,max(0,v))*255).rounded()) }
                builder.brush.color = byte(c.red)*65536 + byte(c.green)*256 + byte(c.blue)
            }),supportsOpacity:false).labelsHidden().frame(maxWidth:.infinity,minHeight:40)
                .overlay {
                    if !swatches.contains(where:{ $0.0 == brush.color }) {
                        Circle().stroke(ocean,lineWidth:2).frame(width:34,height:34).allowsHitTesting(false)
                    }
                }
        }
    }
}
