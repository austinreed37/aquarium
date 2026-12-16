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

struct Studio: View {
    // One fixed, screen-space wash. Quantize the palette before enlarging
    // so panning the tank never makes the dither crawl.
    private static let sky: UIImage = {
        let n = 144
        let dither = [0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5]
        let top = SIMD3<Double>(206,230,255), middle = SIMD3<Double>(238,245,255)
        let bottom = SIMD3<Double>(210,218,250), aqua = SIMD3<Double>(183,245,245)
        var bytes: [UInt8] = []
        bytes.reserveCapacity(n*n*4)
        for y in 0..<n {
            for x in 0..<n {
                let u = Double(x)/Double(n), v = Double(y)/Double(n)
                let threshold = Double(dither[(y%4)*4+x%4])/16
                let t = floor((0.28*u+0.72*v)*12+threshold)/6
                var color = t < 1 ? top+(middle-top)*t : middle+(bottom-middle)*(t-1)
                let glow = max(0,1-hypot((u-0.12)*0.7,v-0.92)/0.66)
                color += (aqua-color)*(floor(glow*9+threshold)*0.08)
                bytes.append(UInt8(color.x.rounded()))
                bytes.append(UInt8(color.y.rounded()))
                bytes.append(UInt8(color.z.rounded()))
                bytes.append(255)
            }
        }
        guard let data = CGDataProvider(data:Data(bytes) as CFData),
              let bitmap = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                                   space:CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                                   provider:data,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else { return UIImage() }
        return UIImage(cgImage:bitmap)
    }()

    var body: some View {
        Image(uiImage:Self.sky).resizable().interpolation(.none).accessibilityHidden(true)
    }
}

