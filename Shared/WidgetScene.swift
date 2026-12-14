import SwiftUI
import WidgetKit
import AppIntents

/// Projection coordinates are fractions of the visible photo. The widget
/// host supplies final point dimensions, which vary with the iPhone and zoom.
struct WindowLens {
    let size: CGSize
    let camera: Camera

    func position(_ point: TankPoint) -> CGPoint {
        let p = point.rotated(camera.angle)
        let center = camera.focus.rotated(camera.angle)
        let x = 0.5 + (p.x - center.x) * camera.zoom / 1.54
        let height = (center.height - p.height) * 0.80 * camera.zoom
        let y = 0.5 + height + (p.depth - center.depth) * 0.13
        return CGPoint(x:size.width * x, y:size.height * y)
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
        var p = tank.point(event.kind)
        p.height += event.kind == .seaweed ? 0.16 : 0.32
        p.depth += event.kind == .seaweed ? -0.01 : 0.01
        if event.kind == .seaweed { p.x += 0.10 }
        return p
    }

    private var residentRoom: Site {
        moment.map { tank.plan.home($0.kind) } ?? tank.swimmerSite ?? .main
    }

    @ViewBuilder var backdrop: some View {
        if lensSettings.miniature { Studio() }
        else {
            let room = tank.plan.sections[pinnedRoom ?? residentRoom] ?? .starter
            WindowWater(camera:lensSettings,showsFloor:tank.plan.hasFloor(in:room,at:lensSettings.focus))
        }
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
            let asleep = moment?.kind == .rock || moment?.kind == .bed
            let pitch = size.height * (compact ? 0.0086 : large ? 0.008 : 0.010) * view.zoom.squareRoot()
            let side = through ? 40*pitch : mini.swimmerSize(p)
            ZStack {
                if standalone { backdrop }
                if !through {
                    HabitatGlass(map:map,seed:tank.scenery)
                    Drift(map:map,seed:tank.scenery,phase:0)
                } else if let room = tank.plan.sections[current] {
                    Canvas { ctx,_ in
                        ReefArt.floor(room,plan:tank.plan,seed:tank.scenery,pixel:pitch,in:&ctx,project:window.position)
                        ReefArt.particles(room,seed:tank.scenery,phase:0,pixel:pitch,in:&ctx,project:window.position)
                    }
                }
                ForEach(tank.placed.filter { !through || tank.plan.home($0) == current }) { kind in
                    let local = map.lens(tank.plan.home(kind))
                    let prop = tank.point(kind)
                    let d = through ? 64*pitch : local.propSize(kind)
                    let pt = window.position(prop)
                    TankProp(kind:kind,phase:0.6,active:moment?.kind == kind)
                        .frame(width:d,height:d)
                        .scaleEffect(x:tank.flipped(kind) ? -1 : 1,y:1)
                        .opacity(mode == .fullColor ? 1 : 0.72)
                        .widgetAccentable()
                        .position(through ? CGPoint(x:pt.x,y:pt.y-d*14/64) : local.center(prop,kind))
                        .zIndex(kind == .carpet && prop.height == 0 ? 0.5 : (through ? prop.rotated(view.angle).depth : local.project(TankPoint(prop.x,prop.depth)).y / max(1,size.height))+1)
                }
                if !through || current == residentRoom {
                    ResidentSprite(resident:tank.residents[0],phase:0,facingLeft:false,sleeping:asleep)
                        .frame(width:side,height:side)
                        .position(through ? window.position(p) : mini.project(p))
                        .zIndex((through ? p.rotated(view.angle).depth : mini.project(TankPoint(p.x,p.depth)).y / max(1,size.height))+1)
                }
                if !through && tank.showsFrontGlass {
                    FrontGlass(map:map).zIndex(3.5)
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
        LinearGradient(colors:[Color(rgb:0x6ee7e1), Color(rgb:0x209db6), Color(rgb:0x124b79)],
                       startPoint:.topLeading,endPoint:.bottomTrailing)
        .overlay {
            Canvas { ctx,size in
                let w=size.width, h=size.height
                let lens=WindowLens(size:size,camera:camera)
                for i in 0..<7 {
                    let x = w*Double(i)*0.21
                    let width = i%3 == 0 ? w*0.09:w*0.026
                    var band=Path()
                    band.addLines([CGPoint(x:x,y:0),CGPoint(x:x+width,y:0),
                                   CGPoint(x:x+width-h*0.5,y:h),CGPoint(x:x-h*0.5,y:h)])
                    ctx.fill(band,with:.linearGradient(Gradient(colors:[.white.opacity(0.20),.clear]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                }
                guard showsFloor else { return }
                let floor = lens.position(TankPoint(0,0.62)).y
                let edge = floor-0.025*h
                let glass = Path(CGRect(x:0,y:edge,width:w,height:max(0,h-edge)))
                ctx.fill(glass,with:.linearGradient(Gradient(colors:[Color(rgb:0x61baca),Color(rgb:0xbbece9),Color(rgb:0x8edee4)]),
                                                    startPoint:CGPoint(x:0,y:edge),endPoint:CGPoint(x:0,y:h)))
                ctx.fill(Path(CGRect(x:0,y:edge,width:w,height:1)),with:.color(.white.opacity(0.72)))
            }.clipped()
        }
    }
}
