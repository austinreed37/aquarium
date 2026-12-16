import SwiftUI

private enum LookTab: String, CaseIterable {
    case character = "Character", hair = "Hair", outfit = "Outfit"
    var colorName: String {
        switch self {
        case .character: "Skin tone"
        case .hair: "Hair color"
        case .outfit: "Outfit color"
        }
    }
    var colorPath: WritableKeyPath<Appearance, Dye> {
        switch self {
        case .character: \.skin
        case .hair: \.hair
        case .outfit: \.cloth
        }
    }
}

private struct LookDraft: Equatable {
    var name: String
    var look: Appearance
}

struct DressingRoom: View {
    @ObservedObject var model: AquariumStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: LookDraft
    @State private var tab: LookTab = .character
    @State private var history: [(LookDraft, LookTab)] = []
    @State private var compare = false
    @State private var failed = false
    @FocusState private var renaming: Bool
    private let original: LookDraft
    private var shown: LookDraft { compare ? original : draft }
    private var name: String { draft.name.trimmingCharacters(in:.whitespacesAndNewlines) }
    private let ink = Color(rgb:0x383856)
    private let ocean = Color(rgb:0x326d6b)

    init(model: AquariumStore) {
        self.model = model
        let person = model.tank.residents[0]
        original = LookDraft(name:person.name,look:person.look)
        _draft = State(initialValue:original)
    }

    var body: some View {
        GeometryReader { frame in
            VStack(spacing:0) {
                HStack {
                    Button("Cancel",systemImage:"xmark") { dismiss() }
                        .labelStyle(.iconOnly).buttonStyle(.glass).controlSize(.large)
                        .accessibilityIdentifier("cancelLook")
                    Spacer()
                    Text("Dressing room").font(.title3.bold())
                    Spacer()
                    Button("Save") {
                        if model.saveLook(name:name,look:draft.look) { dismiss() }
                        else { failed = true }
                    }.buttonStyle(.glassProminent).tint(ocean).foregroundStyle(.white)
                        .controlSize(.large).disabled(compare || name.isEmpty || draft == original)
                        .accessibilityIdentifier("saveLook")
                }.padding(.horizontal,18).padding(.vertical,10)

                ScrollView {
                    VStack(spacing:14) {
                        preview.frame(height:min(365,max(215,frame.size.height-430)))
                            .padding(.horizontal,14)
                        feature
                        controls
                    }.padding(.bottom,14)
                }.scrollDismissesKeyboard(.interactively)
            }
        }
        .background(Color(rgb:0xfff4dd).ignoresSafeArea())
        .fontDesign(.rounded).foregroundStyle(ink)
        .environment(\.colorScheme,.light)
        .alert("Couldn’t save this look",isPresented:$failed) {
            Button("OK",role:.cancel) {}
        } message: { Text("Your edits are still here. Try saving again.") }
    }

    private func edit(_ change: (inout LookDraft) -> Void) {
        renaming = false
        compare = false
        var next = draft
        change(&next)
        guard next != draft else { return }
        history.append((draft,tab))
        draft = next
    }