struct ObjectAnchor: View {
    let lens: TankLens
    let position: TankPoint
    var body: some View {
        Canvas { ctx,_ in
            let p = lens.snapped(lens.project(position))
            let pixel = max(0.75,lens.pixel)
            var border = Path(), ring = Path()
            // Trace a stepped 2:1 oval with a one-pixel dark keyline.
            var previous = 0
            for (row,span) in [5,9,11,13,14,15,15,15].enumerated() {
                let width = CGFloat(max(1,span-previous))*pixel
                previous = span
                for y in [row-8,7-row] {
                    for x in [-CGFloat(span)*pixel,CGFloat(span)*pixel-width] {
                        let run = CGRect(x:p.x+x,y:p.y+CGFloat(y)*pixel,width:width,height:pixel)
                        border.addRect(run.insetBy(dx:-pixel,dy:-pixel))
                        ring.addRect(run)
                    }
                }
            }
            let style = FillStyle(antialiased:false)
            ctx.fill(border,with:.color(Color(rgb:0x076584)),style:style)
            ctx.fill(ring,with:.color(.white),style:style)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct FloorDrawingGuide: View {
    let map: HabitatLens
    let level, step: Int
    let preview: Set<FloorCell>
    let erasing: Bool

    var body: some View {
        Canvas { ctx,_ in
            let height = FloorCell.height(step)
            let footprint = GlassFootprint(map.plan,level:level)
            let outline = footprint.path {
                map.floorVertex($0,level:level,height:height)
            }
            guard !outline.isEmpty else { return }
            let ink = Color(rgb:0x075d73)
            let accent = Color(rgb:erasing ? 0xc24248 : 0x087a68)
            if step > 0 {
                var guides = Path()
                let corners = footprint.loops.flatMap { $0 }
                let left = corners.map(\.x).min(), right = corners.map(\.x).max()
                for corner in corners where corner.x == left || corner.x == right {
                    guides.move(to:map.floorVertex(corner,level:level,height:height))
                    guides.addLine(to:map.floorVertex(corner,level:level,height:0))
                }
                ctx.stroke(guides,with:.color(.white.opacity(0.9)),style:StrokeStyle(lineWidth:1.5,dash:[3,3]))
            }
            ctx.fill(outline,with:.color(Color(rgb:0x9ffff2).opacity(0.20)))
            var grid = Path()
            for room in map.plan.sections.values where room.level == level {
                func point(_ u: Int, _ v: Int) -> CGPoint {
                    map.floorVertex(.init(u:room.u+u,v:room.v+v),level:level,height:height)
                }
                for n in 0...room.side {
                    grid.move(to:point(n,0))
                    grid.addLine(to:point(n,room.side))
                    grid.move(to:point(0,n))
                    grid.addLine(to:point(room.side,n))
                }
            }
            ctx.stroke(grid,with:.color(ink.opacity(0.45)),lineWidth:1.55)
            ctx.stroke(grid,with:.color(.white.opacity(0.84)),lineWidth:0.8)
            ctx.stroke(outline,with:.color(ink),style:StrokeStyle(lineWidth:3,lineJoin:.round))
            ctx.stroke(outline,with:.color(.white),style:StrokeStyle(lineWidth:1.6,lineJoin:.round))
            guard !preview.isEmpty else { return }
            let patch = GlassFootprint(cells:preview).path {
                map.floorVertex($0,level:level,height:height)
            }
            ctx.fill(patch,with:.color(Color(rgb:erasing ? 0xff705f : 0x36ffbe).opacity(0.55)))
            ctx.stroke(patch,with:.color(.white),style:StrokeStyle(lineWidth:4,lineJoin:.round))
            ctx.stroke(patch,with:.color(accent),
                       style:StrokeStyle(lineWidth:2.3,lineJoin:.round,dash:erasing ? [4,3] : []))
        }.allowsHitTesting(false).accessibilityHidden(true)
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

    // Read the artwork once. The editor keeps its larger touch targets.
    private static let alpha: [Decoration:[UInt8]] = sprites.compactMapValues { sprite in
        guard let image = sprite.cgImage,
              let ctx = CGContext(data:nil,width:64,height:64,bitsPerComponent:8,bytesPerRow:256,
                                  space:CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(image,in:CGRect(x:0,y:0,width:64,height:64))
        guard let bytes = ctx.data?.assumingMemoryBound(to:UInt8.self) else { return nil }
        return withExtendedLifetime(ctx) { (0..<4096).map { bytes[4*$0+3] } }
    }

    static func contains(_ kind: Decoration, pixel: CGPoint, tolerance: Int = 0) -> Bool {
        let margin = CGFloat(tolerance)
        guard pixel.x >= -margin, pixel.x < 64+margin, pixel.y >= -margin, pixel.y < 64+margin,
              let mask = alpha[kind] else { return false }
        let x = Int(floor(pixel.x)), y = Int(floor(pixel.y))
        for j in max(0,y-tolerance)...min(63,y+tolerance) {
            for i in max(0,x-tolerance)...min(63,x+tolerance) where mask[64*j+i] > 0 { return true }
        }
        return false
    }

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
                                ReefArt.bubble(CGPoint(x:x,y:y),pixel:d/4,alpha:1-t*t,in:&c)
                            }
                        }
                    }
                }
                .accessibilityLabel(kind.title)
        }
    }
}

/// The folded quilt runs along a 2:1 diagonal through the mattress center.
/// Leave the existing bed pixels visible over Pip, including after a turn.
struct QuiltEdge: Shape {
    let flipped: Bool

    func height(at x: Int) -> Int { 10 + (flipped ? 39-x : x)/2 }

    func path(in rect: CGRect) -> Path {
        let pixel = rect.width/40
        var visible = Path()
        for x in stride(from:0,to:40,by:2) {
            let height = height(at:x)
            visible.addRect(CGRect(x:rect.minX+CGFloat(x)*pixel,y:rect.minY,
                                   width:2*pixel,height:CGFloat(height)*pixel))
        }
        return visible
    }
}

extension View {
    @ViewBuilder func underQuilt(_ edge: QuiltEdge?) -> some View {
        if let edge { clipShape(edge,style:FillStyle(antialiased:false)) }
        else { self }
    }
}

