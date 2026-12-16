import SwiftUI

/// A pane is divided in world space before projecting into either camera.
/// Its lower edge runs left to right in the isometric view.
struct WallTile {
    let cell: WallCell
    let a, b, c: CGPoint
    let path: Path

    init(_ cell: WallCell, project: (GlassFootprint.Vertex,Double) -> CGPoint) {
        self.cell = cell
        if cell.isCeiling {
            a = project(.init(u:cell.u,v:cell.v),1)
            b = project(.init(u:cell.u+1,v:cell.v),1)
            c = project(.init(u:cell.u,v:cell.v+1),1)
        } else {
            let first = GlassFootprint.Vertex(u:cell.u,v:cell.v+(cell.alongU ? 0 : 1))
            let last = GlassFootprint.Vertex(u:cell.u+(cell.alongU ? 1 : 0),v:cell.v)
            let low = Double(cell.row)/Double(WallCell.rows)
            a = project(first,low)
            b = project(last,low)
            c = project(first,Double(cell.row+1)/Double(WallCell.rows))
        }
        path = polygon([a,b,CGPoint(x:b.x+c.x-a.x,y:b.y+c.y-a.y),c])
    }

    /// The reflections belong to the glass, including freshly scrubbed panes.
    private func glint(seed: UInt32, in ctx: inout GraphicsContext) {
        var rng = ReefRandom(seed,cell.level,cell.u,cell.v,cell.row,cell.alongU ? 1 : 0)
        guard rng.pick(cell.isCeiling ? 8 : 14) == 0 else { return }
        let px = min(abs(b.x-a.x),abs(c.y-a.y)*(cell.isCeiling ? 2 : 1))/12
        guard px.isFinite, px > 0 else { return }
        let x = (b.x+c.x)/2, y = (b.y+c.y)/2
        var shine = Path()
        for i in -3...3 {
            let p = CGFloat(i)*px
            shine.addRect(CGRect(x:x+p,y:y-p,width:px,height:px))
            if abs(i) < 2 { shine.addRect(CGRect(x:x+p+3*px,y:y-p+px,width:px,height:px)) }
        }
        var pane = ctx
        pane.clip(to:path)
        pane.fill(shine,with:.color(.white.opacity(0.46)),style:FillStyle(antialiased:false))
    }

    /// Growth stays on the glass independently of its clean opacity.
    static func drawSurface(_ tiles: [WallTile], care: SurfaceCare, seed: UInt32, hour: Int,
                            in ctx: inout GraphicsContext) {
        let bounds = ctx.clipBoundingRect.insetBy(dx:-4,dy:-4)
        for tile in tiles.reversed() where bounds.intersects(tile.path.boundingRect) {
            tile.drawAlgae(care:care,seed:seed,hour:hour,in:&ctx)
            tile.glint(seed:seed,in:&ctx)
        }
    }

    static func rimStyle(_ px: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth:2.3*px,lineCap:.square,lineJoin:.miter)
    }

    static func drawRim(_ rim: Path, pixel px: CGFloat, in ctx: inout GraphicsContext) {
        // Keep the trim smooth at every zoom. Closed contours meet at a
        // sharp point, and exposed runs end squarely at openings.
        ctx.stroke(rim,with:.color(Color(rgb:0x194a61).opacity(0.88)),
                   style:rimStyle(px))
        ctx.stroke(rim.offsetBy(dx:0,dy:-px*0.35),with:.color(Color(rgb:0xcafff3).opacity(0.97)),
                   style:StrokeStyle(lineWidth:px,lineCap:.square,lineJoin:.miter))
    }
}

extension HabitatLens {
    /// Only physical joins remove glass. Overlapping projections are
    /// translucent, so the brush and renderer need the complete surfaces.
    func ceilingTiles() -> [WallTile] {
        var tiles: [WallTile] = []
        for level in plan.levels.reversed() {
            for room in plan.sections.values where room.level == level {
                for u in room.u..<room.u+room.side {
                    for v in room.v..<room.v+room.side {
                        let cell = WallCell.ceiling(level:level,u:u,v:v)
                        guard cell.exists(in:plan) else { continue }
                        tiles.append(WallTile(cell) { floorVertex($0,level:level,height:$1) })
                    }
                }
            }
        }
        return tiles
    }

    /// Match the actual exposed runs, including courtyards and stacked rooms.
    /// A stroke picks the foremost square when two glass surfaces project together.
    func wallTiles(front: Bool) -> [WallTile] {
        glassSections().flatMap { $0.tiles(front:front) }.sorted {
            $0.cell.u+$0.cell.v > $1.cell.u+$1.cell.v
        }
    }
}

