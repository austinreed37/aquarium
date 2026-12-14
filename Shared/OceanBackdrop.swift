import SwiftUI

extension Color {
    init(rgb value: Int) {
        self.init(.sRGB, red: Double((value >> 16) & 255)/255, green: Double((value >> 8) & 255)/255, blue: Double(value & 255)/255)
    }
}

extension TankLens {
    // Back, right, front, left, in clockwise order.
    func diamond(_ level: Double, inset: Double = 0) -> [CGPoint] {
        let m = TankPoint.halfSpan, w = m - inset
        return [TankPoint(0,m-w,level), TankPoint(w,m,level),
                TankPoint(0,m+w,level), TankPoint(-w,m,level)].map(project)
    }
    var waterOutline: [CGPoint] {
        let t = diamond(1), b = diamond(0)
        return [t[3],t[0],t[1],b[1],b[2],b[3]]
    }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}

struct Studio: View {
    var body: some View {
        LinearGradient(colors:[Color(rgb:0xf2f9fb),Color(rgb:0xe4f2f4),Color(rgb:0xc0dce0)],
                       startPoint:.topLeading,endPoint:.bottomTrailing)
    }
}

struct PlacementPlane: View {
    let lens: TankLens
    let position: TankPoint
    let selected: Bool
    var body: some View {
        Canvas { ctx,_ in
            let g=lens, level=position.height
            let face=polygon(g.diamond(level))
            ctx.fill(face,with:.color(.white.opacity(0.14)))
            ctx.stroke(face,with:.color(.white.opacity(0.95)),style:StrokeStyle(lineWidth:1.6,dash:[5,4]))
            let m = TankPoint.halfSpan
            for n in 1..<g.gridSteps {
                let f=Double(n)*m/Double(g.gridSteps)
                for sign in [-1.0, 1.0] {
                    let start=g.project(TankPoint(sign*f,f,level))
                    let end=g.project(TankPoint(sign*(f-m),f+m,level))
                    ctx.stroke(Path { $0.addLines([start,end]) },with:.color(.white.opacity(0.48)),lineWidth:0.85)
                }
            }
            guard selected else { return }
            let a = g.project(position)
            let foot = g.project(TankPoint(position.x,position.depth))
            ctx.stroke(Path { $0.addLines([foot,a]) },with:.color(.white),style:StrokeStyle(lineWidth:1.3,dash:[3,3]))
            ctx.stroke(Path(ellipseIn:CGRect(x:a.x-g.radius*0.11,y:a.y-g.radius*0.045,width:g.radius*0.22,height:g.radius*0.09)),with:.color(.white),lineWidth:2.5)
        }.allowsHitTesting(false)
    }
}
struct TankProp: View {
    private static let sprites: [Decoration:UIImage] = {
        var images = [Decoration:UIImage]()
        for item in Decoration.allCases {
            if let path = Bundle.main.path(forResource:"prop-" + item.rawValue, ofType:"png"),
               let image = UIImage(contentsOfFile:path) {
                images[item] = image
            } else {
                assertionFailure("Missing artwork for " + item.rawValue)
            }
        }
        return images
    }()

    let kind: Decoration
    let phase: Double
    let active: Bool

    var body: some View {
        if let sprite = Self.sprites[kind] {
            Image(uiImage:sprite).renderingMode(.original).resizable().interpolation(.none)
                .aspectRatio(1,contentMode:.fit)
                .overlay {
                    if kind == .fountain {
                        Canvas { c,size in
                            c.scaleBy(x:size.width/64,y:size.height/64)
                            for i in 0..<(active ? 12 : 5) {
                                let t = (phase*(active ? 0.85 : 0.38)+Double(i)*0.173).truncatingRemainder(dividingBy:1)
                                let x = 32+sin(Double(i)*9+phase*2)*(active ? 10:6)
                                let y = 23-22*t, d = Double(i%4+2)
                                let ring = Path(ellipseIn:CGRect(x:x-d/2,y:y-d/2,width:d,height:d))
                                c.fill(ring,with:.color(.cyan.opacity(0.3)))
                                c.stroke(ring,with:.color(.white),lineWidth:0.9)
                            }
                        }
                    }
                }
                .accessibilityLabel(kind.title)
        }
    }
}