/// Only a higher, nearer floor filters a sprite. The floor still intercepts
/// taps even when some of the sprite shows through the glass.
struct FloorOcclusion {
    private struct Plane {
        let altitude: Double
        let path, rim: Path
        let bounds: CGRect
        let originY, rise: CGFloat
        let carpets: [FloorMask.Tile]
        let project: (GlassFootprint.Vertex,Double) -> CGPoint
    }
    private var planes: [Plane] = []
    fileprivate private(set) var posts: [GlassPost] = []
    fileprivate func hasDeck(above depth: SceneDepth, intersecting rect: CGRect) -> Bool {
        planes.contains {
            $0.altitude > depth.altitude+1e-8 &&
            $0.bounds.intersects(rect.offsetBy(dx:-offset.x,dy:-offset.y))
        }
    }
    private let offset: CGPoint
    private let viewport: CGRect
    private var bounds: CGRect
    private let care: SurfaceCare?
    private let opacity: Double
    private var lips: [Double:Path] = [:]

    init(_ map: HabitatLens, care: SurfaceCare? = nil, opacity: Double = GlassOpacity().floor,
         window: WindowLens? = nil, site: Site? = nil,
         swimming: FloorPoint? = nil) {
        // Keep the clipping geometry in tank space. A pan translates the
        // finished mask, never cutting a floor contour at the screen edge.
        self.care = care
        self.opacity = opacity
        offset = window == nil ? map.origin : .zero
        viewport = CGRect(origin:.zero,size:map.size)
        bounds = CGRect(origin:CGPoint(x:-offset.x,y:-offset.y),size:map.size)
        let plan = map.plan
        let pixel = max(0.6,window.map { $0.size.height*$0.camera.zoom/130 } ?? map.radius*Room.pixel)
        let frame = window == nil ? map.frameParts() : nil
        posts = frame?.posts ?? []
        func add(_ shape: GlassFootprint, level: Int, step: Int, originY: CGFloat, rise: CGFloat,
                 project: @escaping (GlassFootprint.Vertex) -> CGPoint) {
            let path = shape.path(project:project).offsetBy(dx:-offset.x,dy:-offset.y)
            let contour = step > 0 ? path : frame?.rims[level]?.offsetBy(dx:-offset.x,dy:-offset.y) ?? Path()
            guard !path.isEmpty || !contour.isEmpty else { return }
            // Stroke before clipping. Stroking a clipped face would add a
            // false horizontal edge across the sprite at its own depth.
            let rim = contour.strokedPath(WallTile.rimStyle(pixel))
            var box = path.isEmpty ? CGRect.null : path.boundingRect
            if !rim.isEmpty { box = box.union(rim.boundingRect) }
            let origin = offset
            func local(_ vertex: GlassFootprint.Vertex, _ height: Double) -> CGPoint {
                let p = project(vertex)
                return CGPoint(x:p.x-origin.x,y:p.y-origin.y)
            }
            var carpets: [FloorMask.Tile] = []
            if let care {
                for (cell,finish) in care.floors where cell.level == level && cell.step == step && finish.coverage > 0 {
                    let box = FloorArt.diamond(cell,project:local).boundingRect
                    carpets.append(.init(cell:cell,box:box))
                }
            }
            planes.append(Plane(altitude:Double(level)+FloorCell.height(step),path:path,rim:rim,bounds:box,
                                originY:originY-offset.y,rise:rise,carpets:carpets,project:local))
            bounds = bounds.union(box)
        }
        if let window, let site, let room = plan.sections[site] {
            for (step,tiles) in Dictionary(grouping:window.tiles(in:room,plan:plan),by: \.step) {
                let h = FloorCell.height(step)
                let origin = window.position(TankPoint(0,0,h)).y
                let unit = window.position(TankPoint(0,1,h).rotated(-window.camera.angle)).y
                add(GlassFootprint(cells:Set(tiles)),level:room.level,step:step,originY:origin,rise:unit-origin) {
                    window.position(room.floorPoint(CGPoint(x:$0.u,y:$0.v),height:h))
                }
            }
            return
        }
        // A narrow opening's near lip can project over the whole swimmer
        // just below the surface. Let only Finn show through that lip, in
        // either direction, while the shaft under his center is really open.
        if let swimming, let room = plan.sections[swimming.site] {
            let grid = room.gridPoint(swimming.point)
            for (site,upper) in plan.sections where upper.level == room.level || upper.level == room.level+1 {
                let point = upper.floorPoint(grid)
                if !plan.hasFloor(in:upper,at:point) && !plan.supports(FloorPoint(site:site,point:point)) {
                    // Extend just the two camera-facing edges of this open
                    // tile half a pitch. Unrelated decks retain their tint.
                    let u = Int(floor(grid.x)), v = Int(floor(grid.y))
                    let edge = [GlassFootprint.Vertex(u:u,v:v+1),.init(u:u+1,v:v+1),.init(u:u+1,v:v)]
                        .map { map.floorVertex($0,level:upper.level,height:0) }
                    let lip = edge.reversed().map { CGPoint(x:$0.x,y:$0.y+Room.unit*map.radius/2) }
                    var path = Path()
                    path.addLines(edge+lip)
                    path.closeSubpath()
                    lips[Double(upper.level)] = path.offsetBy(dx:-offset.x,dy:-offset.y)
                }
            }
        }
        func deck(_ shape: GlassFootprint, level: Int, step: Int) {
            let h = FloorCell.height(step)
            let y = map.floorVertex(.init(u:0,v:0),level:level,height:h).y
            add(shape,level:level,step:step,originY:y,rise:Room.unit*map.radius/2) {
                map.floorVertex($0,level:level,height:h)
            }
        }
        for level in plan.levels.dropFirst() {
            deck(GlassFootprint(floor:plan,level:level),level:level,step:0)
        }
        for (level,cells) in Dictionary(grouping:plan.floors.filter { $0.step > 0 },by: \.level) {
            for (step,tiles) in Dictionary(grouping:cells,by: \.step) {
                deck(GlassFootprint(cells:Set(tiles)),level:level,step:step)
            }
        }
    }

