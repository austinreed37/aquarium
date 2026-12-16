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
    @StateObject private var cloud = CloudSync()
    @Environment(\.scenePhase) private var phase
    @State private var social = false
    @State private var decorating = false
    @State private var panel: Panel?
    @State private var selected: Decoration = .seaweed
    @State private var draft = Tank()
    @State private var builder = Builder()
    @State private var viewport = TankViewport()
    // The slider can still read its binding while the overlay dismisses.
    @State private var glassDraft = GlassOpacity()
    @State private var tuningGlass = false

    var body: some View {
        Group {
            if model.recoveryRequired {
                HomeRecovery(model:model)
            } else if social {
                MultiplayerPanel(home:model,cloud:cloud) { social = false }
            } else {
                home.id(model.homeID)
            }
        }
        .onChange(of:model.homeID) { viewport = TankViewport() }
        .task(id:phase) {
            guard phase == .active else { return }
            await cloud.sync(model)
            while !Task.isCancelled {
                do { try await Task.sleep(for:.seconds(20)) } catch { return }
                if cloud.pending(model), !cloud.needsRestore { await cloud.sync(model) }
            }
        }
        .task(id:model.saveID) {
            guard phase == .active, cloud.signedIn, !cloud.needsRestore else { return }
            do { try await Task.sleep(for:.seconds(2)) } catch { return }
            if cloud.pending(model) { await cloud.sync(model) }
        }
    }

    private var home: some View {
        GeometryReader { page in
            let safe = page.safeAreaInsets
            let bounds = page.frame(in:.global)
            let screen = CGRect(x:bounds.minX-safe.leading,y:bounds.minY-safe.top,
                                width:bounds.width+safe.leading+safe.trailing,
                                height:bounds.height+safe.top+safe.bottom)
            VStack(spacing:6) {
                header.padding(.horizontal,16).zIndex(1)
                OceanView(model:model,decorating:decorating,draft:$draft,selected:$selected,
                          viewport:$viewport,builder:$builder,screen:screen,glassPreview:tuningGlass ? glassDraft : nil)
                    .overlay(alignment:.top) {
                        if !decorating, let index=model.question { choice(index).padding(.horizontal,20) }
                    }
                    .overlay(alignment:.bottom) {
                        // Keep the same camera frame while tuning the glass.
                        if tuningGlass {
                            GlassControls(settings:$glassDraft).padding(.horizontal,16)
                        }
                    }
                if decorating {
                    placementTools
                } else {
                    HStack(spacing:8) {
                        ZoomControls(viewport:$viewport)
                        if !tuningGlass {
                            Button("Friends and backups",systemImage:"person.2.fill") { social = true }
                                .labelStyle(.iconOnly).controlSize(.large).buttonStyle(.glass)
                                .accessibilityIdentifier("friends")
                        }
                        Group {
                            if tuningGlass {
                                Button("Reset",systemImage:"arrow.counterclockwise") { glassDraft = GlassOpacity() }
                                    .accessibilityLabel("Reset all glass opacity").accessibilityIdentifier("resetGlass")
                            } else {
                                Button("Decorate",systemImage:"square.grid.2x2.fill") { edit(.objects) }
                                    .accessibilityIdentifier("decorate")
                            }
                        }.buttonStyle(.glass).controlSize(.large)
                    }.padding(.horizontal,14).padding(.bottom,6)
                }
            }.padding(.top,6)
        }
        .fontDesign(.rounded)
        .foregroundStyle(Color(rgb:0x383856))
        .background { Studio().ignoresSafeArea() }
        .environment(\.colorScheme,.light)
        .onOpenURL { url in
            if url.host == "tank" { panel=nil; decorating=false; tuningGlass=false }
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

    private func edit(_ tool: Builder.Tool) {
        draft = model.tank
        if draft.positions[selected] == nil { selected = .seaweed }
        builder = Builder()
        builder.tool = tool
        if model.question != nil { model.answer(nil) }
        decorating = true
    }

    private var header: some View {
        HStack {
            if tuningGlass {
                Button("Cancel",systemImage:"xmark") { tuningGlass = false }
                    .accessibilityIdentifier("cancelGlass")
                Spacer()
                Text("Glass opacity").font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    .padding(.horizontal,16).frame(height:48).glassEffect()
                Spacer()
                Button("Done",systemImage:"checkmark") {
                    model.saveGlass(glassDraft)
                    tuningGlass = false
                }.buttonStyle(.glassProminent).tint(Color(rgb:0x3e4768)).foregroundStyle(.white)
                    .accessibilityIdentifier("doneGlass")
            } else if decorating {
                Button("Cancel",systemImage:"xmark") { decorating=false }
                    .accessibilityIdentifier("cancelDecorating")
                Spacer()
                ZoomControls(viewport:$viewport)
                    .frame(maxWidth:194)
                Spacer()
                Button("Done",systemImage:"checkmark") {
                    if builder.active && builder.hasPreview { builder.attach(to:&draft) }
                    model.arrange(draft)
                    decorating=false
                }.buttonStyle(.glassProminent).tint(Color(rgb:0x3e4768)).foregroundStyle(.white)
                    .accessibilityIdentifier("doneDecorating")
            } else {
                Button {
                    glassDraft = model.tank.glass
                    tuningGlass = true
                } label: {
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:5) {
                            Text("Glass")
                            Image(systemName:"slider.horizontal.3")
                        }.fixedSize().padding(.horizontal,10)
                        Image(systemName:"slider.horizontal.3").frame(width:44)
                    }.font(.system(size:17,weight:.bold,design:.rounded)).frame(height:48)
                }
                .buttonStyle(.plain).glassEffect(.regular.interactive())
                .accessibilityLabel("Aquarium glass opacity").accessibilityIdentifier("glassSettings")
                Spacer()
                Button {
                    panel = .wardrobe
                } label: {
                    Image(uiImage:SpriteCache.image(model.tank.residents[0].look)).resizable().interpolation(.none)
                        .frame(width:48,height:48)
                }
                .buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                .accessibilityLabel("Dressing room").accessibilityIdentifier("wardrobe")
                .accessibilityValue(model.tank.residents[0].look.description)
                Button("Brush",systemImage:"paintbrush.fill") { edit(.brush) }
                    .accessibilityIdentifier("brush")
                    .accessibilityHint("Paint the floor, place wall plants or scrub algae off the glass")
                Button("Help",systemImage:"questionmark") { panel = .guide }
                Button("Widget cameras",systemImage:"rectangle.3.group") { panel = .widget }
                    .accessibilityIdentifier("widgetPreview")
            }
        }
        .labelStyle(.iconOnly).controlSize(.large).buttonStyle(.glass)
    }

    private var placementTools: some View {
        VStack(spacing:10) {
            Picker("Design",selection:$builder.tool) {
                Text("Objects").tag(Builder.Tool.objects)
                Text("Floors").tag(Builder.Tool.floors)
                Text("Brush").tag(Builder.Tool.brush)
                Text("Expand").tag(Builder.Tool.expand)
            }.pickerStyle(.segmented).padding(6).glassEffect()
                .onChange(of:builder.tool) { _, _ in builder.cancelPreview() }
            // Give every tool the same drawing area. A taller hint or a row
            // of color swatches must not change the fitted scale of the tank.
            ScrollView(.vertical) {
                VStack(spacing:10) {
                    switch builder.tool {
                    case .expand: ExpansionTools(builder:$builder,draft:$draft)
                    case .floors: FloorTools(builder:$builder,draft:$draft)
                    case .brush: BrushTools(builder:$builder,draft:$draft)
                    case .objects: objects
                    }
                }
                .frame(minHeight:158)
            }
            .frame(height:158)
            .scrollBounceBehavior(.basedOnSize,axes:.vertical)
            .padding(.horizontal,12).padding(.vertical,5)
            .glassEffect(.regular,in:.rect(cornerRadius:30))
        }.padding(.horizontal,14).padding(.bottom,4)
    }

    @State private var catalog = false
    @State private var contentsHost: Decoration?

    private var layerMenu: some View {
        let layer = draft.layer(selected)
        let title = layer == .front ? "Front" : layer == .back ? "Back" : "Layer"
        return Menu {
            Button("Bring to Front", systemImage:"square.3.layers.3d.top.filled") {
                changeLayer(.front)
            }
            Button("Send to Back", systemImage:"square.3.layers.3d.bottom.filled") {
                changeLayer(.back)
            }
            Button("Automatic", systemImage:layer == .automatic ? "checkmark" : "arrow.counterclockwise") {
                changeLayer(.automatic)
            }
        } label: {
            Label(title,systemImage:"square.3.layers.3d")
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("objectLayer")
        .accessibilityLabel("Layer")
        .accessibilityValue(layer == .automatic ? "Automatic" : title)
    }

    private func changeLayer(_ layer: ObjectLayer) {
        draft.setLayer(layer,for:selected)
        builder.history.removeAll()
    }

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
        let fullDrawer = !draft.drawerContents(of:selected).isEmpty
        Text(oversize ? "This piece extends past the floor. Tap a larger room to move it." :
             fullDrawer ? "Empty the drawer in Contents before putting this away." :
             selected.surfaceHeight != nil ? "Open Contents to arrange \(selected.title)." :
             draft.attachments?[selected] != nil ? "Drag to the floor or tap a clear spot to move off the top." :
             "Tap a floor or drag an object to place it.")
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
                .background(Color(rgb:0x326d6b),in:.rect(cornerRadius:16))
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
                                .background(selected == kind ? Color(rgb:0xc7f1da) : .clear,in:.rect(cornerRadius:16))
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
        HStack(spacing:6) {
            if selected.surfaceHeight != nil {
                Button("Contents",systemImage:"tray.2") { contentsHost = selected }
                    .buttonStyle(.bordered).lineLimit(1).minimumScaleFactor(0.75)
                    .accessibilityIdentifier("objectContents")
            } else {
                Text(selected.title).font(.headline).lineLimit(2).minimumScaleFactor(0.75)
            }
            Spacer(minLength:0)
            layerMenu
            Button("Turn",systemImage:"arrow.triangle.2.circlepath") {
                draft.turn(selected)
                builder.history.removeAll()
            }.labelStyle(.iconOnly).buttonStyle(.bordered).accessibilityIdentifier("turnObject")
            if !Decoration.starters.contains(selected) {
                Button("Put away",systemImage:"shippingbox") {
                    draft.putAway(selected)
                    builder.history.removeAll()
                    selected = .seaweed
                }.labelStyle(.iconOnly).buttonStyle(.bordered).accessibilityIdentifier("putAway")
                    .disabled(fullDrawer)
                    .accessibilityHint(fullDrawer ? "Empty the drawer first" : "Return to the collection")
            }
        }
        .sheet(item:$contentsHost) { host in
            FurnitureContents(host:host,tank:$draft,builder:$builder)
        }
        .sheet(isPresented:$catalog) {
            NavigationStack {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:106),spacing:10)],spacing:10) {
                        ForEach(Decoration.allCases.filter { !Decoration.starters.contains($0) }) { kind in
                            let placed = draft.positions[kind] != nil
                            let location = itemLocation(kind)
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
                                    Text(location ?? kind.activity).font(.caption2).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                }.padding(.vertical,12).frame(maxWidth:.infinity)
                                .background(placed ? Color(rgb:0xc7f1da) : .white,in:.rect(cornerRadius:18))
                                .overlay(alignment:.topTrailing) {
                                    if placed { Image(systemName:"checkmark.circle.fill").foregroundStyle(.teal).padding(6) }
                                }
                            }.buttonStyle(.plain)
                                .disabled(!placed && location != nil)
                                .accessibilityIdentifier("addObject-"+kind.rawValue)
                                .accessibilityValue(location ?? "")
                                .accessibilityHint(placed ? "Select in tank" : location == nil ? "Place in tank" : "Take out in Contents")
                        }
                    }.padding(14)
                }
                .background { Studio().ignoresSafeArea() }
                .navigationTitle("Object collection").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Close") { catalog=false } } }
            }.fontDesign(.rounded).foregroundStyle(Color(rgb:0x383856)).environment(\.colorScheme,.light)
        }
    }

    private func itemLocation(_ item: Decoration) -> String? {
        guard let link = draft.attachments?[item] else { return nil }
        return link.slot == Attachment.drawer ? "In \(link.host.title) drawer" : "On \(link.host.title)"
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

/// The sheet edits the same draft as the room. Closing it keeps edits in
/// the draft, while Cancel in Decorate restores every original location.
private struct FurnitureContents: View {
    let host: Decoration
    @Binding var tank: Tank
    @Binding var builder: Builder
    @Environment(\.dismiss) private var dismiss
    @State private var picking: Int?

    var body: some View {
        NavigationStack {
            List {
                Section("On top") {
                    ForEach(0..<2, id:\.self) { slot in
                        let item = tank.displayed(on:host).first { tank.attachments?[$0]?.slot == slot }
                        HStack {
                            Button {
                                picking = slot
                            } label: {
                                HStack {
                                    Text("Spot \(slot+1)")
                                    Spacer()
                                    Text(item?.title ?? "Add item")
                                    if item == nil { Image(systemName:"plus.circle") }
                                }.contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .disabled(item != nil)
                            .accessibilityLabel("Spot \(slot+1)")
                            .accessibilityValue(item?.title ?? "Empty")
                            .accessibilityIdentifier("displaySlot-\(slot)")
                            if let item { returnButton(item) }
                        }
                    }
                }
                if host.hasDrawer {
                    Section {
                        Button("Store an item",systemImage:"plus.circle") { picking = Attachment.drawer }
                            .accessibilityIdentifier("storeInDrawer")
                        ForEach(tank.drawerContents(of:host)) { item in
                            HStack {
                                Text(item.title)
                                Spacer()
                                returnButton(item)
                            }
                        }
                    } header: {
                        Text("Drawer")
                    } footer: {
                        Text("Items in the drawer stay out of sight. Empty it before putting the furniture away.")
                    }
                }
            }
            .navigationTitle(host.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("closeContents")
                }
            }
            .navigationDestination(item:$picking) { slot in choices(slot) }
        }
        .fontDesign(.rounded)
    }

    private func returnButton(_ item: Decoration) -> some View {
        Button("Take out",systemImage:"shippingbox") {
            tank.putAway(item)
            builder.history.removeAll()
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Return \(item.title) to collection")
        .accessibilityIdentifier("return-"+item.rawValue)
    }

    private func choices(_ slot: Int) -> some View {
        let items = Decoration.allCases.filter {
            tank.attachments?[$0]?.slot != Attachment.drawer && tank.canAttach($0,to:host,slot:slot)
        }
        return List(items) { item in
            Button {
                if tank.attach(item,to:host,slot:slot) {
                    builder.history.removeAll()
                    picking = nil
                }
            } label: {
                HStack {
                    TankProp(kind:item,phase:0,active:false).frame(width:48,height:48)
                    VStack(alignment:.leading) {
                        Text(item.title).font(.headline)
                        if let link = tank.attachments?[item] {
                            Text("Move from \(link.host.title)").font(.caption)
                        } else {
                            Text(tank.positions[item] == nil ? "From collection" : "Move from floor").font(.caption)
                        }
                    }
                }
            }.accessibilityIdentifier("attach-"+item.rawValue)
        }
        .overlay {
            if items.isEmpty {
                ContentUnavailableView("No items available",systemImage:"tray",
                                       description:Text("Take an item out of a drawer first."))
            }
        }
        .navigationTitle(slot == Attachment.drawer ? "Store in drawer" : "Display in spot \(slot+1)")
    }
}

private struct GlassControls: View {
    private enum Surface: String, CaseIterable {
        case front = "Front", back = "Back", floor = "Floors", ceiling = "Ceiling"
    }
    @Binding var settings: GlassOpacity
    @State private var surface = Surface.front

    private var amount: Binding<Double> {
        switch surface {
        case .front: $settings.front
        case .back: $settings.back
        case .floor: $settings.floor
        case .ceiling: $settings.ceiling
        }
    }

    var body: some View {
        let percent = "\(Int((amount.wrappedValue*100).rounded()))%"
        VStack(spacing:6) {
            Picker("Glass surface",selection:$surface) {
                ForEach(Surface.allCases,id:\.self) { item in Text(item.rawValue).tag(item) }
            }.pickerStyle(.segmented)
            HStack {
                Slider(value:amount,in:0...1,step:0.01)
                    .accessibilityLabel("\(surface.rawValue) opacity")
                    .accessibilityValue(percent).accessibilityIdentifier("glassOpacity")
                Text(percent).font(.subheadline.bold()).monospacedDigit()
                    .frame(minWidth:46,alignment:.trailing).accessibilityIdentifier("glassValue")
            }.padding(.horizontal,6)
        }
        .padding(12).frame(maxWidth:420)
        .glassEffect(.regular,in:.rect(cornerRadius:28))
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
                    .lineLimit(1).minimumScaleFactor(0.7)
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
                    Text("Tap Glass to adjust the opacity of the front, back, floors and ceiling. Reset restores all four defaults. Tap the checkmark to save.")
                    Text("Algae thickens over several days until it blocks the view, even on clear glass.")
                    Text("Pinch or tap − and + to zoom. Drag with one finger to move the view, or two fingers while editing. Switching tools keeps your view. Tap the percentage to fit the tank.")
                    Text("Tap the floor to send \(name) walking. Tap another spot to change course. Tap \(name) to say hello or an object to visit it.")
                    Text("\(name) can step onto low objects and walk around tall furniture. If the way is blocked, \(name) will swim to a clear landing.")
                    ForEach(Decoration.starters) { kind in
                        HStack(spacing:16) {
                            TankProp(kind:kind,phase:0,active:false).frame(width:54,height:54)
                            Text(kind == .seaweed ? "Tap the leaves to play hide and seek." :
                                    kind == .rock ? "Tap for a nap or to wake \(name)." : "Send \(name) chasing bubbles.")
                        }
                    }
                }
                Section("Arrange the tank") {
                    Text("Choose Add to place a new object. Select it and tap the box to put it away. Each design can be placed once.")
                    Text("In Objects, drag a piece or select it in the tray and tap a floor. The base rests on that surface. Use Turn to flip it. Pan with two fingers and tap the checkmark to save.")
                    Text("Select the coffee table, nightstand, desk or bookshelf and open Contents to display two small items. Drag an item off the top to put it on the floor.")
                    Text("Use Store an item to hide it in a drawer. Choose Take out to return it to the collection. Empty the drawer before putting away the furniture.")
                    Text("When objects overlap, select a piece in the tray and open Layer. Bring it to the front or send it to the back. Choose Automatic to follow its position again.")
                }
                Section("Brush") {
                    Text("Choose Moss, Grass or Pebbles and a color. The center of the brush paints most strongly. Pass over the same spot again to thicken it. Clean gradually clears the floor. Reef brings back the original scenery.")
                    Text("Choose Front, Back or Ceiling. Each pass of Scrub clears a little more glass. Algae adds a layer instead. Four passes take a clear square to full coverage. Pan or zoom with two fingers and save with the checkmark.")
                    Text("On Front or Back, choose Plants. Set Growth before planting or tap a root with the same species and drag the slider to see it change. Tap the species button again to deselect the root. Plants keep growing while you’re away and reach full size in 24 hours from a sprout.")
                    Text("Tap a marked square with another species to replace it, or choose Remove and tap its root. Scrubbing leaves plants in place.")
                }
                Section("Build floors") {
                    Text("In Floors, choose a level and set Height. Drag between two corners to draw a rectangle or tap to fill one square. Repeat to join patches. At 0%, you can build across an opening between rooms.")
                    Text("Choose Erase and drag at the same height to cut an opening. Undo reverses the last change. The bottom of the aquarium stays in place.")
                }
                Section("Expand") {
                    Text("In Expand, tap a room’s grid, then + on any open edge. Change Size and slide the preview along the edge. Tap Add. Repeat with small squares for hallways.")
                    Text("Choose Above or Below to stack a room. Change Size, then tap Add. Pip can swim anywhere the rooms overlap. Tap a dashed outline to build from that level.")
                    Text("In Objects, select a decoration and tap another room’s floor to move it there. Removing a room returns its decorations to the main tank. Remove outer sections first to keep a connected path.")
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
