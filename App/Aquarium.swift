import SwiftUI

@main
struct AquariumApp: App {
    var body: some Scene {
        WindowGroup { AquariumHome() }
    }
}

private enum Panel: String, Identifiable {
    case widget, guide, wardrobe
    var id: String { rawValue }
}

struct AquariumHome: View {
    @StateObject private var model = AquariumStore()
    @State private var decorating = false
    @State private var panel: Panel?
    @State private var selected: Decoration = .seaweed
    @State private var draft = Tank()
    @State private var builder = Builder()
    @State private var viewport = TankViewport()

    var body: some View {
        VStack(spacing:6) {
            header.padding(.horizontal,20)
            OceanView(model:model,decorating:decorating,draft:$draft,selected:$selected,viewport:$viewport,builder:$builder)
                .overlay(alignment:.top) {
                    if !decorating, let index=model.question { choice(index).padding(.horizontal,20) }
                }
            if decorating {
                placementTools
            } else {
                HStack(spacing:16) {
                    ZoomControls(viewport:$viewport)
                    Button("Decorate",systemImage:"square.grid.2x2.fill") {
                        draft=model.tank
                        if draft.positions[selected] == nil { selected = .seaweed }
                        builder = Builder()
                        if model.question != nil { model.answer(nil) }
                        decorating=true
                    }
                    .buttonStyle(.glassProminent).tint(Color(rgb:0x115368)).foregroundStyle(.white)
                    .controlSize(.large).accessibilityIdentifier("decorate")
                }.padding(.horizontal,24).padding(.bottom,6)
            }
        }
        .padding(.top,6)
        .fontDesign(.rounded)
        .foregroundStyle(Color(rgb:0x12394b))
        .background { Studio().ignoresSafeArea() }
        .environment(\.colorScheme,.light)
        .onOpenURL { url in
            if url.host == "tank" { panel=nil; decorating=false }
        }
        .sheet(item:$panel) { item in
            switch item {
            case .widget: CameraEditor(model:model,settings:model.tank)
            case .guide: Guide(name:model.tank.residents[0].name)
            case .wardrobe: DressingRoom(model:model)
            }
        }
        .alert("Couldn’t save the aquarium",isPresented:$model.saveError) {
            Button("OK",role:.cancel) {}
        } message: { Text("Your changes are still visible here. Try again before closing the app.") }
    }