    private func foreground(_ depth: SceneDepth, resident: Bool, area: CGRect) -> [FloorMask.Layer] {
        let ankle = depth.altitude - (resident ? 16*Room.pixel/GlassFootprint.height : 0)
        let foot = max(ankle,depth.supportAltitude ?? ankle)
        var layers: [FloorMask.Layer] = []
        for plane in planes where plane.altitude > foot + 1e-8 {
            let y = plane.originY + depth.depth*plane.rise
            let box = plane.bounds
            let visible = box.intersection(area)
            guard !visible.isNull, y < visible.maxY else { continue }
            let nearer = CGRect(x:box.minX-1,y:y,width:box.width+2,height:box.maxY-y+1)
            func inFront(_ path: Path) -> Path {
                guard !path.isEmpty, path.boundingRect.intersects(area) else { return Path() }
                return y <= box.minY ? path : path.intersection(Path(nearer))
            }
            let covered = inFront(plane.path)
            let rim = inFront(plane.rim)
            if !covered.isEmpty || !rim.isEmpty {
                let lip = resident ? lips[plane.altitude] : nil
                let glass = lip.map { covered.subtracting($0) } ?? covered
                let box = covered.boundingRect.intersection(area)
                let carpets = plane.carpets.filter { $0.box.intersects(box) }
                layers.append(.init(glass:glass,rim:rim,surface:covered,carpets:carpets,project:plane.project))
            }
        }
        return layers
    }

    /// Taps and contact shadows stay on their own side of a deck.
    func visible(_ depth: SceneDepth, resident: Bool = false, within region: CGRect? = nil) -> Path? {
        let area = region?.offsetBy(dx:-offset.x,dy:-offset.y) ?? bounds
        let layers = foreground(depth,resident:resident,area:area)
        guard !layers.isEmpty else { return nil }
        // Leave space at the edges for boolean operations at fractional zoom.
        var path = Path(bounds.union(area).insetBy(dx:-2,dy:-2))
        for layer in layers {
            if !layer.glass.isEmpty { path = path.subtracting(layer.glass) }
            if !layer.rim.isEmpty { path = path.subtracting(layer.rim) }
        }
        return path.offsetBy(dx:offset.x,dy:offset.y)
    }

    fileprivate func mask(_ depth: SceneDepth, seed: UInt32, resident: Bool = false, within region: CGRect? = nil) -> FloorMask? {
        // Allocate only the part of the sprite's mask visible in the camera.
        let rect = viewport.intersection(region?.integral ?? viewport)
        guard !rect.isEmpty else { return nil }
        let layers = foreground(depth,resident:resident,area:rect.offsetBy(dx:-offset.x,dy:-offset.y))
        guard !layers.isEmpty else { return nil }
        return FloorMask(rect:rect,offset:offset,layers:layers,care:care,seed:seed,opacity:opacity)
    }
}

