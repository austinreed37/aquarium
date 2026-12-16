import SwiftUI
import WidgetKit
import AppIntents

/// Projection coordinates are fractions of the visible photo. The widget
/// host supplies final point dimensions, which vary with the iPhone and zoom.
struct WindowLens {
    let size: CGSize
    let camera: Camera

    func tiles(in room: Room, plan: Habitat) -> [FloorCell] {
        plan.floors.filter { cell in
            cell.level == room.level && (room.u..<room.u+room.side).contains(cell.u)
                && (room.v..<room.v+room.side).contains(cell.v)
        }
    }

    func position(_ point: TankPoint) -> CGPoint {
        let p = point.rotated(camera.angle)
        let center = camera.focus.rotated(camera.angle)
        let x = 0.5 + (p.x - center.x) * camera.zoom / 1.54
        let height = (center.height - p.height) * 0.80 * camera.zoom
        let y = 0.5 + height + (p.depth - center.depth) * 0.13
        return CGPoint(x:size.width * x, y:size.height * y)
    }

    // The through-glass camera moves the furniture, while its artwork
    // stays isometric. Keep each displayed object on its painted surface.
    func propPosition(_ kind: Decoration, tank: Tank, pitch: CGFloat) -> CGPoint {
        guard let link = tank.attachments?[kind] else { return position(tank.point(kind)) }
        var base = position(tank.point(link.host))
        let offset = (link.slot == 0 ? -1.0 : 1.0)*link.host.footprint.u/4
        base.x += (tank.flipped(link.host) ? -offset : offset)*pitch
        base.y += (offset/2 - (link.host.surfaceHeight ?? 0))*pitch
        return base
    }

    private func wash(in room: Room) -> DepthWash {
        let front = position(TankPoint(0,2*TankPoint.halfSpan))
        return DepthWash(frontY:front.y,pitch:size.height*0.13*TankPoint.halfSpan/Double(room.side),
                         rise:size.height*0.8*camera.zoom)
    }

    func glass(front: Bool, in room: Room, map: HabitatLens, seed: UInt32,
               care: SurfaceCare, hour: Int, glass: GlassOpacity, rearPlantsOnly: Bool = false, context: inout GraphicsContext) {
        func project(_ cell: WallCell) -> WallTile {
            WallTile(cell) { v,h in
                position(room.floorPoint(CGPoint(x:v.u,y:v.v),height:h))
            }
        }
        func owns(_ cell: WallCell) -> Bool {
            let near = cell.front && !cell.isCeiling
            return cell.level == room.level &&
                (room.u..<room.u+room.side).contains(cell.u-(near && !cell.alongU ? 1 : 0)) &&
                (room.v..<room.v+room.side).contains(cell.v-(near && cell.alongU ? 1 : 0))
        }
        let walls = map.wallTiles(front:front).compactMap { tile in
            owns(tile.cell) ? project(tile.cell) : nil
        }
        if rearPlantsOnly {
            WallGarden(care,plan:map.plan,seed:seed,hour:hour).draw(walls,in:&context)
            return
        }
        let pixel = max(0.6,size.height*camera.zoom/130)
        let origin = position(TankPoint(0,0))
        if front {
            // This camera frames one room. Its exposed ceiling trim
            // crosses in front of the room's grass and resident.
            var rim = Path()
            for tile in map.wallTiles(front:false) + map.wallTiles(front:true)
                where tile.cell.row == WallCell.rows-1 && owns(tile.cell) {
                let pane = project(tile.cell)
                let cell = pane.cell
                let u = cell.u-(cell.front && !cell.alongU ? 1 : 0)
                let v = cell.v-(cell.front && cell.alongU ? 1 : 0)
                guard WallCell.ceiling(level:room.level,u:u,v:v).exists(in:map.plan) else { continue }
                rim.move(to:pane.c)
                rim.addLine(to:CGPoint(x:pane.b.x,y:pane.b.y+pane.c.y-pane.a.y))
            }
            WallTile.drawRim(rim,pixel:pixel,in:&context)
            let roof = map.ceilingTiles().compactMap { tile in
                owns(tile.cell) ? project(tile.cell) : nil
            }
            var shape = Path()
            for tile in roof { shape.addPath(tile.path) }
            GlassArt.ceiling(shape,origin:origin,pixel:pixel,seed:seed,opacity:glass.ceiling,in:&context)
            WallTile.drawSurface(roof,care:care,seed:seed,hour:hour,in:&context)
        }
        // This camera frames one square room. Each orientation has one
        // plane per side, with physical openings already removed.
        let tint = wash(in:room)
        let garden = front ? WallGarden(care,plan:map.plan,seed:seed,hour:hour) : nil
        for alongU in [true,false] {
            let tiles = walls.filter { $0.cell.alongU == alongU }
            guard !tiles.isEmpty else { continue }
            var shape = Path()
            for tile in tiles { shape.addPath(tile.path) }
            let box = shape.boundingRect
            GlassArt.pane(shape,colors:GlassArt.palette(left:!alongU),
                          from:CGPoint(x:box.midX,y:box.minY),to:CGPoint(x:box.midX,y:box.maxY),
                          origin:origin,pixel:pixel,seed:front ? ~seed : seed,
                          opacity:front ? glass.front : glass.back,in:&context) { material in
                for pane in tiles {
                    let h = Double(pane.cell.row)/Double(WallCell.rows)
                    let depth = tint.bands(from:pane.a.y,to:pane.b.y,height:h)
                    material.fill(pane.path,with:.linearGradient(depth,startPoint:pane.a,
                                  endPoint:CGPoint(x:pane.b.x,y:pane.a.y)),style:FillStyle(antialiased:false))
                }
            }
            garden?.draw(tiles,in:&context)
            WallTile.drawSurface(tiles,care:care,seed:seed,hour:hour,in:&context)
        }
    }

