import Foundation

/// Deterministic across launches, processes, room insertion order and camera zoom.
/// SplitMix64 uses wrapping arithmetic. Each room has its own sequence.
struct ReefRandom {
    private var state: UInt64
    init(_ seed: UInt32, _ coordinates: Int...) {
        state = UInt64(seed)
        for n in coordinates {
            state ^= UInt64(truncatingIfNeeded:n)
            state = next()
        }
    }
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
    mutating func pick(_ count: Int) -> Int { Int(next() % UInt64(count)) }
    mutating func fraction() -> Double { Double(next() >> 11) / 9007199254740992 }
}

struct ReefDetail: Equatable {
    let cell: Int
    let point: TankPoint

    static func scatter(in room: Room, seed: UInt32) -> [Self] {
        var rng = ReefRandom(seed,room.level,room.u,room.v,room.side)
        let small = room.side < 6
        var details: [Self] = []
        // Grow in little groups around the perimeter. Leave the center free.
        func place(_ cell: Int, _ u: Double, _ v: Double) {
            let point = TankPoint((u-v)*TankPoint.halfSpan,(u+v)*TankPoint.halfSpan)
            details.append(Self(cell:cell,point:point))
        }
        let left = rng.pick(2) == 0
        let f = room == .starter ? 0.16+rng.fraction()*0.18 : 0.48+rng.fraction()*0.28
        let near = small ? 0.23 : 0.10
        place(4+rng.pick(small ? 2 : 4),left ? near : f,left ? f : near)
        place(rng.pick(small ? 2 : 4),left ? near+0.12 : f,left ? f : near+0.12)
        if !small {
            let far = 0.53+rng.fraction()*0.31
            place([10,11,14,5,6][rng.pick(5)],left ? far : near,left ? near : far)
            place(1+rng.pick(3),left ? far+0.04 : 0.20,left ? 0.20 : far+0.04)
            let x = 0.23+rng.fraction()*0.48
            place(12+rng.pick(4),left ? 0.88 : x,left ? x : 0.88)
        }
        for _ in 0..<(room.side/2+1) {
            let x = 0.17+rng.fraction()*0.66
            let y = rng.pick(2) == 0 ? 0.12 : 0.88
            if rng.pick(2) == 0 { place(rng.pick(2),x,y) }
            else { place(rng.pick(2),y,x) }
        }
        return details.sorted { $0.point.depth < $1.point.depth }
    }
}

#if canImport(UIKit)
import SwiftUI

enum ReefArt {
    private static let cells: [UIImage] = {
        guard let sheet = UIImage(named:"Reef")?.cgImage, sheet.width == 128, sheet.height == 128 else {
            assertionFailure("Missing 128px reef sheet")
            return []
        }
        return (0..<16).map { i in
            let rect = CGRect(x:i%4*32,y:i/4*32,width:32,height:32)
            return UIImage(cgImage:sheet.cropping(to:rect)!)
        }
    }()

    static func draw(_ cell: Int, at anchor: CGPoint, pixel: Double, in ctx: inout GraphicsContext) {
        guard cells.indices.contains(cell) else { return }
        let top = (8...9).contains(cell) ? 2.0 : 29.0
        let rect = CGRect(x:anchor.x-16*pixel,y:anchor.y-top*pixel,width:32*pixel,height:32*pixel)
        ctx.draw(Image(uiImage:cells[cell]).interpolation(.none),in:rect)
    }

    static func floor(_ room: Room, plan: Habitat, seed: UInt32, pixel: Double, in ctx: inout GraphicsContext,
                      project: (TankPoint) -> CGPoint) {
        for detail in ReefDetail.scatter(in:room,seed:seed) where plan.hasFloor(in:room,at:detail.point) {
            let a = project(detail.point)
            let shadow = CGRect(x:a.x-4*pixel,y:a.y-pixel,width:8*pixel,height:2*pixel)
            ctx.fill(Path(ellipseIn:shadow),with:.color(Color(rgb:0x135679).opacity(0.16)))
            draw(detail.cell,at:a,pixel:pixel,in:&ctx)
        }
    }

    static func particles(_ room: Room, seed: UInt32, phase: Double, pixel: Double,
                          in ctx: inout GraphicsContext, project: (TankPoint) -> CGPoint) {
        var rng = ReefRandom(seed,room.u,room.v,room.level,42)
        for i in 0..<(room.side*4) {
            let u = 0.06+0.6*rng.fraction(), v = 0.06+0.6*rng.fraction()
            let t = (rng.fraction()+phase/(12+26*rng.fraction())).truncatingRemainder(dividingBy:1)
            let pt = project(TankPoint(u-v+0.04*sin(t*9+Double(i)),u+v,0.94*t))
            let alpha = min(1,8*min(t,1-t))
            let box = CGRect(x:pt.x,y:pt.y,width:pixel,height:pixel)
            switch i%5 {
            case 0:
                let d = (1.4+rng.fraction()*1.8)*pixel
                ctx.stroke(Path(ellipseIn:box.insetBy(dx:-d,dy:-d)),with:.color(.white.opacity(0.58*alpha)),lineWidth:pixel*0.55)
                ctx.fill(Path(box.offsetBy(dx:-d/2,dy:-d/2)),with:.color(.white.opacity(alpha)))
            case 1:
                let flicker = (0.62+0.38*sin(phase*2+Double(i)))*alpha
                ctx.fill(Path(box.insetBy(dx:-pixel*1.5,dy:0)),with:.color(.white.opacity(flicker)))
                ctx.fill(Path(box.insetBy(dx:0,dy:-pixel*1.5)),with:.color(.white.opacity(flicker)))
            default:
                let tint = i%2 == 0 ? 0xffeb97 : 0xd6fffc
                ctx.fill(Path(box.insetBy(dx:-pixel*0.4,dy:-pixel*0.4)),with:.color(Color(rgb:tint).opacity(alpha)))
            }
        }
    }
}

struct Drift: View {
    let map: HabitatLens
    let seed: UInt32
    let phase: Double
    var body: some View {
        Canvas { ctx,_ in
            for (site,room) in map.plan.sections {
                let lens = map.lens(site)
                ReefArt.particles(room,seed:seed,phase:phase,pixel:lens.pixel,in:&ctx,project:lens.project)
            }
        }
        .clipShape(WaterSilhouette(map:map))
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
#endif