private struct FloorMask: View {
    struct Tile {
        let cell: FloorCell
        let box: CGRect
    }
    struct Layer {
        let glass, rim, surface: Path
        let carpets: [Tile]
        let project: (GlassFootprint.Vertex,Double) -> CGPoint
    }
    let rect: CGRect
    let offset: CGPoint
    let layers: [Layer]
    let care: SurfaceCare?
    let seed: UInt32
    let opacity: Double

    var body: some View {
        Canvas { ctx,size in
            let solid = FillStyle(antialiased:false)
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.color(.white))
            ctx.translateBy(x:offset.x-rect.minX,y:offset.y-rect.minY)
            // Each pane filters its share of the remaining light. Ground cover
            // attenuates the remainder, reaching zero at full coverage.
            ctx.blendMode = .destinationOut
            for layer in layers {
                ctx.fill(layer.rim,with:.color(.white))
                ctx.fill(layer.glass,with:.color(.white.opacity(opacity)),style:solid)
                guard let care, !layer.carpets.isEmpty else { continue }
                var paint = ctx
                // The passage relieves glass alone. Use the same cached
                // feathered alpha as the actual floor, including at its lip.
                paint.clip(to:layer.surface,style:solid)
                for tile in layer.carpets {
                    ReefArt.carpet(tile.cell,care:care,seed:seed,in:&paint,project:layer.project)
                }
            }
        }
        .frame(width:rect.width,height:rect.height)
        .position(x:rect.midX,y:rect.midY)
    }
}

extension View {
    @ViewBuilder func visibleThrough(_ mask: Path?, style: FillStyle = FillStyle()) -> some View {
        if let mask { clipShape(mask,style:style) } else { self }
    }

    @ViewBuilder fileprivate func throughGlass(_ filter: FloorMask?) -> some View {
        if let filter { mask { filter } } else { self }
    }
}

/// One clump rooted on the painted surface. The silhouette grows in source
/// pixels so increasing camera zoom never changes the blade pattern.
private struct GrassTuft: Equatable {
    let base: CGPoint
    let rgb: Int
    let alpha, height, wave, lean: Double

    func draw(in ctx: inout GraphicsContext, pixel: CGFloat, time: Double) {
        let current = sin(time*1.4+wave) + 0.32*sin(time*2.1+wave*0.55)
        var paths = Array(repeating:Path(),count:4)
        func run(_ x: Int, _ y: Int, _ width: Int, _ ink: Int) {
            paths[ink].addRect(CGRect(x:base.x+CGFloat(x)*pixel,y:base.y-CGFloat(y)*pixel,
                                      width:CGFloat(width)*pixel,height:pixel))
        }
        run(-2,0,4,0)
        for strand in [-1,1,0] {
            let side = Double(strand)
            let length = max(2,Int((height*(strand == 0 ? 1 : 0.66+lean*side*0.12)).rounded()))
            let bend = (current*0.16+lean*0.06)*Double(length)
            for y in 1...length {
                let t = Double(y-1)/Double(length-1)
                let spread = side*min(2.6,Double(length)*0.28)*t
                let x = strand+Int((spread+bend*t*t).rounded())
                if t < 0.68 { run(x-1,y,1,0) }
                let ink = y == length ? 3 : t < 0.28 || strand == -1 ? 1 : 2
                run(x,y,1,ink)
            }
        }
        let pigment = SIMD3<Double>(Double((rgb >> 16)&255),Double((rgb >> 8)&255),Double(rgb&255))
        let shade = SIMD3<Double>(23,43,63), light = SIMD3<Double>(255,248,204)
        let inks = [pigment*0.43+shade*0.57,pigment*0.74+shade*0.26,pigment,pigment*0.59+light*0.41]
        for (path,color) in zip(paths,inks) {
            let ink = Color(red:color.x/255,green:color.y/255,blue:color.z/255,opacity:alpha)
            ctx.fill(path,with:.color(ink),style:FillStyle(antialiased:false))
        }
    }
}