    private var header: some View {
        HStack {
            if decorating {
                Button("Cancel",systemImage:"xmark") { decorating=false; viewport = TankViewport() }
                    .accessibilityIdentifier("cancelDecorating")
                Spacer()
                Text("Decorate").font(.title2.bold())
                Spacer()
                Button("Done",systemImage:"checkmark") {
                    if builder.active && builder.hasPreview { builder.attach(to:&draft) }
                    model.arrange(draft)
                    decorating=false
                }.buttonStyle(.glassProminent).tint(Color(rgb:0x115368)).foregroundStyle(.white)
                    .accessibilityIdentifier("doneDecorating")
            } else {
                Text("Aquarium").font(.system(size:32,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                Button {
                    panel = .wardrobe
                } label: {
                    Image(uiImage:SpriteCache.image(model.tank.residents[0].look)).resizable().interpolation(.none)
                        .frame(width:48,height:48)
                }
                .buttonStyle(.plain).background(.white.opacity(0.65),in:Circle())
                .overlay { Circle().stroke(.white,lineWidth:1) }
                .accessibilityLabel("Dressing room").accessibilityIdentifier("wardrobe")
                .accessibilityValue(model.tank.residents[0].look.description)
                Button("Front glass",systemImage:model.tank.showsFrontGlass ? "cube.fill" : "cube.transparent") {
                    model.toggleGlass()
                }
                .accessibilityIdentifier("frontGlass")
                .accessibilityValue(model.tank.showsFrontGlass ? "On" : "Off")
                .accessibilityHint("Switch between the glass enclosure and the open interior")
                Button("Help",systemImage:"questionmark") { panel = .guide }
                Button("Widget cameras",systemImage:"rectangle.3.group") { panel = .widget }
                    .accessibilityIdentifier("widgetPreview")
            }
        }
        .labelStyle(.iconOnly).controlSize(.large).buttonStyle(.glass)
    }

    private var placementTools: some View {
        VStack(spacing:10) {
            Picker("Design",selection:$builder.active) {
                Text("Objects").tag(false)
                Text("Expand").tag(true)
            }.pickerStyle(.segmented)
                .onChange(of:builder.active) { _, _ in viewport = TankViewport(); builder.cancelPreview() }
            if builder.active {
                ExpansionTools(builder:$builder,draft:$draft,viewport:$viewport)
            } else { objects }
        }.padding(14).glassEffect(.regular,in:.rect(cornerRadius:28))
            .padding(.horizontal,16).padding(.bottom,4)
    }

    @State private var catalog = false

    // Center small silhouettes in their buttons independently of world scale.
    private func objectIcon(_ kind: Decoration, side: CGFloat) -> some View {
        let bounds = kind.accessoryBounds ?? CGRect(x:0,y:0,width:64,height:64)
        let zoom = max(1,min(2.5,44/max(bounds.width,bounds.height)))
        return TankProp(kind:kind,phase:0,active:false)
            .frame(width:side,height:side)
            .offset(x:(32-bounds.midX)*side/64,y:(32-bounds.midY)*side/64)
            .scaleEffect(zoom)
            .clipped()
    }

    @ViewBuilder private var objects: some View {
        let room = draft.plan.sections[draft.plan.home(selected)] ?? .starter
        let oversize = max(selected.footprint.u,selected.footprint.v) > Double(room.side)*Room.pixelsPerStep
        Text(oversize ? "This piece extends past the floor. Tap a larger room to move it." :
             draft.plan.sections.count > 1 ? "Tap a grid to move the selected object there." :
             viewport.zoom > 1 ? "Drag to place. Pan with two fingers." : "Drag across the grid or tap a spot to move.")
            .font(.footnote.weight(.medium))
        HStack(spacing:6) {
            Button {
                catalog = true
            } label: {
                VStack(spacing:4) {
                    Image(systemName:"plus").font(.title2.bold()).frame(height:32)
                    Text("Add").font(.caption.bold())
                }
                .foregroundStyle(.white).frame(width:54,height:66)
                .background(Color(rgb:0x086376),in:.rect(cornerRadius:16))
            }.accessibilityIdentifier("objectCatalog")
            ScrollViewReader { proxy in
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:5) {
                        ForEach(draft.placed) { kind in
                            Button { selected=kind } label: {
                                VStack(spacing:2) {
                                    objectIcon(kind,side:38)
                                    Text(kind.title).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                                }
                                .frame(width:82,height:64)
                                .background(selected == kind ? Color(rgb:0xc5f6ed) : .clear,in:.rect(cornerRadius:16))
                                .overlay { if selected == kind { RoundedRectangle(cornerRadius:16).stroke(.teal,lineWidth:1.6) } }
                            }
                            .accessibilityIdentifier("select-"+kind.rawValue)
                            .accessibilityAddTraits(kind == selected ? .isSelected : [])
                            .id(kind)
                        }
                    }.padding(2)
                }
                .onChange(of:selected,initial:true) { _, item in proxy.scrollTo(item,anchor:.center) }
            }
        }.buttonStyle(.plain)
        HStack(spacing:9) {
            Image(systemName:"arrow.up.and.down")
            Text("Height").font(.subheadline.weight(.medium))
            Slider(value:Binding(get:{draft.point(selected).height},set:{ h in
                draft.positions[selected]?.height=h
            }),in:0...0.76).tint(.teal).accessibilityLabel("Height")
            Button("Floor") { draft.positions[selected]?.height=0 }
                .font(.footnote.bold()).buttonStyle(.bordered)
            Button("Turn",systemImage:"arrow.triangle.2.circlepath") {
                draft.turn(selected)
            }.labelStyle(.iconOnly).buttonStyle(.bordered).accessibilityIdentifier("turnObject")
            if !Decoration.starters.contains(selected) {
                Button("Put away",systemImage:"shippingbox") {
                    draft.putAway(selected)
                    builder.history.removeAll()
                    selected = .seaweed
                }.labelStyle(.iconOnly).buttonStyle(.bordered).accessibilityIdentifier("putAway")
            }
        }
        .sheet(isPresented:$catalog) {
            NavigationStack {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:106),spacing:10)],spacing:10) {
                        ForEach(Decoration.allCases.filter { !Decoration.starters.contains($0) }) { kind in
                            let placed = draft.positions[kind] != nil
                            Button {
                                if !placed {
                                    draft.addObject(kind,in:draft.plan.home(selected))
                                    builder.history.removeAll()
                                }
                                selected=kind
                                catalog=false
                            } label: {
                                VStack(spacing:5) {
                                    objectIcon(kind,side:68)
                                    Text(kind.title).font(.footnote.bold()).lineLimit(1).minimumScaleFactor(0.8)
                                    Text(kind.activity).font(.caption2).foregroundStyle(.secondary)
                                }.padding(.vertical,12).frame(maxWidth:.infinity)
                                .background(placed ? Color(rgb:0xd4f6f0) : .white,in:.rect(cornerRadius:18))
                                .overlay(alignment:.topTrailing) {
                                    if placed { Image(systemName:"checkmark.circle.fill").foregroundStyle(.teal).padding(6) }
                                }
                            }.buttonStyle(.plain)
                                .accessibilityIdentifier("addObject-"+kind.rawValue)
                                .accessibilityHint(placed ? "Select in tank" : "Place in tank")
                        }
                    }.padding(14)
                }
                .background { Studio().ignoresSafeArea() }
                .navigationTitle("Object collection").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Close") { catalog=false } } }
            }.fontDesign(.rounded).foregroundStyle(Color(rgb:0x103d51)).environment(\.colorScheme,.light)
        }
    }
    private func choice(_ index: Int) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("What should \(model.tank.residents[index].name) try?")
                    .font(.headline)
                Spacer()
                Button("Dismiss", systemImage: "xmark") { model.answer(nil) }
                    .labelStyle(.iconOnly)
            }
            HStack {
                Button("Chase bubbles") { model.answer(.fountain) }
                Button("Rest on the rock") { model.answer(.rock) }
            }.buttonStyle(.bordered).font(.subheadline).tint(.primary)
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .task(id: index) {
            do { try await Task.sleep(for: .seconds(12)) } catch { return }
            if model.question == index { model.answer(nil) }
        }
    }
}