    private var preview: some View {
        GeometryReader { frame in
            let w = frame.size.width, h = frame.size.height
            let side = min(w*0.79,h*0.88)
            ZStack {
                WindowWater(camera:Camera(focus:TankPoint(0,0.6,0.46)))
                TankProp(kind:.seaweed,phase:0.4,active:false)
                    .frame(width:w*0.265,height:w*0.265).position(x:w*0.09,y:h*0.88-w*0.11)
                TankProp(kind:.rock,phase:0,active:false)
                    .frame(width:w*0.24,height:w*0.24).position(x:w*0.94,y:h*0.91-w*0.10)
                Ellipse().fill(ink.opacity(0.2)).frame(width:side*0.45,height:side*0.065)
                    .position(x:w/2,y:h*0.55+side*0.385)
                Image(uiImage:SpriteCache.image(shown.look)).resizable().interpolation(.none)
                    .frame(width:side,height:side).position(x:w/2,y:h*0.55)
                    .accessibilityLabel(shown.look.description).accessibilityIdentifier("previewLook")
            }
            .contentShape(Rectangle()).onTapGesture { renaming = false }
            .overlay(alignment:.top) {
                HStack(spacing:6) {
                    HStack(spacing:5) {
                        TextField("Name",text:Binding(get:{ shown.name },set:{ input in
                            if history.last?.0.name == draft.name || history.last?.0.look != draft.look || history.isEmpty {
                                history.append((draft,tab))
                            }
                            draft.name = String(input.prefix(12))
                        }))
                        .focused($renaming).submitLabel(.done).autocorrectionDisabled()
                        .disabled(compare).accessibilityIdentifier("residentName")
                        .frame(width:min(w*0.34,max(40,CGFloat(shown.name.count)*10+10)))
                        Image(systemName:"pencil").onTapGesture { if !compare { renaming = true } }
                    }.font(.subheadline.bold()).padding(.horizontal,12).frame(height:40)
                        .background(.white.opacity(0.84),in:Capsule())
                    Spacer()
                    Button {
                        renaming = false
                        compare.toggle()
                    } label: {
                        Label(compare ? "Back" : "Compare",systemImage:"arrow.left.arrow.right")
                            .font(.caption.bold()).frame(height:40).padding(.horizontal,12)
                            .background(ink.opacity(0.75),in:Capsule()).foregroundStyle(.white)
                    }.disabled(draft == original).opacity(draft == original ? 0 : 1)
                        .accessibilityIdentifier("compareLook")
                }.padding(12)
            }
        }
        .clipShape(.rect(cornerRadius:26))
    }