/// Both glass layers use the same floor boundary and camera.
private func sameView(_ a: HabitatLens, _ b: HabitatLens) -> Bool {
    a.size == b.size && a.radius == b.radius && a.plan.sections == b.plan.sections &&
        a.plan.levels.allSatisfy { a.origin(for:$0) == b.origin(for:$0) }
}

/// Continue matching walls in one pass, without restarting the lighting or
/// drawing a rail where two layers of the same shape meet.
private extension HabitatLens {
    func glassSections() -> [RoomDrawing] {
        let floors = Dictionary(grouping:plan.sections.values,by: \.level)
        var runs: [ClosedRange<Int>] = []
        var previous = Set<Room>()
        let levels = plan.levels
        for level in levels {
            let layout = Set((floors[level] ?? []).map { Room(u:$0.u,v:$0.v,side:$0.side) })
            if let last = runs.last, last.upperBound+1 == level, previous == layout {
                runs[runs.count-1] = last.lowerBound...level
            } else {
                runs.append(level...level)
            }
            previous = layout
        }
        guard let first = levels.first, let last = levels.last else { return [] }
        return runs.map { RoomDrawing(map:self,levels:$0,extent:first...last) }
    }
}

/// Grow in wall coordinates once, then project those same pixels into
/// either camera. One color per pixel makes overlapping leaves stable
/// even when a save loads its dictionary in a different order.
struct WallGarden {
    private var ink: [WallCell:[Int:Int]] = [:]

    init(_ care: SurfaceCare, plan: Habitat, seed: UInt32, hour: Int) {
        guard !care.plants.isEmpty else { return }
        let levels = Dictionary(grouping:care.plants.keys,by: \.level)
        for (level,roots) in levels {
            let perimeter = WallPerimeter(plan,level:level)
            func order(_ c: WallCell) -> (Int,Int,Int,Int,Int) {
                (-c.row,c.u,c.v,c.alongU ? 0 : 1,c.front ? 1 : 0)
            }
            for root in roots.sorted(by:{ order($0) < order($1) }) {
                guard let plant = care.plants[root] else { continue }
                let art = WallPlantArt(plant,at:root,seed:seed,hour:hour,perimeter:perimeter)
                for p in art.pixels {
                    guard let pixel = perimeter.pixel(from:root,x:p.x,y:p.y) else { continue }
                    ink[pixel.cell,default:[:]][pixel.index] = p.rgb
                }
            }
        }
    }

    func draw(_ tiles: [WallTile], in context: inout GraphicsContext) {
        guard !ink.isEmpty else { return }
        let width = WallPerimeter.width, height = WallPerimeter.height
        var paths: [Int:Path] = [:]
        for tile in tiles {
            guard let pixels = ink[tile.cell] else { continue }
            let dx = (tile.b.x-tile.a.x)/CGFloat(width)
            let slope = (tile.b.y-tile.a.y)/CGFloat(width)
            let dy = (tile.a.y-tile.c.y)/CGFloat(height)
            // Step down the isometric diagonal once per pair of pixels.
            // Respect the sign of dx when the window camera turns.
            for (index,rgb) in pixels {
                let x = index%width, y = index/width
                // Leave the smooth top and bottom trim unobstructed.
                if tile.cell.row == WallCell.rows-1 && y < 2 { continue }
                if tile.cell.row == 0 && y >= height-2 { continue }
                let left = tile.c.x+CGFloat(x)*dx
                let top = tile.c.y+CGFloat(y)*dy+CGFloat(x/2*2+1)*slope
                let box = CGRect(x:left,y:top,width:dx,height:dy).standardized
                paths[rgb,default:Path()].addRect(box)
            }
        }
        for (rgb,path) in paths {
            context.fill(path,with:.color(Color(rgb:rgb)),style:FillStyle(antialiased:false))
        }
    }
}

/// Translucent corner reflections belong between sprites at different depths.
struct GlassPost: View {
    let top: CGPoint
    let height, pixel, direction: CGFloat
    let depth: SceneDepth