private struct ZoomControls: View {
    @Binding var viewport: TankViewport

    var body: some View {
        HStack(spacing: 0) {
            Button {
                viewport.resize(to: viewport.zoom - 0.25)
            } label: {
                Image(systemName: "minus").frame(width: 44, height: 44)
            }
            .disabled(viewport.zoom <= TankViewport.range.lowerBound)
            .accessibilityLabel("Zoom out").accessibilityIdentifier("zoomOut")
            Button {
                viewport = TankViewport()
            } label: {
                Text(viewport.zoom, format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.bold()).monospacedDigit()
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Fit aquarium")
            .accessibilityValue("\(Int((viewport.zoom * 100).rounded()))%")
            .accessibilityIdentifier("fitTank")
            Button {
                viewport.resize(to: viewport.zoom + 0.25)
            } label: {
                Image(systemName: "plus").frame(width: 44, height: 44)
            }
            .disabled(viewport.zoom >= TankViewport.range.upperBound)
            .accessibilityLabel("Zoom in").accessibilityIdentifier("zoomIn")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6).frame(height: 52).glassEffect()
    }
}

private struct CameraEditor: View {
    @ObservedObject var model: AquariumStore
    @State var settings: Tank
    @State private var index=0
    private enum PreviewSize: String, CaseIterable {
        case small = "Small", medium = "Medium", large = "Large"
    }
    @State private var family = PreviewSize.medium
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing:8) {
                Picker("Saved camera",selection:$index) {
                    Text("Camera 1").tag(0)
                    Text("Camera 2").tag(1)
                }.pickerStyle(.segmented).padding(.horizontal,20)
                WidgetScene(tank:settings,compact:family == .small,large:family == .large,index:index,showEvent:false)
                    .aspectRatio(family == .medium ? 338.0/158 : family == .large ? 338.0/354 : 1,contentMode:.fit)
                    .clipShape(.rect(cornerRadius:26))
                    .frame(maxWidth:family == .small ? 158:338,maxHeight:family == .large ? 354:158)
                    .shadow(color:.black.opacity(0.1),radius:6,y:4)
                    .padding(.vertical,6)
                Picker("Preview size",selection:$family) {
                    ForEach(PreviewSize.allCases,id:\.self) { size in Text(size.rawValue).tag(size) }
                }.pickerStyle(.segmented).frame(maxWidth:306)
                Form {
                    Section {
                        Picker("View",selection:$settings.cameras[index].miniature) {
                            Text("Through glass").tag(false)
                            Text("Whole tank").tag(true)
                        }.pickerStyle(.segmented)
                        if !settings.cameras[index].miniature {
                            if settings.plan.rooms.count > 1 {
                                Picker("Window",selection:$settings.cameras[index].room) {
                                    Text("Follow \(settings.residents[0].name)").tag(nil as Site?)
                                    ForEach(settings.plan.rooms,id:\.self) { site in
                                        let label = "Room " + String((settings.plan.rooms.firstIndex(of:site) ?? 0)+1)
                                        let level = settings.plan.sections[site]?.level ?? 0
                                        Text(site == .main ? "Main tank" : level == 0 ? label : "\(label) · Level \(level)").tag(Optional(site))
                                    }
                                }
                            }
                            control("Angle",$settings.cameras[index].angle,-0.54...0.54)
                            control("Zoom",$settings.cameras[index].zoom,1...2.5)
                            control("Pan",$settings.cameras[index].focus.x,-0.58...0.58)
                            control("Height",$settings.cameras[index].focus.height,0.12...0.84)
                        }
                        Toggle("Show recent moments",isOn:$settings.cameras[index].highlights)
                        Button("Reset camera") { settings.cameras[index]=Tank().cameras[index] }
                    } footer: {
                        Text("Recent moments briefly show a close-up after you send \(settings.residents[0].name) to a decoration. The preview shows your usual view. Tap the arrow on the Home Screen widget to load the latest save. iOS schedules automatic updates.")
                    }
                    Section("Add Aquarium") {
                        Text("Hold the Home Screen, then choose Edit → Add Widget → Aquarium. To choose a saved view, hold the widget and tap Edit Widget. You can add both cameras.")
                    }
                }.tint(.teal)
            }
            .background(Color(uiColor:.systemGroupedBackground))
            .navigationTitle("Home Screen").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Cancel",systemImage:"xmark") { dismiss() }
                }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Save",systemImage:"checkmark") { model.saveCameras(settings.cameras); dismiss() }
                }
            }
        }
    }
    private func control(_ name: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(name).frame(width:60,alignment:.leading)
            Slider(value:value,in:range).accessibilityLabel(name)
        }
    }
}