private struct GrassStrip: View, Equatable {
    let tufts: [GrassTuft]
    let bounds: CGRect
    let pixel: CGFloat
    let tick: Int
    var body: some View {
        Canvas { ctx,_ in
            ctx.translateBy(x:-bounds.minX,y:-bounds.minY)
            let time = Double(tick)/8
            for tuft in tufts { tuft.draw(in:&ctx,pixel:pixel,time:time) }
        }
        .frame(width:bounds.width,height:bounds.height)
        .position(x:bounds.midX,y:bounds.midY)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Room boundaries never establish drawing order. The live view and both
/// cameras place reef sprites, furniture and the resident in one stack.
struct SpriteStack<Prop: View, ResidentView: View>: View {
    let tank: Tank
    let map: HabitatLens
    let floors: FloorOcclusion
    var window: (lens: WindowLens, site: Site, pixel: CGFloat)?
    let pip: SceneDepth?
    var grassPhase: Double = 0
    @ViewBuilder let prop: (Decoration,TankLens) -> Prop
    @ViewBuilder let resident: () -> ResidentView

    private enum Sprite {
        case post(GlassPost)
        case reef(Site,ReefDetail,Double)
        case grass([GrassTuft],CGRect,masked: Bool)
        case object(Decoration)
        case pip
    }

    private var pixel: CGFloat { window?.pixel ?? map.radius*Room.pixel }

    private func grass(into items: inout [(Sprite,SceneDepth)]) {
        guard let care = tank.care else { return }
        let hour = SurfaceCare.hour
        let viewport = CGRect(origin:.zero,size:map.size)
        let pitch = pixel
        // Five staggered planting sites per diamond. Perturb the roots only
        // with world-space seed values, so subsequent passes add to the stand.
        let roots = [(0,3),(-6,6),(0,6),(6,6),(0,9)]
        for (cell,finish) in care.floors where finish.material == .grass && finish.coverage > 0 {
            guard let (site,room) = map.plan.sections.first(where:{ _,r in
                r.level == cell.level && (r.u..<r.u+r.side).contains(cell.u) &&
                (r.v..<r.v+r.side).contains(cell.v)
            }), window == nil || site == window?.site else { continue }
            let lens = map.lens(site)
            let length = finish.grassPixels(at:hour)
            let limit = map.plan.grassRootLimit(cell)
            var rng = ReefRandom(tank.scenery,cell.u,cell.v,cell.level,cell.step,31)
            let first = rng.pick(roots.count)
            for (i,offset) in roots.enumerated() {
                let x = Double(offset.0+rng.pick(5)-2), y = Double(offset.1+rng.pick(3)-1)
                let height = length*(0.72+0.28*rng.fraction())
                let lean = 2*rng.fraction()-1
                let rank = (first+2*i)%roots.count
                let alpha = min(1,finish.coverage*Double(roots.count)-Double(rank))
                guard alpha > 0 else { continue }
                let grid = CGPoint(x:Double(cell.u)+min(limit.x,y+x/2)/Room.pixelsPerStep,
                                   y:Double(cell.v)+min(limit.y,y-x/2)/Room.pixelsPerStep)
                let point = room.floorPoint(grid,height:cell.height)
                let base = window?.lens.position(point) ?? lens.snapped(lens.project(point))
                let box = CGRect(x:base.x-9*pitch,y:base.y-18*pitch,width:18*pitch,height:20*pitch)
                guard box.intersects(viewport) else { continue }
                let wave = grid.x*0.8-grid.y*0.51+lean*0.24
                let tuft = GrassTuft(base:base,rgb:finish.rgb,alpha:alpha,height:height,wave:wave,lean:lean)
                let depth = tank.sceneDepth(point,in:site,angle:window?.lens.camera.angle)
                items.append((.grass([tuft],box,masked:floors.hasDeck(above:depth,intersecting:box)),depth))
            }
        }
    }

    private var ordered: [(sprite: Sprite, depth: SceneDepth)] {
        let angle = window?.lens.camera.angle
        var items: [(Sprite,SceneDepth)] = []
        for post in floors.posts { items.append((.post(post),post.depth)) }
        for site in map.plan.sites where window == nil || site == window?.site {
            guard let room = map.plan.sections[site] else { continue }
            for reef in ReefDetail.scatter(in:room,seed:tank.scenery,plan:map.plan) {
                let alpha = tank.care?.floors[FloorCell(room:room,point:reef.point)]?.reefOpacity ?? 1
                guard alpha > 0 else { continue }
                items.append((.reef(site,reef,alpha),tank.sceneDepth(reef.point,in:site,angle:angle)))
            }
        }
        for kind in tank.placed where window == nil || tank.plan.home(kind) == window?.site {
            items.append((.object(kind),tank.propDepth(kind,angle:angle)))
        }
        if let pip { items.append((.pip,pip)) }
        grass(into:&items)
        items.sort {
            if $0.1 != $1.1 { return $0.1 < $1.1 }
            if case .grass(let a,_,_) = $0.0, case .grass(let b,_,_) = $1.0 {
                return a[0].base.x < b[0].base.x
            }
            if case .grass = $0.0 { return true }
            return false
        }
        // Batch adjacent blades into one canvas between sprites. Where
        // raised floors need masks, only equal-depth roots can share one.
        var result: [(Sprite,SceneDepth)] = []
        var strip: [GrassTuft] = [], bounds = CGRect.null
        var depth: SceneDepth?
        var masked = false
        func flush() {
            guard let depth else { return }
            result.append((.grass(strip,bounds,masked:masked),depth))
            strip = []
            bounds = .null
        }
        for (sprite,z) in items {
            if case .grass(let roots,let rect,let overlapsDeck) = sprite {
                if masked != overlapsDeck || (masked && depth != z) { flush() }
                masked = overlapsDeck
                depth = z
                strip.append(contentsOf:roots)
                bounds = bounds.union(rect)
            } else {
                flush()
                depth = nil
                result.append((sprite,z))
            }
        }
        flush()
        return result
    }

    var body: some View {
        // The positioned strips share one scene-space boundary. A swaying
        // tip may cross a room join, but never the outside of the tank.
        let grassMask = window == nil ? WaterSilhouette(map:map).path(in:.zero) : nil
        ZStack {
            ForEach(ordered.enumerated(),id: \.offset) { _, item in
                switch item.sprite {
                case .post(let post):
                    post
                case .grass(let roots,let bounds,let masked):
                    GrassStrip(tufts:roots,bounds:bounds.integral,pixel:pixel,tick:Int(grassPhase*8))
                        .equatable()
                        .visibleThrough(grassMask,style:FillStyle(antialiased:false))
                        .throughGlass(masked ? floors.mask(item.depth,seed:tank.scenery,within:bounds) : nil)
                case .reef(let site,let detail,let alpha):
                    let lens = map.lens(site)
                    let pixel = window?.pixel ?? CGFloat(lens.pixel)
                    let base = window?.lens.position(detail.point) ?? lens.snapped(lens.project(detail.point))
                    let rect = CGRect(x:base.x-16*pixel,y:base.y-29*pixel,width:32*pixel,height:32*pixel)
                    ReefArt.image(detail.cell).resizable().interpolation(.none)
                        .frame(width:rect.width,height:rect.height)
                        .opacity(alpha)
                        .position(x:rect.midX,y:rect.midY)
                        .throughGlass(floors.mask(item.depth,seed:tank.scenery,within:rect))
                        .accessibilityHidden(true)
                case .object(let kind):
                    let lens = map.lens(tank.plan.home(kind))
                    let point = tank.point(kind)
                    let pixel = window?.pixel ?? CGFloat(lens.pixel)
                    let base = window?.lens.propPosition(kind,tank:tank,pitch:pixel) ?? lens.snapped(lens.project(point))
                    // Include the 64px cell, duck excursion and upper effects.
                    let side = 64*pixel
                    let cell = CGRect(x:base.x-side/2,y:base.y-46*pixel,width:side,height:side)
                    let rect = cell.insetBy(dx:-side,dy:-side)
                    prop(kind,lens)
                        .throughGlass(floors.mask(item.depth,seed:tank.scenery,within:rect))
                case .pip:
                    resident().throughGlass(floors.mask(item.depth,seed:tank.scenery,resident:true))
                }
            }
        }
        .frame(width:map.size.width,height:map.size.height)
    }
}
