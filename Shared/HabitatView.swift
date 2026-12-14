import SwiftUI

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

struct HabitatGlass: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed && sameView(lhs.map,rhs.map)
    }
    let map: HabitatLens
    let seed: UInt32
    var body: some View {
        Canvas { context, _ in
            let sites = map.plan.sites
            for section in map.glassSections() {
                section.draw(&context,plan:map.plan,seed:seed)
                for site in sites {
                    guard let room = map.plan.sections[site], room.level == section.level else { continue }
                    let lens = map.lens(site)
                    ReefArt.floor(room,plan:map.plan,seed:seed,pixel:lens.pixel,in:&context) {
                        lens.snapped(lens.project($0))
                    }
                }
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct FrontGlass: View, Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool { sameView(lhs.map,rhs.map) }
    let map: HabitatLens
    var body: some View {
        Canvas { context, _ in
            let sections = map.glassSections()
            for (i,section) in sections.enumerated() {
                // An inset upper room hides the back of the ledge beneath it.
                var roof = context
                if i+1 < sections.count {
                    roof.clip(to:sections[i+1].silhouette,options:.inverse)
                }
                section.drawRoof(&roof,map:map)
                section.drawFront(&context)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct RoomDrawing {
    struct Panel {
        let a, b: CGPoint
        var left: Bool { a.y > b.y }
        var depth: CGFloat { a.y + b.y }
        var length: CGFloat { abs(b.x - a.x) }
        func point(_ f: CGFloat, _ up: CGFloat) -> CGPoint {
            CGPoint(x:a.x+(b.x-a.x)*f,y:a.y+(b.y-a.y)*f-up)
        }
        func strip(_ low: CGFloat, _ high: CGFloat) -> Path {
            polygon([point(0,low),point(1,low),point(1,high),point(0,high)])
        }
    }
    let r: CGFloat
    let height: CGFloat
    let lightTop, lightBottom: CGFloat
    let footprint: Path
    let walls, fronts, recessedWalls: [Panel]
    let level, top: Int
    let base: CGPoint
    let ink = Color(rgb:0x203d50)

    init(map: HabitatLens, levels: ClosedRange<Int>, extent: ClosedRange<Int>) {
        let level = levels.lowerBound
        self.level = level
        top = levels.upperBound
        let origin = map.origin(for:level)
        let unit = map.radius
        let h = unit * GlassFootprint.height
        base = CGPoint(x:origin.x,y:origin.y+h/2)
        r = unit
        height = h*CGFloat(levels.count)
        // Keep one depth gradient even where a ledge changes wall width.
        lightTop = h*CGFloat(extent.upperBound-level+1)
        lightBottom = h*CGFloat(extent.lowerBound-level)
        var outline = Path()
        var panels: [Panel] = []
        // In a stepped plan, more than one rear edge can project into the
        // same screen column. Keep only the farthest one. Compare integer
        // grid coordinates before projecting so the cutaway is stable at any zoom.
        var rear: [Int:(index:Int,depth:Int)] = [:]
        var nearPanels: [Panel] = []
        var spans: [Range<Int>] = []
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
                let a = ring[first], b = ring[last]
                let x0 = a.u-a.v, x1 = b.u-b.v
                let slope = b.u > a.u ? 1 : -1
                let panel = Panel(a:points[first],b:points[last])
                if !back {
                    nearPanels.append(panel)
                    continue
                }
                for x in x0..<x1 {
                    let depth = 2*(a.u+a.v) + slope*(2*(x-x0)+1)
                    if depth < rear[x]?.depth ?? Int.max { rear[x] = (panels.count,depth) }
                }
                spans.append(x0..<x1)
                panels.append(panel)
            }
        }
        func rearPanels(outer: Bool) -> [Panel] {
            var result: [Panel] = []
            for (index,span) in spans.enumerated() {
                let panel = panels[index]
                func point(_ x: Int) -> CGPoint {
                    panel.point(CGFloat(x-span.lowerBound)/CGFloat(span.count),0)
                }
                var x = span.lowerBound
                while x < span.upperBound {
                    guard (rear[x]?.index == index) == outer else { x += 1; continue }
                    let start = x
                    repeat { x += 1 } while x < span.upperBound && (rear[x]?.index == index) == outer
                    result.append(Panel(a:point(start),b:point(x)))
                }
            }
            return result.sorted { $0.a.x < $1.a.x }
        }
        footprint = outline
        walls = rearPanels(outer:true)
        recessedWalls = rearPanels(outer:false)
        fronts = nearPanels.sorted { $0.depth < $1.depth }
    }

    var silhouette: Path {
        var path = footprint
        // Match the clockwise screen winding of the outer floor. Overlap
        // between stacked rooms must add water to the mask, never cancel it.
        for wall in walls { path.addPath(wall.strip(height,0)) }
        return path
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
        var path = Path()
        for ring in GlassFootprint(plan,level:side,subtracting:neighbor).loops {
            path.addLines(ring.map { CGPoint(x:base.x+r*$0.x,y:base.y+r*$0.y-lift) })
            path.closeSubpath()
        }
        return path
    }

    func drawRoof(_ ctx: inout GraphicsContext,map: HabitatLens) {
        let lid = exposed(map.plan,roof:true)
        guard !lid.isEmpty else { return }
        let box = lid.boundingRect
        ctx.fill(lid,with:.linearGradient(Gradient(colors:[
            Color(rgb:0xbefff6).opacity(0.32),.white.opacity(0.08),Color(rgb:0x75dfed).opacity(0.28)
        ]),startPoint:CGPoint(x:box.minX,y:box.minY),endPoint:CGPoint(x:box.maxX,y:box.maxY)))
        var light = ctx
        light.clip(to:lid)
        for (f,width) in [(0.26,0.12),(0.41,0.026),(0.71,0.054)] {
            let x = box.minX+box.width*f
            let slant = box.height*0.56
            let d = box.width*width
            light.fill(polygon([CGPoint(x:x,y:box.minY),CGPoint(x:x+d,y:box.minY),
                                CGPoint(x:x+d-slant,y:box.maxY),CGPoint(x:x-slant,y:box.maxY)]),
                       with:.color(.white.opacity(0.27)))
        }

        let rim = max(0.7,r*0.013)
        ctx.stroke(lid,with:.color(Color(rgb:0x175977)),style:StrokeStyle(lineWidth:rim*2.4,lineJoin:.round))
        ctx.stroke(lid,with:.color(Color(rgb:0x9af9f5)),style:StrokeStyle(lineWidth:rim*1.45,lineJoin:.round))
        ctx.stroke(lid.offsetBy(dx:0,dy:-rim*0.38),with:.color(.white),lineWidth:rim*0.55)
    }

    func drawFront(_ ctx: inout GraphicsContext) {
        for w in recessedWalls {
            ctx.fill(w.strip(0,height),with:.color(Color(rgb:0x1688a8).opacity(0.16)))
        }
        for w in fronts {
            let tint = Color(rgb:w.left ? 0x0866a5 : 0x10bbb9)
            let face = w.strip(0,height)
            ctx.fill(face,with:.linearGradient(Gradient(colors:[
                tint.opacity(0.38),tint.opacity(0.18),tint.opacity(0.25),tint.opacity(0.46)
            ]),startPoint:w.point(0.5,lightTop),endPoint:w.point(0.5,lightBottom)))
            var glass = ctx
            glass.clip(to:face)
            let steps = Int((w.length/(r*Room.unit)).rounded())
            let bays = max(1,(steps+2)/4)
            for i in 0..<bays {
                let f = CGFloat(i)/CGFloat(bays)
                let span = 1/CGFloat(bays)
                if i > 0 {
                    line(&glass,w.point(f,0),w.point(f,height),ink.opacity(0.45),0.010)
                    line(&glass,w.point(f,0),w.point(f,height),.white.opacity(0.8),0.005)
                }
                guard w.length*span > 0.18*r else { continue }
                // Paired cuts of light in pane coordinates follow the perspective.
                let anchor = f+span*(w.left ? 0.55 : 0.76)
                for (offset,width,alpha) in [(0.0,0.15,0.39),(0.225,0.05,0.62)] {
                    let x = anchor+offset*span
                    let shine = polygon([w.point(x,height),w.point(x+width*span,height),
                                         w.point(x+(width-0.58)*span,height*0.26),
                                         w.point(x-0.58*span,height*0.26)])
                    glass.fill(shine,with:.linearGradient(Gradient(colors:[.white.opacity(alpha),.clear]),
                               startPoint:w.point(x,height),endPoint:w.point(x-0.58*span,height*0.26)))
                }
            }
            let rail = max(0.65,r*0.011)
            ctx.fill(w.strip(0,rail*2.3),with:.color(Color(rgb:0x116081).opacity(0.75)))
            ctx.fill(w.strip(rail,rail*1.8),with:.color(Color(rgb:0xbafffa)))
            for f in [0.0,1.0] {
                let post = Path { $0.addLines([w.point(f,0),w.point(f,height)]) }
                ctx.stroke(post,with:.color(Color(rgb:0x175775).opacity(0.92)),lineWidth:rail*2.25)
                ctx.stroke(post,with:.color(Color(rgb:0xb7fff9)),lineWidth:rail*1.14)
            }
        }
    }

    func line(_ ctx: inout GraphicsContext,_ a: CGPoint,_ b: CGPoint,_ color: Color,_ width: CGFloat) {
        ctx.stroke(Path { $0.move(to:a); $0.addLine(to:b) },with:.color(color),
                   style:StrokeStyle(lineWidth:r*width,lineCap:.butt))
    }

    func draw(_ ctx: inout GraphicsContext,plan: Habitat,seed: UInt32) {
        let floor = exposed(plan,roof:false)
        if !floor.isEmpty {
            var shadow = ctx
            shadow.addFilter(.blur(radius:r*0.052))
            shadow.fill(floor.offsetBy(dx:0,dy:r*0.066),with:.color(Color(rgb:0x184967).opacity(0.24)))
        }
        for w in walls { wall(w, &ctx,seed:seed,floor:floor) }
        if !floor.isEmpty { glassFloor(floor,&ctx) }
    }
    func wall(_ w: Panel,_ ctx: inout GraphicsContext,seed: UInt32,floor: Path) {
        let pixel = r*Room.pixel
        func snap(_ pt: CGPoint) -> CGPoint {
            CGPoint(x:base.x+((pt.x-base.x)/pixel).rounded()*pixel,
                    y:base.y+((pt.y-base.y)/pixel).rounded()*pixel)
        }
        var rng = ReefRandom(seed,level,Int(((w.a.x-base.x)/pixel).rounded()),
                             Int(((w.a.y-base.y)/pixel).rounded()),w.left ? 1 : 0)
        let panel = w.strip(0,height)
        let palette = w.left ? [0xc9ffe4,0x60dbce,0x187a96] : [0x91efe6,0x34b3c8,0x164772]
        ctx.fill(panel,with:.linearGradient(Gradient(colors:palette.map { Color(rgb:$0) }),
                   startPoint:w.point(0.5,lightTop),endPoint:w.point(0.5,lightBottom)))
        var glass = ctx
        glass.clip(to:panel)
        // Resolve half-bay ties on the grid, before floating-point zoom can change the art.
        let steps = Int((w.length/(r*Room.unit)).rounded())
        let bays = max(1,(steps+Room.standard/2)/Room.standard)
        let span = w.length/CGFloat(bays)
        for bay in 0..<bays {
            let x = w.a.x + span*CGFloat(bay)
            let y = w.point(CGFloat(bay)/CGFloat(bays),height).y
            let light = 0.18+0.62*rng.fraction()
            let glow = w.point((CGFloat(bay)+light)/CGFloat(bays),height*0.79)
            glass.fill(panel,with:.radialGradient(Gradient(colors:[
                Color(rgb:rng.pick(2) == 0 ? 0xfff2ae : 0x90ffe7).opacity(lightTop > height ? 0.24 : 0.54),.clear]),
                center:glow,startRadius:0,endRadius:r*(0.32+0.45*rng.fraction())))
            for (start,width) in [(light,0.14+0.12*rng.fraction()),(light+0.3,0.046)] {
                let a = CGPoint(x:x+span*start,y:y-height*0.56)
                let b = CGPoint(x:a.x-height*0.85,y:y+height*1.61)
                let beam = polygon([a,CGPoint(x:a.x+span*width,y:a.y),CGPoint(x:b.x+span*width,y:b.y),b])
                glass.fill(beam,with:.linearGradient(Gradient(colors:[.white.opacity(0.42),.clear]),startPoint:a,endPoint:b))
            }
            let f = (CGFloat(bay)+0.5)/CGFloat(bays)
            if span > r*0.47 {
                let center = w.point(f,height*(0.49+0.11*rng.fraction()))
                switch rng.pick(5) {
                case 0: chart(&glass,center,left:w.left)
                case 1,2: porthole(&glass,center,left:w.left)
                default: break
                }
            }
            if span > 16*pixel {
                let side = rng.pick(2) == 0 ? 0.22 : 0.78
                let anchor = w.point((CGFloat(bay)+side)/CGFloat(bays),height-2*pixel)
                ReefArt.draw(8+rng.pick(2),at:snap(anchor),pixel:pixel,in:&glass)
                if rng.pick(3) == 0 {
                    let t = (CGFloat(bay)+1-side)/CGFloat(bays)
                    let cell = 10+rng.pick(2)
                    if floor.contains(w.point(t,-pixel)) {
                        ReefArt.draw(cell,at:snap(w.point(t,pixel)),pixel:pixel,in:&glass)
                    }
                }
            }
            if bay > 0 {
                let t = CGFloat(bay)/CGFloat(bays)
                line(&glass,w.point(t,0),w.point(t,height),ink.opacity(0.28),0.018)
                line(&glass,w.point(t,0),w.point(t,height),.white.opacity(0.6),0.007)
            }
        }
        ctx.fill(w.strip(height-r*0.055,height),with:.color(.white.opacity(0.24)))
        ctx.fill(w.strip(height-r*0.029,height),with:.color(Color(rgb:0x25768a)))
        ctx.fill(w.strip(height-r*0.021,height),with:.color(Color(rgb:0x91efe4)))
        ctx.fill(w.strip(height-r*0.010,height),with:.color(.white))
        for t in [0.0,1] {
            line(&ctx,w.point(t,0),w.point(t,height),Color(rgb:0x1f627b),0.017)
            line(&ctx,w.point(t,0),w.point(t,height),Color(rgb:0xaefff2),0.006)
        }
        line(&ctx,w.point(0,height),w.point(1,height),Color(rgb:0x2d6e83),0.008)
    }

    // Brass skylights are constructed in wall coordinates, so the rings,
    // schools of fish and bolt heads all follow the same 2:1 perspective.
    func porthole(_ ctx: inout GraphicsContext,_ center: CGPoint,left: Bool) {
        var c = ctx
        c.translateBy(x:center.x,y:center.y)
        let k = r/200
        c.concatenate(CGAffineTransform(a:left ? -k : k,b:k*0.5,c:0,d:k*1.15,tx:0,ty:0))
        func disk(_ radius: CGFloat) -> Path {
            Path(ellipseIn:CGRect(x:-radius,y:-radius,width:2*radius,height:2*radius))
        }
        c.fill(disk(32).offsetBy(dx:0,dy:4),with:.color(ink.opacity(0.25)))
        for (radius,hex) in [(32.0,0x224856),(30.0,0xbf7757),(28.0,0xffdc8a),(24.0,0x3a5663)] {
            c.fill(disk(radius),with:.color(Color(rgb:hex)))
        }
        c.fill(disk(22),with:.linearGradient(Gradient(colors:[Color(rgb:0x94f1de),Color(rgb:0x2493ab),Color(rgb:0x255480)]),
                                           startPoint:CGPoint(x:0,y:-22),endPoint:CGPoint(x:0,y:22)))
        for i in 0..<8 {
            let angle = Double(i)*Double.pi/4
            c.fill(disk(1.2).offsetBy(dx:26*cos(angle),dy:26*sin(angle)),with:.color(ink.opacity(0.68)))
        }
        for (x,y,s) in [(-4.0,-4.0,1.0),(6.0,6.0,0.68),(-8.0,10.0,0.4)] {
            var fish = c
            fish.translateBy(x:x,y:y)
            fish.scaleBy(x:s,y:s)
            let pixels = ["......aa.....","a...aaaaaaa..","aa.aaaaaaaaa.","aaaaaaaaaaaaa","aa.aaaaaaaaa.","a...aaaaaaa..",".......aa...."]
            for (j,row) in pixels.enumerated() {
                for (i,ch) in row.enumerated() where ch == "a" {
                    fish.fill(Path(CGRect(x:CGFloat(i-6)*1.3,y:CGFloat(j-3)*1.3,width:1.45,height:1.45)),
                              with:.color(Color(rgb:i == 9 && j == 2 ? 0x193c56 : s == 1 ? 0xffae71 : 0xffefbc)))
                }
            }
        }
        for (x,y) in [(10.0,-10.0),(12.0,-14.0),(-12.0,4.0)] {
            c.fill(disk(1.45).offsetBy(dx:x,dy:y),with:.color(.white.opacity(0.85)))
        }
    }

    // A little island chart on the right wall. Draw in local wall pixels.
    func chart(_ context: inout GraphicsContext, _ center: CGPoint, left: Bool) {
        var c = context
        c.translateBy(x:center.x,y:center.y)
        let k = r/100
        c.concatenate(CGAffineTransform(a:k,b:left ? -k/2 : k/2,c:0,d:k,tx:0,ty:0))
        func block(_ x:Int,_ y:Int,_ width:Int,_ height:Int,_ rgb:Int) {
            c.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(Color(rgb:rgb)))
        }
        block(-21,-13,44,32,0x41838b)
        block(-22,-16,44,33,0x253849)
        block(-21,-15,42,31,0xbd7752)
        block(-21,-15,42,1,0xffdd92)
        block(-21,-15,1,31,0xffbe75)
        block(-20,-14,40,29,0x61495a)
        block(-19,-13,38,27,0xffefc1)
        block(-17,-11,34,23,0x4c9ba8)
        let islands = [
            "     ++                 ++        ",
            "  +++++++             ++++++      ",
            " +++##++++         +++++##++++    ",
            "  +###++          +++#######+++   ",
            "  ++##++++         +++++##+++     ",
            "    +++++++            +++++      ",
            "       ++++++            ++       ",
            "        +##+++                    ",
            "        +++++                     ",
            "          ++                      ",
            "                   ++             ",
            "                  ++++     ++     ",
            "              ++  +##+++  ++++    ",
            "            +++++++###++++++      ",
            "             ++##++++#+++         ",
            "              +++++  ++++         ",
            "                 ++               "
        ]
        for (j,row) in islands.enumerated() {
            for (i,ch) in row.enumerated() where ch != " " {
                block(i-17,j-9,1,1,ch == "#" ? 0x6fa378 : 0xf8d488)
            }
        }
        for (x,y) in [(-4,-4),(-2,-3),(0,-2),(2,-1),(4,0),(6,0),(8,-1),(10,-2)] {
            block(x,y,1,1,0xfff5c9)
        }
        for d in -1...1 {
            block(12+d,-3+d,1,1,0xff805f)
            block(12+d,-3-d,1,1,0xff805f)
        }
        block(-13,1,1,8,0xfff2c0)
        block(-16,5,7,1,0xfff2c0)
        block(-14,4,3,3,0xfff2c0)
        block(-13,5,1,1,0xbc6650)
        block(6,9,9,1,0xfff0c2)
    }

    func glassFloor(_ floor: Path,_ ctx: inout GraphicsContext) {
        let box = floor.boundingRect
        let thickness = r*0.062
        // Offset the entire outline for the polished lower lip. Unlike a
        // stack of individually stroked panels this has no exposed end caps.
        let underside = floor.offsetBy(dx:0,dy:thickness)
        let rim = StrokeStyle(lineWidth:max(0.55,r*0.007),lineJoin:.round)
        ctx.fill(underside,with:.color(Color(rgb:0x1d526f)))
        ctx.stroke(underside,with:.color(Color(rgb:0x113e5f)),style:rim)
        ctx.fill(floor.offsetBy(dx:0,dy:thickness*0.72),with:.color(Color(rgb:0x59ebdb)))
        ctx.fill(floor.offsetBy(dx:0,dy:thickness*0.48),with:.color(Color(rgb:0x227e9f)))
        ctx.fill(floor.offsetBy(dx:0,dy:thickness*0.18),with:.color(Color(rgb:0xaaeff1)))

        // One backing layer keeps the hidden walls and the underside out of
        // the glass. Reflections are continuous across every shared edge.
        var surface = ctx
        surface.clip(to:floor)
        let top = CGPoint(x:box.midX,y:box.minY)
        let bottom = CGPoint(x:box.midX,y:box.maxY)
        surface.fill(floor,with:.linearGradient(Gradient(colors:[
            Color(rgb:0x479fc2),Color(rgb:0x9ae7e3),Color(rgb:0x71cdda)
        ]),startPoint:top,endPoint:bottom))
        // Faint seams under the glass span the whole floor. Anchor them to
        // the world grid so adding an offset room never shifts the pattern.
        let step = Room.unit*r
        if step > 5 {
            let y = base.y
            var tiles = Path()
            for slope in [-0.5,0.5] {
                let a = (box.minX-base.x)*slope, b = (box.maxX-base.x)*slope
                let first = Int(((box.minY-y-max(a,b))/(2*step)).rounded(.down))
                let last = Int(((box.maxY-y-min(a,b))/(2*step)).rounded(.up))
                for i in first...last {
                    let offset = y+CGFloat(i)*step*2
                    tiles.move(to:CGPoint(x:box.minX,y:offset+a))
                    tiles.addLine(to:CGPoint(x:box.maxX,y:offset+b))
                }
            }
            surface.stroke(tiles,with:.color(.white.opacity(0.22)),lineWidth:r*0.005)
        }
        var coast = Path()
        for wall in walls {
            coast.move(to:wall.a)
            coast.addLine(to:wall.b)
        }
        surface.drawLayer { shade in
            shade.addFilter(.blur(radius:r*0.067))
            shade.stroke(coast,with:.color(Color(rgb:0x175f81).opacity(0.54)),
                         style:StrokeStyle(lineWidth:r*0.2,lineCap:.round))
        }
        let shine = GraphicsContext.Shading.linearGradient(
            Gradient(colors:[.white.opacity(0.05),.white.opacity(0.31),.white.opacity(0.10)]),
            startPoint:top,endPoint:bottom)
        for (f,width) in [(0.04,0.115),(0.18,0.024),(0.47,0.055),(0.73,0.13),(0.88,0.022)] {
            let x = box.minX+box.width*f
            let a = CGPoint(x:x+box.height*0.39,y:box.minY)
            let b = CGPoint(x:x-box.height*0.39,y:box.maxY)
            let d = box.width*width
            surface.fill(polygon([a,CGPoint(x:a.x+d,y:a.y),CGPoint(x:b.x+d,y:b.y),b]),with:shine)
        }
        surface.stroke(floor,with:.color(Color.white.opacity(0.84)),
                       style:StrokeStyle(lineWidth:r*0.029,lineJoin:.round))
        ctx.stroke(floor,with:.color(Color(rgb:0x488fa4).opacity(0.66)),style:rim)
    }
}

/// Animated bubbles use the same cutaway as the static scene. Scenery in
/// a lower room must not appear in the open space beneath a higher ledge.
struct WaterSilhouette: Shape {
    let map: HabitatLens
    func path(in rect: CGRect) -> Path {
        var mask = Path()
        for room in map.glassSections() { mask.addPath(room.silhouette) }
        return mask
    }
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in p.addLines(points); p.closeSubpath() }
}