    var body: some View {
        Canvas { ctx,size in
            let a = CGPoint(x:size.width/2,y:0), b = CGPoint(x:a.x,y:height)
            let teal = Color(rgb:0x14586b), ice = Color(rgb:0xbcfff0)
            let shadow = Gradient(colors:[teal.opacity(0.52),teal.opacity(0.10),teal.opacity(0.46)])
            let reflection = Gradient(colors:[ice.opacity(0.54),ice.opacity(0.05),ice.opacity(0.40)])
            var edge = Path()
            edge.move(to:a)
            edge.addLine(to:b)
            ctx.stroke(edge,with:.linearGradient(shadow,startPoint:a,endPoint:b),lineWidth:pixel)
            ctx.stroke(edge.offsetBy(dx:direction*pixel,dy:0),
                       with:.linearGradient(reflection,startPoint:a,endPoint:b),lineWidth:pixel)
        }
        .frame(width:4*pixel,height:height)
        .position(x:top.x,y:top.y+height/2)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension HabitatLens {
    /// Reuse the same exposed spans as the glass. Internal joins and
    /// openings between levels never contribute a line to the sprite mask.
    func frameParts() -> (posts:[GlassPost], rims:[Int:Path]) {
        let sections = glassSections()
        var posts: [GlassPost] = [], rims: [Int:Path] = [:]
        for section in sections {
            var seen = Set<GlassFootprint.Vertex>()
            for wall in section.fronts {
                for end: CGFloat in [0,1] {
                    let p = end == 0 ? wall.a : wall.b
                    let key = Int(((p.x-section.base.x)/(radius*Room.unit)).rounded())
                    let depth = Int(((p.y-section.base.y)/(radius*Room.unit/2)).rounded())
                    let v = GlassFootprint.Vertex(u:(depth+key)/2,v:(depth-key)/2)
                    guard seen.insert(v).inserted else { continue }
                    posts.append(GlassPost(top:CGPoint(x:p.x,y:p.y-section.height),height:section.height,
                                           pixel:max(0.6,radius*Room.pixel),direction:end == 0 ? 1 : -1,
                                           depth:.post(v,level:section.level)))
                }
            }
            if section.level != sections.first?.level {
                let floor = section.exposed(plan,roof:false)
                rims[section.level,default:Path()].addPath(section.rimPath(on:floor))
            }
            if section.top != sections.last?.top {
                let roof = section.exposed(plan,roof:true)
                rims[section.top+1,default:Path()].addPath(section.rimPath(on:roof,lift:section.height))
            }
        }
        return (posts,rims)
    }
}

struct HabitatGlass: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.glass == rhs.glass && lhs.seed == rhs.seed && lhs.care == rhs.care && lhs.hour == rhs.hour &&
        lhs.map.plan.floors == rhs.map.plan.floors && sameView(lhs.map,rhs.map)
    }
    let map: HabitatLens
    let seed: UInt32
    let care: SurfaceCare?
    let hour: Int
    let glass: GlassOpacity
    var body: some View {
        Canvas { context, _ in
            let sites = map.plan.sites
            let floors = Dictionary(grouping:map.plan.floors,by: \.level)
            let sections = map.glassSections()
            let state = care ?? SurfaceCare()
            let garden = WallGarden(state,plan:map.plan,seed:seed,hour:hour)
            for section in sections {
                section.draw(&context,plan:map.plan,seed:seed,care:state,hour:hour,glass:glass,garden:garden)
                for site in sites {
                    guard let room = map.plan.sections[site], room.level == section.level else { continue }
                    let lens = map.lens(site)
                    ReefArt.floor(room,plan:map.plan,care:care,seed:seed,pixel:lens.pixel,in:&context) {
                        lens.snapped(lens.project($0))
                    }
                }
                // Matching stacked rooms share a wall run, but each can own decks.
                for level in section.level...section.top {
                    guard let cells = floors[level] else { continue }
                    // A 0% fill at the base was already combined with the ledge.
                    let decks = cells.filter { level != section.level || $0.step != 0 }
                    FloorArt.draw(decks,pixel:Room.pixel*map.radius,care:care,seed:seed,
                                  wash:section.wash(at:level),opacity:glass.floor,in:&context) { vertex,height in
                        map.floorVertex(vertex,level:level,height:height)
                    }
                }
            }
            // Lower roofs can pass behind higher rooms. Their nearer
            // sections are reserved in the same masks as elevated floors.
            for section in sections.dropLast() { section.drawRoofRim(&context,plan:map.plan) }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension HabitatLens {
    func floorVertex(_ v: GlassFootprint.Vertex, level: Int, height: Double) -> CGPoint {
        let o = origin(for:level)
        return CGPoint(x:o.x+radius*v.x,y:o.y+radius*(v.y+GlassFootprint.height*(0.5-height)))
    }
}

extension GlassFootprint {
    func path(project: (Vertex) -> CGPoint) -> Path {
        var path = Path()
        for ring in loops {
            path.addLines(ring.map(project))
            path.closeSubpath()
        }
        return path
    }
}

/// The y-coordinate of a projected point on a *known horizontal plane*
/// corresponds to its distance from the nearest glass. Correct for height
/// first so a high deck is not mistaken for a more distant floor.
struct DepthWash {
    let frontY, pitch, rise: CGFloat

    private func color(at y: CGFloat, height: Double) -> Color {
        let behind = (frontY-height*rise-y)/max(0.001,pitch)
        return Color(rgb:0x153653).opacity(min(0.24,max(0,behind)*0.013))
    }

    // Use the same number of ink bands per grid step at every zoom.
    func bands(from a: CGFloat, to b: CGFloat, height: Double = 0) -> Gradient {
        let count = max(1, Int((abs(b-a)*2/max(0.001,pitch)).rounded()))
        var stops: [Gradient.Stop] = []
        for i in 0..<count {
            let start = CGFloat(i)/CGFloat(count), end = CGFloat(i+1)/CGFloat(count)
            let ink = color(at:a+(b-a)*(start+end)/2,height:height)
            stops.append(.init(color:ink,location:start))
            stops.append(.init(color:ink,location:end))
        }
        return Gradient(stops:stops)
    }

    func floor(_ shape: Path, height: Double = 0, in ctx: inout GraphicsContext) {
        let box = shape.boundingRect
        guard !box.isEmpty else { return }
        let gradient = bands(from:box.minY,to:box.maxY,height:height)
        ctx.fill(shape,with:.linearGradient(gradient,startPoint:CGPoint(x:box.midX,y:box.minY),
                       endPoint:CGPoint(x:box.midX,y:box.maxY)),style:FillStyle(antialiased:false))
    }
}

/// Render the pigment, pixel reflections and depth wash as one translucent
/// sheet. Reapplying opacity to every ink would darken overlapping details.
enum GlassArt {
    static func pane(_ shape: Path, colors: [Int], from a: CGPoint, to b: CGPoint,
                     origin: CGPoint, pixel: CGFloat, seed: UInt32, opacity: Double,
                     in ctx: inout GraphicsContext, shade: (inout GraphicsContext) -> Void) {
        let box = shape.boundingRect
        guard opacity > 0, !box.isEmpty, box.intersects(ctx.clipBoundingRect) else { return }
        let solid = FillStyle(antialiased:false)
        var pane = ctx
        pane.clip(to:shape,style:solid)
        pane.opacity = opacity
        pane.drawLayer { layer in
            // Banded glass in the same palette as the original wall texture.
            let bands = 24
            var stops: [Gradient.Stop] = []
            for i in 0..<bands {
                let t = Double(i)*Double(colors.count-1)/Double(bands-1)
                let lo = min(Int(t),colors.count-2)
                func channel(_ bits: Int) -> Int {
                    let first = (colors[lo] >> bits) & 255, last = (colors[lo+1] >> bits) & 255
                    return first + Int((Double(last-first)*(t-Double(lo))).rounded())
                }
                let ink = Color(rgb:(channel(16)<<16) | (channel(8)<<8) | channel(0))
                stops.append(.init(color:ink,location:CGFloat(i)/CGFloat(bands)))
                stops.append(.init(color:ink,location:CGFloat(i+1)/CGFloat(bands)))
            }
            let gradient = Gradient(stops:stops)
            layer.fill(shape,with:.linearGradient(gradient,startPoint:a,endPoint:b),style:solid)
            ReefArt.ripples(in:&layer,box:box,origin:origin,pixel:pixel,seed:seed,opacity:0.72)
            shade(&layer)
        }
    }

    static func palette(left: Bool) -> [Int] {
        left ? [0xbeefd1,0x80dfc8,0x53b1ad] : [0x9be8ce,0x68ccc0,0x5097a8]
    }

    static func ceiling(_ shape: Path, origin: CGPoint, pixel: CGFloat, seed: UInt32,
                        opacity: Double, in ctx: inout GraphicsContext) {
        let box = shape.boundingRect
        pane(shape,colors:[0xcaffee,0x9af1df],from:CGPoint(x:box.midX,y:box.minY),
             to:CGPoint(x:box.midX,y:box.maxY),origin:origin,pixel:pixel,seed:~seed,
             opacity:opacity,in:&ctx) { _ in }
    }
}

/// A single rim around each connected patch, including the inside of cutouts.
enum FloorArt {
    static func diamond(_ cell: FloorCell, project: (GlassFootprint.Vertex,Double) -> CGPoint) -> Path {
        let u = cell.u, v = cell.v
        let corners = [GlassFootprint.Vertex(u:u,v:v),.init(u:u+1,v:v),.init(u:u+1,v:v+1),.init(u:u,v:v+1)]
        return polygon(corners.map { project($0,cell.height) })
    }

    /// The floor and raised decks are made from the same frosted glass.
    /// A single wash per contour keeps the shared edges transparent.
    static func glass(_ shape: Path, seed: UInt32, pixel: CGFloat, opacity: Double,
                      wash: DepthWash, height: Double = 0, in ctx: inout GraphicsContext) {
        let box = shape.boundingRect
        let top = CGPoint(x:box.midX,y:box.minY), bottom = CGPoint(x:box.midX,y:box.maxY)
        GlassArt.pane(shape,colors:[0x45acc3,0x90f4de,0x48bdc2],from:top,to:bottom,
                      origin:top,pixel:pixel,seed:seed,opacity:opacity,in:&ctx) {
            wash.floor(shape,height:height,in:&$0)
        }
    }

    /// Keep each stone whole across tile seams. Finish the underlying
    /// ground first, and clip the raised stones only at actual openings.
    static func paint<S: Sequence>(_ cells: S, on shape: Path, pixel: CGFloat, care: SurfaceCare,
                                   seed: UInt32, in ctx: inout GraphicsContext,
                                   project: (GlassFootprint.Vertex,Double) -> CGPoint) where S.Element == FloorCell {
        var surface = ctx
        surface.clip(to:shape,style:FillStyle(antialiased:false))
        var stones = [FloorCell]()
        for cell in cells {
            guard let finish = care.floors[cell], finish.coverage > 0 else { continue }
            ReefArt.carpet(cell,care:care,seed:seed,in:&surface,project:project)
            if finish.material == .pebbles { stones.append(cell) }
        }
        stones.sort { ($0.u+$0.v,$0.u) < ($1.u+$1.v,$1.u) }
        for cell in stones {
            ReefArt.pebbles(cell,care:care,seed:seed,pixel:pixel,in:&surface,project:project)
        }
    }

    static func draw(_ cells: [FloorCell], pixel: CGFloat, care: SurfaceCare?, seed: UInt32,
                     wash: DepthWash, opacity: Double, in ctx: inout GraphicsContext,
                     project: (GlassFootprint.Vertex, Double) -> CGPoint) {
        let planes = Dictionary(grouping:cells,by: \.step)
        for (step,tiles) in planes.sorted(by:{ $0.key < $1.key }) {
            let height = FloorCell.height(step)
            let shape = GlassFootprint(cells:Set(tiles)).path { project($0,height) }
            guard !shape.isEmpty else { continue }
            glass(shape,seed:seed ^ UInt32(step),pixel:pixel,opacity:opacity,wash:wash,height:height,in:&ctx)
            if let care {
                paint(tiles,on:shape,pixel:pixel,care:care,seed:seed,in:&ctx,project:project)
            }
            WallTile.drawRim(shape,pixel:max(0.6,pixel),in:&ctx)
        }
    }
}

struct FrontGlass: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.glass == rhs.glass && lhs.seed == rhs.seed && lhs.care == rhs.care && lhs.hour == rhs.hour &&
        lhs.map.plan.floors == rhs.map.plan.floors && sameView(lhs.map,rhs.map)
    }
    let map: HabitatLens
    let seed: UInt32
    let care: SurfaceCare?
    let hour: Int
    let glass: GlassOpacity
    var body: some View {
        Canvas { context, _ in
            let state = care ?? SurfaceCare()
            let roofs = Dictionary(grouping:map.ceilingTiles(),by:{ $0.cell.level })
            let sections = map.glassSections()
            let garden = WallGarden(state,plan:map.plan,seed:seed,hour:hour)
            // No sprite stands above the highest ceiling. Draw its complete
            // contour once over the contents, retaining the sharp joins.
            sections.last?.drawRoofRim(&context,plan:map.plan)
            for section in sections {
                section.drawFront(&context,plan:map.plan,seed:seed,care:state,hour:hour,
                                  glass:glass,roofTiles:roofs[section.top] ?? [],garden:garden)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct RoomDrawing {
    struct Panel {
        let a, b: CGPoint
        var left: Bool { a.y > b.y }
        var length: CGFloat { abs(b.x - a.x) }
        func point(_ f: CGFloat, _ up: CGFloat) -> CGPoint {
            CGPoint(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f-up)
        }
        func strip(_ low: CGFloat, _ high: CGFloat) -> Path {
            polygon([point(0,low),point(1,low),point(1,high),point(0,high)])
        }

        // When a new span starts, all prior spans it overlaps also cover
        // its left end. Compare in their shared interval, so an extra-long
        // wall cannot jump in front just because its midpoint is nearer.
        static func backToFront(_ panels: [Panel]) -> [Panel] {
            var ordered: [Panel] = []
            for panel in panels.sorted(by:{ $0.a.x < $1.a.x }) {
                let index = ordered.firstIndex { other in
                    let right = min(panel.b.x,other.b.x)
                    guard right > panel.a.x else { return false }
                    let x = (panel.a.x+right)/2
                    return panel.point((x-panel.a.x)/panel.length,0).y <
                           other.point((x-other.a.x)/other.length,0).y
                }
                ordered.insert(panel,at:index ?? ordered.endIndex)
            }
            return ordered
        }

        // Probe just inside each edge midpoint. Half a unit vertically
        // would land exactly on the next edge of the isometric diamond.
        func exposed(on face: Path, lift: CGFloat = 0, unit: CGFloat, front: Bool = false) -> [Panel] {
            guard !face.isEmpty else { return [] }
            let count = max(1,Int((length/unit).rounded()))
            let inside = lift + (front ? 0.25 : -0.25)*unit
            var result: [Panel] = []
            var start: Int?
            for i in 0...count {
                if i < count && face.contains(point((CGFloat(i)+0.5)/CGFloat(count),inside)) {
                    if start == nil { start = i }
                } else if let first = start {
                    result.append(Panel(a:point(CGFloat(first)/CGFloat(count),0),
                                        b:point(CGFloat(i)/CGFloat(count),0)))
                    start = nil
                }
            }
            return result
        }
    }
    let r: CGFloat
    let height: CGFloat
    let lightTop, lightBottom: CGFloat
    let footprint: Path
    let walls, fronts: [Panel]
    let level, top: Int
    let base: CGPoint
    let nearDepth: Double
    // Neighbouring panels must own whole pixels at their common edge.
    // Two antialiased half-pixels would let the background show through.
    let paneStyle = FillStyle(antialiased:false)

    init(map: HabitatLens, levels: ClosedRange<Int>, extent: ClosedRange<Int>) {
        let level = levels.lowerBound
        self.level = level
        top = levels.upperBound
        let origin = map.origin(for:level)
        let unit = map.radius
        let h = unit * GlassFootprint.height
        base = CGPoint(x:origin.x,y:origin.y+h/2)
        r = unit
        nearDepth = Double(map.plan.sections.values.filter { $0.level == level }.map { $0.u+$0.v+2*$0.side }.max() ?? 0)
        height = h*CGFloat(levels.count)
        // Keep one depth gradient even where a ledge changes wall width.
        lightTop = h*CGFloat(extent.upperBound-level+1)
        lightBottom = h*CGFloat(extent.lowerBound-level)
        var outline = Path()
        var panels: [Panel] = []
        // A screen column may contain parts of unrelated rooms at different
        // heights. Keep each complete perimeter run, including recessed walls.
        var nearPanels: [Panel] = []
        for ring in GlassFootprint(map.plan,level:level).loops {
            let points = ring.map {
                CGPoint(x:origin.x + unit * $0.x, y:origin.y + unit * $0.y + h/2)
            }
            outline.addLines(points)
            outline.closeSubpath()
            for i in ring.indices {
                let j = (i+1)%ring.count
                let back = ring[j].u-ring[j].v > ring[i].u-ring[i].v
                let first = back ? i : j, last = back ? j : i
                let panel = Panel(a:points[first],b:points[last])
                if back { panels.append(panel) } else { nearPanels.append(panel) }
            }
        }
        footprint = outline
        walls = Panel.backToFront(panels)
        fronts = Panel.backToFront(nearPanels)
    }

    // Subtract shared tiles in world space before projection. A fully
    // covered face has no glass, trim, highlight or shadow.
    func exposed(_ plan: Habitat, roof: Bool) -> Path {
        let side = roof ? top : level
        let neighbor = side + (roof ? 1 : -1)
        let lift = roof ? height : 0
        guard plan.sections.values.contains(where:{ $0.level == neighbor }) else {
            return footprint.offsetBy(dx:0,dy:-lift)
        }
        let face = roof ? GlassFootprint(plan,level:side,subtracting:neighbor)
                        : GlassFootprint(floor:plan,level:level)
        return face.path { CGPoint(x:base.x+r*$0.x,y:base.y+r*$0.y-lift) }
    }

    /// Outline only the exposed *outside* of a face. The perimeter of
    /// the opening into the next level never gets a second glass rim.
    func rimPath(on face: Path, lift: CGFloat = 0) -> Path {
        // Preserve the closed ring for miter joins wherever the whole
        // face is exposed. Split spans only around shared levels.
        if face == footprint.offsetBy(dx:0,dy:-lift) { return face }
        var path = Path()
        func add(_ w: Panel, front: Bool) {
            for edge in w.exposed(on:face,lift:lift,unit:r*Room.unit,front:front) {
                path.move(to:edge.point(0,lift))
                path.addLine(to:edge.point(1,lift))
            }
        }
        for w in walls { add(w,front:false) }
        for w in fronts { add(w,front:true) }
        return path
    }

    /// Broad reflections sit behind the algae, so a fully grown pane
    /// only catches light along its polished glass rim.
    func drawSheen(_ w: Panel, in ctx: inout GraphicsContext) {
        let unit = r*Room.unit
        guard (w.length/unit).rounded() >= 3 else { return }
        let px = r*Room.pixel
        let width = Int((w.length/px).rounded())
        let start = Int((Double(width)*(w.left ? 0.74 : 0.50)).rounded())
        let rows = max(1,Int((0.78*height/px).rounded()))
        // Diagonal reflections step along the pane instead of sliding as
        // fractional zoom changes the projected length of a three-tile run.
        for band in 0..<5 {
            var streak = Path()
            for row in (band*rows/5)..<((band+1)*rows/5) {
                let x = start-row*7/10
                guard x > 0 else { break }
                let length = max(1,width*(10-band)/64)
                let origin = w.point(CGFloat(start)/CGFloat(width),height)
                let p = CGPoint(x:w.a.x+CGFloat(x)*px,y:origin.y+CGFloat(row)*px)
                streak.addRect(CGRect(x:p.x,y:p.y,width:CGFloat(length)*px,height:px))
            }
            ctx.fill(streak,with:.color(Color(rgb:0xe8fff9).opacity(0.12-Double(band)*0.024)),style:paneStyle)
        }
    }

    func drawRoofRim(_ ctx: inout GraphicsContext, plan: Habitat) {
        let roof = exposed(plan,roof:true)
        guard !roof.isEmpty else { return }
        WallTile.drawRim(rimPath(on:roof,lift:height),pixel:max(0.6,r*Room.pixel),in:&ctx)
    }

    func vertex(_ v: GlassFootprint.Vertex, height: Double) -> CGPoint {
        CGPoint(x:base.x+r*v.x,y:base.y+r*(v.y-height*GlassFootprint.height))
    }

    func tiles(front: Bool, panels: [Panel]? = nil) -> [WallTile] {
        let unit = r*Room.unit
        var result: [WallTile] = []
        for panel in panels ?? (front ? fronts : walls) {
            // Recover the first lattice endpoint of the exposed span. Vertical
            // strips of a merged wall still belong to individual levels.
            let halfX = (panel.a.x-base.x)/(unit*2)
            let y = (panel.a.y-base.y)/unit
            let u = Int((y+halfX).rounded()), v = Int((y-halfX).rounded())
            for i in 0..<Int((panel.length/unit).rounded()) {
                for z in level...top {
                    for row in 0..<WallCell.rows {
                        let cell = WallCell(level:z,u:panel.left ? u : u+i,v:panel.left ? v-i-1 : v,
                                            alongU:!panel.left,front:front,row:row)
                        result.append(WallTile(cell) { vertex($0,height:$1+Double(z-level)) })
                    }
                }
            }
        }
        return result
    }

    func wash(at z: Int) -> DepthWash {
        let pitch = r*Room.unit/2, rise = r*GlassFootprint.height
        return DepthWash(frontY:base.y+nearDepth*pitch-Double(z-level)*rise,pitch:pitch,rise:rise)
    }

    func drawFront(_ ctx: inout GraphicsContext, plan: Habitat, seed: UInt32, care: SurfaceCare,
                   hour: Int, glass: GlassOpacity, roofTiles: [WallTile], garden: WallGarden) {
        GlassArt.ceiling(exposed(plan,roof:true),origin:base,pixel:r*Room.pixel,seed:seed,
                         opacity:glass.ceiling,in:&ctx)
        WallTile.drawSurface(roofTiles,care:care,seed:seed,hour:hour,in:&ctx)
        for w in fronts {
            wall(w,&ctx,seed:~seed,opacity:glass.front,front:true)
            let panes = tiles(front:true,panels:[w])
            garden.draw(panes,in:&ctx)
            WallTile.drawSurface(panes,care:care,seed:seed,hour:hour,in:&ctx)
        }
    }

    func draw(_ ctx: inout GraphicsContext,plan: Habitat,seed: UInt32,care: SurfaceCare,hour: Int,
              glass: GlassOpacity, garden: WallGarden) {
        let floor = exposed(plan,roof:false)
        if !floor.isEmpty {
            var shadow = ctx
            shadow.clip(to:footprint,options:.inverse)
            for d in [3,6,9] {
                shadow.fill(floor.offsetBy(dx:0,dy:r*Room.pixel*CGFloat(d)),
                            with:.color(Color(rgb:0x184967).opacity(0.12*glass.floor)),style:paneStyle)
            }
        }
        let bounds = ctx.clipBoundingRect.insetBy(dx:-4,dy:-4)
        for w in walls {
            wall(w,&ctx,seed:seed,opacity:glass.back)
            let rearTiles = tiles(front:false,panels:[w]).filter { bounds.intersects($0.path.boundingRect) }
            for tile in rearTiles { tile.drawAlgae(care:care,seed:seed,hour:hour,in:&ctx) }
            garden.draw(rearTiles,in:&ctx)
        }
        guard !floor.isEmpty else { return }
        let pixel = r*Room.pixel
        FloorArt.glass(floor,seed:~seed,pixel:pixel,opacity:glass.floor,wash:wash(at:level),in:&ctx)
        let cells = care.floors.keys.filter { $0.level == level && $0.step == 0 }
        FloorArt.paint(cells,on:floor,pixel:pixel,care:care,seed:seed,in:&ctx,project:vertex)
        WallTile.drawRim(rimPath(on:floor),pixel:max(0.6,pixel),in:&ctx)
    }

    func wall(_ w: Panel,_ ctx: inout GraphicsContext,seed: UInt32,opacity: Double,front: Bool = false) {
        let panel = w.strip(0,height)
        let tint = wash(at:level)
        let depth = tint.bands(from:w.a.y,to:w.b.y)
        GlassArt.pane(panel,colors:GlassArt.palette(left:w.left),from:w.point(0.5,lightTop),
                      to:w.point(0.5,lightBottom),origin:base,pixel:r*Room.pixel,
                      seed:seed,opacity:opacity,in:&ctx) { pane in
            pane.fill(panel,with:.linearGradient(depth,startPoint:w.a,endPoint:CGPoint(x:w.b.x,y:w.a.y)),style:paneStyle)
            if front { drawSheen(w,in:&pane) }
        }
    }
}

/// Union the projected room volumes, not just the current room. Shared
/// openings stay continuous when a swimmer is halfway into the next room.
struct WaterSilhouette: Shape {
    let map: HabitatLens
    var center: CGPoint? = nil

    func path(in rect: CGRect) -> Path {
        var mask = Path()
        for site in map.plan.sections.keys {
            mask.addPath(polygon(map.lens(site).waterOutline))
        }
        guard let center else { return mask }
        return mask.offsetBy(dx:rect.midX-center.x,dy:rect.midY-center.y)
    }
}

/// Isometric contact shadows and the walk marker use whole rows of pixels.
struct PixelOval: View {
    let color: Color
    var rim: Color? = nil

    var body: some View {
        Canvas { ctx, size in
            let rows = rim == nil ? 5 : 9
            let pitch = size.height/CGFloat(rows)
            let columns = max(3,Int((size.width/pitch).rounded()))
            let dx = size.width/CGFloat(columns)
            var fill = Path(), border = Path()
            for row in 0..<rows {
                let v = (CGFloat(row)+0.5)*2/CGFloat(rows)-1
                let inset = (CGFloat(columns)*(1-sqrt(1-v*v))/2).rounded()*dx
                let line = CGRect(x:inset,y:CGFloat(row)*pitch,width:size.width-2*inset,height:pitch)
                border.addRect(line)
                if rim == nil { fill.addRect(line) }
                else if row > 0 && row < rows-1 { fill.addRect(line.insetBy(dx:2*dx,dy:0)) }
            }
            let style = FillStyle(antialiased:false)
            if let rim { ctx.fill(border,with:.color(rim),style:style) }
            ctx.fill(fill,with:.color(color),style:style)
        }
        .allowsHitTesting(false)
    }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