    private var feature: some View {
        let outfit = shown.look.outfit
        return HStack(spacing:12) {
            Image(systemName:outfit == .tide ? "bubbles.and.sparkles" : outfit == .slicker ? "cloud.rain" : "photo")
                .font(.title3.weight(.semibold)).foregroundStyle(ocean)
                .frame(width:44,height:44).background(Color(rgb:0xbdebd2),in:.rect(cornerRadius:15))
            VStack(alignment:.leading,spacing:3) {
                Text(outfit == .tide ? "Bubble Ride" : outfit == .slicker ? "Rain Dance" : "Postcard").font(.headline)
                Text(outfit == .tide ? "Rides a bubble at the fountain." : outfit == .slicker ?
                     "Shakes off a shower during hide-and-seek." : "Dreams of a postcard during a rock nap.")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            Button {
                edit { $0.look = Appearance() }
            } label: {
                HStack(spacing:1) {
                    Image(uiImage:SpriteCache.image(Appearance())).resizable().interpolation(.none)
                        .frame(width:36,height:36)
                    Text("Finn").font(.subheadline.bold())
                    if draft.look == Appearance() { Image(systemName:"checkmark").font(.caption.bold()) }
                }
                .padding(.leading,2).padding(.trailing,12).frame(height:44)
                .background(Color(rgb:0xc6f1d9),in:Capsule())
            }
            .buttonStyle(.plain)
            .disabled(compare || draft.look == Appearance())
            .accessibilityLabel("Use Finn’s original look")
            .accessibilityIdentifier("useFinn")
        }.padding(.horizontal,24)
    }

    private var controls: some View {
        VStack(spacing:14) {
            Picker("Customize",selection:$tab) {
                ForEach(LookTab.allCases,id:\.self) { t in Text(t.rawValue).tag(t) }
            }.pickerStyle(.segmented).onChange(of:tab) { _,_ in compare=false; renaming=false }
            HStack(spacing:8) {
                switch tab {
                case .character:
                    ForEach(Species.allCases,id:\.self) { species in
                        tile(species.title,species.rawValue) { $0.species = species }
                    }
                case .hair:
                    ForEach(Haircut.allCases,id:\.self) { cut in
                        tile(cut.title,cut.rawValue) {
                            if $0.haircut != cut { $0.haircut = cut; $0.hair = .preset(cut.color) }
                        }
                    }
                case .outfit:
                    ForEach(Outfit.allCases,id:\.self) { suit in
                        tile(suit.title,suit.rawValue) {
                            if $0.outfit != suit { $0.outfit = suit; $0.cloth = .preset(suit.color) }
                        }
                    }
                }
            }
            HStack {
                Text(tab.colorName).font(.headline)
                Spacer()
                Text(dye.label).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
            swatches
            Button("Undo",systemImage:"arrow.uturn.backward") {
                if let (previous,section) = history.popLast() {
                    renaming=false
                    draft=previous
                    tab=section
                    compare=false
                }
            }.font(.subheadline.bold()).buttonStyle(.bordered)
                .disabled(history.isEmpty).accessibilityIdentifier("undoLook")
        }
        .padding(16).background(.white,in:.rect(cornerRadius:28)).padding(.horizontal,10)
    }

    private func tile(_ label: String, _ id: String, change: (inout Appearance) -> Void) -> some View {
        var option = draft.look
        change(&option)
        let selected = option == draft.look
        let head = tab != .outfit
        let crop = head ? CGRect(x:5,y:1,width:30,height:25) : CGRect(x:6,y:18,width:28,height:20)
        let sprite = SpriteCache.image(option)
        let thumb = sprite.cgImage?.cropping(to:crop).map { UIImage(cgImage:$0) } ?? sprite
        return Button { edit { $0.look = option } } label: {
            VStack(spacing:4) {
                Image(uiImage:thumb).resizable().interpolation(.none).scaledToFit().frame(height:68)
                Text(label).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
            }.frame(maxWidth:.infinity).padding(.vertical,9)
                .background(Color(rgb:selected ? 0xc6f1d9 : 0xfff4dd),in:.rect(cornerRadius:18))
                .overlay { if selected { RoundedRectangle(cornerRadius:18).stroke(.teal,lineWidth:2) } }
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier("look-"+id)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var dye: Dye { draft.look[keyPath:tab.colorPath] }
    private var swatches: some View {
        HStack(spacing:0) {
            ForEach(tab == .character ? Palette.skin : Palette.dyes,id:\.self) { preset in
                let active = dye == .preset(preset)
                Button {
                    edit { $0.look[keyPath:tab.colorPath] = .preset(preset) }
                } label: {
                    Circle().fill(Color(rgb:preset.ramp(hair:tab == .hair)[2]))
                        .overlay { Circle().stroke(.black.opacity(0.08)) }
                        .overlay {
                            if active { Image(systemName:"checkmark").bold().foregroundStyle(.white).shadow(radius:1) }
                        }
                        .padding(4).overlay { if active { Circle().stroke(ocean,lineWidth:2) } }
                        .frame(maxWidth:46,maxHeight:46)
                        .frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(preset.rawValue.capitalized)
                    .accessibilityIdentifier("dye-"+preset.rawValue).accessibilityAddTraits(active ? .isSelected : [])
            }
            ColorPicker("Custom color",selection:Binding(get:{
                Color(rgb:dye.ramp(hair:tab == .hair)[2])
            },set:{ value in
                let resolved = value.resolve(in:EnvironmentValues())
                func byte(_ v: Float) -> Int { Int((min(1,max(0,v))*255).rounded()) }
                let rgb = byte(resolved.red)*65536 + byte(resolved.green)*256 + byte(resolved.blue)
                edit { $0.look[keyPath:tab.colorPath] = .custom(rgb) }
            }),supportsOpacity:false)
            .labelsHidden().accessibilityIdentifier("customDye")
            .frame(maxWidth:.infinity,minHeight:44)
            .overlay { if case .custom = dye { Circle().stroke(ocean,lineWidth:2).allowsHitTesting(false) } }
        }.frame(height:46)
    }
}