private struct Guide: View {
    let name: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Play") {
                    Text("Tap the portrait above the aquarium to change your name, appearance and colors.")
                    Text("Tap the cube to see the whole glass enclosure. Tap again to open the front and top.")
                    Text("Tap \(name) to say hello. In a single tank at 100% or below, hold a finger against the glass to lead a swim. In a larger aquarium, tap a room or object to suggest a visit.")
                    ForEach(Decoration.starters) { kind in
                        HStack(spacing:16) {
                            TankProp(kind:kind,phase:0,active:false).frame(width:54,height:54)
                            Text(kind == .seaweed ? "Tap the leaves to play hide and seek." :
                                    kind == .rock ? "Tap for a nap or to wake \(name)." : "Send \(name) chasing bubbles.")
                        }
                    }
                }
                Section("Arrange the tank") {
                    Text("Pinch or use − and + to zoom. Drag to pan when zoomed in. Tap the percentage to fit the tank.")
                    Text("Choose Add to place a new object. Select it and tap the box to put it away. Each design can be placed once.")
                    Text("In Decorate, select an object, drag it across the grid and change its height. Pan with two fingers. Drag near a wall to snap the base into place. Tap the two arrows to turn an object. Select covered objects from the tray. Tap the checkmark to save.")
                }
                Section("Expand") {
                    Text("In Expand, tap a room’s grid, then + on any open edge. Change Size and slide the preview along the edge. Tap Add. Repeat with small squares for hallways.")
                    Text("Choose Above or Below to stack a room. Change Size, then tap Add. Pip can swim anywhere the rooms overlap. Tap a dashed outline to build from that level.")
                    Text("In Objects, select a decoration and tap another room’s grid to move it there. Removing a room returns its decorations to the main tank. Remove outer sections first to keep a connected path.")
                }
                Section("Widget cameras") {
                    Text("Tap the top right button to frame two views of the same aquarium.")
                }
            }
            .navigationTitle("Your aquarium")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