    func floor(in room: Room, tank: Tank, pixel: CGFloat, context: inout GraphicsContext) {
        func project(_ v: GlassFootprint.Vertex,_ height: Double) -> CGPoint {
            position(room.floorPoint(CGPoint(x:v.u,y:v.v),height:height))
        }
        // Project the actual glass instead of filling the horizon underneath
        // open shafts. A 0% patch belongs to this same contour.
        let plan = tank.plan
        var base: Set<FloorCell> = []
        var rim = Path()
        for u in room.u..<room.u+room.side {
            for v in room.v..<room.v+room.side {
                let cell = FloorCell(level:room.level,step:0,u:u,v:v)
                let center = CGPoint(x:Double(u)+0.5,y:Double(v)+0.5)
                guard plan.floors.contains(cell) || plan.hasFloor(in:room,at:room.floorPoint(center)) else { continue }
                base.insert(cell)
                func edge(_ du: Int, _ dv: Int) {
                    guard !plan.contains(FloorCell(level:room.level,step:0,u:u+du,v:v+dv)) else { return }
                    let x = u+max(0,du), y = v+max(0,dv)
                    rim.move(to:project(.init(u:x,v:y),0))
                    rim.addLine(to:project(.init(u:x+abs(dv),v:y+abs(du)),0))
                }
                edge(-1,0)
                edge(1,0)
                edge(0,-1)
                edge(0,1)
            }
        }
        let sheet = GlassFootprint(cells:base).path { project($0,0) }
        let pitch = max(0.6,size.height*camera.zoom/130)
        FloorArt.glass(sheet,seed:~tank.scenery,pixel:pitch,opacity:tank.glass.floor,wash:wash(in:room),in:&context)
        if let care = tank.care {
            FloorArt.paint(base,on:sheet,pixel:pitch,care:care,seed:tank.scenery,in:&context,project:project)
        }
        WallTile.drawRim(rim,pixel:pitch,in:&context)
        ReefArt.floor(room,plan:plan,care:tank.care,seed:tank.scenery,pixel:pixel,
                      in:&context,project:position)
        let decks = tiles(in:room,plan:plan).filter { $0.step > 0 }
        FloorArt.draw(decks,pixel:pitch,care:tank.care,seed:tank.scenery,
                      wash:wash(in:room),opacity:tank.glass.floor,in:&context,project:project)
    }
}

/// WidgetKit reloads the tapped widget after perform() returns. This action
/// needs no file write or second request to reload every other instance.
struct RefreshAquariumIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh aquarium"
    static var isDiscoverable: Bool { false }

    func perform() async throws -> some IntentResult {
        .result()
    }
}

struct RefreshGlyph: View {
    var body: some View {
        Image(systemName:"arrow.clockwise")
            .font(.system(size:13,weight:.bold))
            .foregroundStyle(.white)
            .frame(width:27,height:27)
            .background(Color(rgb:0x103a50).opacity(0.62),in:Circle())
            .overlay { Circle().stroke(.white.opacity(0.45),lineWidth:0.7) }
            .frame(width:44,height:44)
            .contentShape(Rectangle())
    }
}

struct WidgetScene: View {
    let tank: Tank
    let compact: Bool
    var large = false
    var standalone = true
    var index = 0
    var date = Date()
    var showEvent = true
    @Environment(\.widgetRenderingMode) private var mode

    private var pinnedRoom: Site? {
        let camera = tank.cameras[index]
        guard !camera.miniature, let site = camera.room, tank.plan.rooms.contains(site) else { return nil }
        return site
    }

    private var moment: Moment? {
        guard showEvent, tank.cameras[index].highlights, let event = tank.moment,
              event.started <= date, date < event.until else { return nil }
        guard tank.placed.contains(event.kind) else { return nil }
        if let room = pinnedRoom, room != tank.plan.home(event.kind) { return nil }
        return event
    }

    private var lensSettings: Camera {
        var view = tank.cameras[index]
        if let moment {
            view.miniature = false
            view.focus = tank.point(moment.kind)
            view.focus.height += 0.22
            view.zoom = 1.55
        }
        return view
    }

    private var swimmer: TankPoint {
        guard let event = moment else { return tank.swimmer }
        if let center = event.center { return center }
        if tank.restingPose(for:event.kind).action != .reach { return tank.restingCenter(for:event.kind) }
        return tank.swimmer
    }

    private var snapshot: SpritePose {
        if let event = moment { return event.pose ?? tank.restingPose(for:event.kind) }
        return tank.swimmerPose ?? SpritePose(action:.swim)
    }

    private var host: Decoration? { moment?.kind ?? tank.swimmerHost }

    private var residentRoom: Site {
        moment.map { tank.plan.home($0.kind) } ?? tank.swimmerSite ?? .main
    }

    // The save holds Pip's center. Recover a planted pose only when both
    // the surface and the local step height still match that exact center.
    private func placement(_ p: TankPoint, mini: TankLens, window: WindowLens, pitch: CGFloat)
        -> (center: CGPoint, lift: Double) {
        let through = !window.camera.miniature
        let unit = Room.pixel/GlassFootprint.height
        if through, let host, snapshot.action == .sit || snapshot.action == .sleep {
            // Measure the sitter from the seat using the same pixel pitch as the prop.
            let point = tank.point(host)
            var center = window.position(TankPoint(p.x,p.depth,point.height))
            center.y -= (p.height-point.height)/unit*pitch
            return (center,0)
        }
        for step in FloorCell.steps.reversed() {
            let base = TankPoint(p.x,p.depth,FloorCell.height(step))
            let foot = FloorPoint(site:residentRoom,point:base)
            guard tank.plan.supports(foot) else { continue }
            let lift = tank.stepLift(at:foot)
            guard abs(p.height-base.height-lift-16*unit) < 1e-8 else { continue }
            var center = through ? window.position(base) : mini.project(base)
            center.y -= (16+lift/unit)*(through ? pitch : mini.pixel)
            return (center,lift)
        }
        return (through ? window.position(p) : mini.project(p),0)
    }

    @ViewBuilder var backdrop: some View {
        if lensSettings.miniature { Studio() }
        else { WindowWater(camera:lensSettings,showsFloor:false) }
    }

    var body: some View {
        GeometryReader { proxy in
            let view = lensSettings
            let size = proxy.size
            let map = HabitatLens(size,plan:tank.plan)
            let current = pinnedRoom ?? residentRoom
            let mini = map.lens(residentRoom)
            let window = WindowLens(size:size,camera:view)
            let p = swimmer
            let through = !view.miniature
            let quilt = host == .bed && snapshot.action == .sleep && snapshot.frame == 3
            let pitch = size.height * (compact ? 0.0086 : large ? 0.008 : 0.010) * view.zoom.squareRoot()
            let side = through ? 40*pitch : mini.swimmerSize(p)
            let placement = placement(p,mini:mini,window:window,pitch:pitch)
            let depth = tank.residentDepth(p,in:residentRoom,visiting:host,stepLift:placement.lift,
                                           angle:through ? view.angle : nil)
            let floors = FloorOcclusion(map,care:tank.care,opacity:tank.glass.floor,window:through ? window : nil,site:current,
                                        swimming:snapshot.action == .swim ? FloorPoint(site:residentRoom,point:p) : nil)
            let hour = SurfaceCare.hour
            ZStack {
                if standalone { backdrop }
                if !through {
                    HabitatGlass(map:map,seed:tank.scenery,care:tank.care,hour:hour,glass:tank.glass)
                    Drift(map:map,seed:tank.scenery,phase:0)
                } else if let room = tank.plan.sections[current] {
                    Canvas { ctx,_ in
                        window.glass(front:false,in:room,map:map,seed:tank.scenery,
                                     care:tank.care ?? SurfaceCare(),hour:hour,glass:tank.glass,context:&ctx)
                        window.floor(in:room,tank:tank,pixel:pitch,context:&ctx)
                        if let care = tank.care, !care.plants.isEmpty {
                            window.glass(front:false,in:room,map:map,seed:tank.scenery,care:care,
                                         hour:hour,glass:tank.glass,rearPlantsOnly:true,context:&ctx)
                        }
                        ReefArt.particles(room,seed:tank.scenery,phase:0,pixel:pitch,in:&ctx,project:window.position)
                    }
                }
                SpriteStack(tank:tank,map:map,floors:floors,
                            window:through ? (window,current,pitch) : nil,
                            pip:!through || current == residentRoom ? depth : nil) { kind,local in
                    let prop = tank.point(kind)
                    let d = through ? 64*pitch : local.propSize(kind)
                    let pt = window.propPosition(kind,tank:tank,pitch:pitch)
                    TankProp(kind:kind,phase:0.6,active:moment?.kind == kind)
                        .frame(width:d,height:d)
                        .scaleEffect(x:tank.flipped(kind) ? -1 : 1,y:1)
                        .opacity(mode == .fullColor ? 1 : 0.72)
                        .widgetAccentable()
                        .position(through ? CGPoint(x:pt.x,y:pt.y-d*14/64) : local.center(prop,kind))
                } resident: {
                    ResidentSprite(resident:tank.residents[0],phase:0,pose:snapshot)
                        .frame(width:side,height:side)
                        .underQuilt(quilt ? QuiltEdge(flipped:tank.flipped(.bed)) : nil)
                        .visibleThrough(through ? nil : WaterSilhouette(map:map,center:placement.center)
                            .path(in:CGRect(x:0,y:0,width:side,height:side)))
                        .position(placement.center)
                }
                if !through {
                    FrontGlass(map:map,seed:tank.scenery,care:tank.care,hour:hour,glass:tank.glass).zIndex(3.5)
                } else if let room = tank.plan.sections[current] {
                    Canvas { ctx,_ in
                        window.glass(front:true,in:room,map:map,seed:tank.scenery,
                                     care:tank.care ?? SurfaceCare(),hour:hour,glass:tank.glass,context:&ctx)
                    }.zIndex(3.5)
                }
                if let event = moment {
                    HStack(spacing:5) {
                        Text(event.caption)
                        Text(timerInterval:event.started...event.until,countsDown:true,showsHours:false)
                            .monospacedDigit().frame(width:large ? 49 : 36)
                    }
                    .font(.system(size:large ? 14 : 11,weight:.semibold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(.white).padding(.horizontal,10).padding(.vertical,5)
                    .background(Color(rgb:0x123c53).opacity(0.75),in:Capsule())
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomLeading)
                    .padding(large ? 16 : 10)
                    .zIndex(4)
                }
            }
            .frame(width:size.width,height:size.height)
            .overlay(alignment:.topTrailing) {
                // Reserve the same corner visually in the in-app framing preview.
                if standalone { RefreshGlyph().allowsHitTesting(false).accessibilityHidden(true) }
            }
            .clipped()
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Aquarium with \(tank.residents[0].name)")
        .accessibilityValue(tank.residents[0].look.description)
        .accessibilityHint("Open the aquarium")
    }
}

/// Immersive camera view. Keep the floor on the same horizon as the props.
struct WindowWater: View {
    let camera: Camera
    var showsFloor = true
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            let px = max(1,w/144)
            GlassArt.pane(Path(CGRect(origin:.zero,size:size)),colors:[0xbeefd1,0x7ad6c0,0x5097a8],
                          from:.zero,to:CGPoint(x:0,y:h),origin:.zero,pixel:px,seed:534,opacity:1,in:&ctx) { _ in }
            guard showsFloor else { return }
            let lens = WindowLens(size:size,camera:camera)
            let edge = ((lens.position(TankPoint(0,0.62)).y-0.025*h)/px).rounded()*px
            let glass = Path(CGRect(x:0,y:edge,width:w,height:max(0,h-edge)))
            GlassArt.pane(glass,colors:[0x6cc8ac,0xabefc8,0x83dec7],
                          from:CGPoint(x:0,y:edge),to:CGPoint(x:0,y:h),origin:.zero,pixel:px,
                          seed:668,opacity:1,in:&ctx) { _ in }
            ctx.fill(Path(CGRect(x:0,y:edge,width:w,height:px)),with:.color(.white.opacity(0.72)),
                     style:FillStyle(antialiased:false))
        }.clipped()
    }
}
