import Foundation

extension GlassFootprint {
    /// A patch closing a hole at 0% is part of the ledge around it. Build
    /// one contour so both drawing and occlusion see the same opening.
    init(floor plan: Habitat, level: Int) {
        var tiles = plan.floors.filter { $0.level == level && $0.step == 0 }
        guard !tiles.isEmpty else {
            self.init(plan,level:level,subtracting:level-1)
            return
        }
        for room in plan.sections.values where room.level == level {
            for u in room.u..<room.u+room.side {
                for v in room.v..<room.v+room.side {
                    let center = CGPoint(x:Double(u)+0.5,y:Double(v)+0.5)
                    if plan.hasFloor(in:room,at:room.floorPoint(center)) {
                        tiles.insert(FloorCell(level:level,step:0,u:u,v:v))
                    }
                }
            }
        }
        self.init(cells:tiles)
    }
}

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

    static func scatter(in room: Room, seed: UInt32, plan: Habitat) -> [Self] {
        scatter(in:room,seed:seed).filter { plan.hasFloor(in:room,at:$0.point) }
    }

    static func scatter(in room: Room, seed: UInt32) -> [Self] {
        var rng = ReefRandom(seed,room.level,room.u,room.v,room.side)
        let small = room.side < 6
        var details: [Self] = []
        // Keep the original draws, including skipped plants, so existing
        // stones, shells and stars stay in place. Placed props are separate.
        func place(_ cell: Int, _ u: Double, _ v: Double) {
            guard (0...3).contains(cell) || cell == 12 || cell == 15 else { return }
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

/// Coverage is stored per square, but a colony has soft, irregular edges.
/// Generate in surface coordinates so it stays attached during zoom and pan.
struct AlgaePatch {
    static let side = 12
    // The top catches the light. The shadow side stays cooler so even a
    // completely overgrown tank retains its corners and stepped silhouette.
    private static let sun = [0x498a6a,0x61a369,0x7ab760,0x9bcc66,0xb9df77,0xd8ed96]
    private static let jade = [0x316f60,0x398660,0x529e63,0x6fb864,0x96d067,0xc2e382]
    private static let shade = [0x214f53,0x286555,0x327d5b,0x499557,0x6eb05b,0x95ce70]
    let amount: Double
    private let left, right, bottom, top: Double

    init?(_ cell: WallCell, care: SurfaceCare, seed: UInt32, hour: Int) {
        func growth(_ dx: Int, _ dy: Int) -> Double {
            care.algae(cell.neighbor(dx:dx,dy:dy),seed:seed,hour:hour)
        }
        amount = care.algae(cell,seed:seed,hour:hour)
        // A deliberate clean stays clear even beside thick growth.
        if amount == 0, care.walls[cell] != nil { return nil }
        left = growth(-1,0)
        right = growth(1,0)
        bottom = growth(0,-1)
        top = growth(0,1)
        if max(amount,left,right,bottom,top) == 0 { return nil }
    }

    func pixels(_ cell: WallCell, seed: UInt32) -> [UInt8] {
        let n = Self.side
        let palette = cell.isCeiling ? Self.sun : cell.alongU ? Self.jade : Self.shade
        // Interpolate coarse noise across common corners. Small highlights
        // sit on top of larger clusters, with the same seed at every density.
        var noise: [Double] = []
        for y in 0...3 {
            for x in 0...3 {
                let origin = cell.neighbor(dx:x/3,dy:y/3)
                var rng = ReefRandom(seed,origin.level,origin.u,origin.v,origin.row,
                                     origin.alongU ? 1 : 0,cell.isCeiling ? 1 : 0,x%3,y%3)
                noise.append(rng.fraction())
            }
        }
        var grain = ReefRandom(seed,cell.level,cell.u,cell.v,cell.row,47)
        var bytes: [UInt8] = []
        bytes.reserveCapacity(n*n*4)
        for y in 0..<n {
            for x in 0..<n {
                let index = y/4*4 + x/4
                let fx = (Double(x%4)+0.5)/4, fy = (Double(y%4)+0.5)/4
                let low = noise[index]*(1-fx)+noise[index+1]*fx
                let high = noise[index+4]*(1-fx)+noise[index+5]*fx
                let value = low*(1-fy)+high*fy+(grain.fraction()-0.5)*0.24
                let ink = palette[min(5,max(0,Int(value*6-0.35)))]
                func blend(_ distance: Int, _ neighbor: Double) -> Double {
                    let edge = max(0,0.46-Double(distance)*0.125)
                    return (neighbor-amount)*edge
                }
                let across = blend(x,left)+blend(n-1-x,right)
                let along = blend(y,bottom)+blend(n-1-y,top)
                let g = min(1,max(0,amount+across+along))
                let density = min(1,max(0,g+(value-0.5)*2*g*(1-g)))
                let opacity = amount == 1 ? 1 : density*density*(3-2*density)
                bytes.append(UInt8(ink >> 16))
                bytes.append(UInt8((ink >> 8) & 255))
                bytes.append(UInt8(ink & 255))
                bytes.append(UInt8((opacity*255).rounded()))
            }
        }
        return bytes
    }
}

/// One paint sample and its eight neighbors on the same floor plane. The
/// texture stays in world coordinates as a camera moves or another room joins.
struct FloorPatch {
    static let side = 12
    let amount: Double
    private let samples: [FloorFinish?]

    init?(_ cell: FloorCell, care: SurfaceCare) {
        guard let center = care.floors[cell], center.material != .bare, center.coverage > 0 else { return nil }
        amount = center.coverage
        var grid: [FloorFinish?] = []
        for dv in -1...1 {
            for du in -1...1 {
                let key = FloorCell(level:cell.level,step:cell.step,u:cell.u+du,v:cell.v+dv)
                grid.append(care.floors[key])
            }
        }
        samples = grid
    }

    /// A 4-pixel lattice with one extra ring lets tufts cross patch edges.
    /// Index the centers in world space, including rooms at negative offsets.
    private struct Center {
        let x, y, scale, tone: Double

        init(_ cell: FloorCell, u: Int, v: Int, seed: UInt32) {
            var random = ReefRandom(seed,cell.level,cell.step,cell.u*3+u,cell.v*3+v)
            x = Double(4*u)+0.75+random.fraction()*2.5
            y = Double(4*v)+0.75+random.fraction()*2.5
            scale = 0.84+random.fraction()*0.32
            tone = random.fraction()-0.5
        }
    }

    private struct Grain {
        let radius, gap, light, tone: Double

        init(x: Int, y: Int, centers: [Center]) {
            var first = Double.infinity, second = Double.infinity
            var nearest = centers[0]
            for v in 0...2 {
                let row = (y/4+v)*5+x/4
                for u in 0...2 {
                    let c = centers[row+u]
                    let dx = Double(x)+0.5-c.x, dy = Double(y)+0.5-c.y
                    let distance = (dx*dx+dy*dy)*c.scale*c.scale
                    if distance < first {
                        second = first
                        first = distance
                        nearest = c
                    } else if distance < second { second = distance }
                }
            }
            radius = first.squareRoot()
            gap = second.squareRoot()-radius
            // In the isometric projection the upper-left light is mostly
            // aligned with the negative u axis.
            light = (nearest.x-Double(x)-0.5)*0.86 + (nearest.y-Double(y)-0.5)*0.4
            tone = nearest.tone
        }

        func shade(_ material: FloorMaterial, noise: Double) -> Double {
            switch material {
            case .pebbles:
                // Quiet sand fills the spaces between the raised stones.
                return -0.10 + tone*0.14 + noise*0.18
            case .moss:
                let fleck = noise > 0.35 ? 0.22 : noise < -0.35 ? -0.14 : 0
                let dome = radius < 1.45 ? 0.13 : gap < 0.56 ? -0.21 : 0
                return dome + fleck + tone*0.23 + light*0.05
            case .grass:
                // A quiet mat of roots beneath the animated blades.
                return -0.16 + tone*0.22 + (noise > 0.34 ? 0.24 : noise*0.18)
            case .bare: return 0
            }
        }
    }

    func pixels(_ cell: FloorCell, seed: UInt32) -> [UInt8] {
        let n = Self.side
        var rng = ReefRandom(seed,cell.level,cell.step,cell.u,cell.v)
        var centers: [Center] = []
        for v in -1...3 {
            for u in -1...3 { centers.append(Center(cell,u:u,v:v,seed:seed)) }
        }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(n*n*4)
        for y in 0..<n {
            for x in 0..<n {
                let jitter = rng.fraction()-0.5
                let grain = Grain(x:x,y:y,centers:centers)
                let dx = x < n/2 ? -1 : 1, dy = y < n/2 ? -3 : 3
                // Bilinear interpolation near shared edges. Feather faster
                // against clear glass so a brush dab has no square outline.
                func weight(_ p: Int, _ offset: Int) -> Double {
                    let t = max(0,1-(Double(min(p,n-1-p))+0.5)/5)
                    let neighbor = samples[4+offset]?.coverage ?? 0
                    return t*t*(3-2*t)*(neighbor > 0 ? 0.5 : 0.94)
                }
                let u = weight(x,dx), v = weight(y,dy)
                var alpha = 0.0, rgb = SIMD3<Double>.zero
                func add(_ index: Int, _ fraction: Double) {
                    guard fraction > 0, let finish = samples[index], finish.coverage > 0 else { return }
                    let w = finish.coverage*fraction
                    let ink = finish.rgb
                    let color = SIMD3(Double((ink >> 16)&255),Double((ink >> 8)&255),Double(ink&255))
                    let tint = grain.shade(finish.material,noise:jitter)
                    let target = tint > 0 ? SIMD3<Double>(255,248,204) : SIMD3<Double>(23,43,63)
                    rgb += (color+(target-color)*abs(tint))*w
                    alpha += w
                }
                add(4,(1-u)*(1-v))
                add(4+dx,u*(1-v))
                add(4+dy,v*(1-u))
                if (samples[4+dx]?.coverage ?? 0) > 0 && (samples[4+dy]?.coverage ?? 0) > 0 {
                    add(4+dx+dy,u*v)
                }
                rgb /= max(0.0001,alpha)
                let opacity = alpha + (jitter*0.32+grain.tone*0.56)*alpha*(1-alpha)
                for channel in [rgb.x,rgb.y,rgb.z,255*opacity] {
                    bytes.append(UInt8(clamping:Int(channel.rounded())))
                }
            }
        }
        return bytes
    }
}

/// Stone bases lie on the floor. The little rounded profiles face the
/// camera, so projecting a diamond never shears a stone into a brick.
struct FloorPebble: Equatable {
    let u, v, shape, tone: Int
    static let side = 8
    // Top light, body, cool shaded edge, and a translucent contact shadow.
    static let forms = [
        ["HB","DS"],
        [".H.","LBD",".SS"],
        [".HL.","LBBM",".MDS"],
        ["..LL.",".HLBM","LBMMD",".DDSS"],
        [".HLL.","LBBBM",".MMDS"],
        ["..LL..",".HLBBM","LBBBMD",".MMDD.","..SSSS"],
        [".HLLL..","LBBBBM.",".BMMMMD","..DDDSS"],
        ["..LLL...",".HHLLBM.","LBBBBBBM","MBBBMMMD",".MMDDDD.","..SSSSSS"]
    ]
    var width: Int { Self.forms[shape][0].count }
    var height: Int { Self.forms[shape].count }

    static func scatter(_ cell: FloorCell, seed: UInt32) -> [Self] {
        var rng = ReefRandom(seed,cell.level,cell.step,cell.u,cell.v,81)
        var stones: [Self] = []
        // Set a couple of broad stones first. Slip smaller chips into gaps.
        for i in 0..<(7+rng.pick(4)) {
            let shape = i < 2 ? 4+rng.pick(4) : i < 5 ? 1+rng.pick(5) : rng.pick(3)
            let tone = rng.pick(7)
            for _ in 0..<8 {
                let p = Self(u:1+rng.pick(11),v:1+rng.pick(11),shape:shape,tone:tone)
                let crowding = stones.contains { q in
                    let du = p.u-q.u, dv = p.v-q.v
                    let dx = Double(du-dv)*2/Double(p.width+q.width)
                    let dy = Double(du+dv)/Double(p.height+q.height)
                    return dx*dx+dy*dy < 0.64
                }
                if !crowding { stones.append(p); break }
            }
        }
        return stones.sorted { $0.u+$0.v < $1.u+$1.v }
    }

    func pixels(rgb: Int) -> [UInt8] {
        let base = SIMD3(Double((rgb>>16)&255),Double((rgb>>8)&255),Double(rgb&255))
        let sun = SIMD3<Double>(255,247,212), shade = SIMD3<Double>(42,49,73)
        let minerals: [SIMD3<Double>] = [shade, SIMD3(86,93,118), SIMD3(129,89,86), base,
                                          SIMD3(255,185,134), SIMD3(197,222,225), sun]
        let body = base + (minerals[tone]-base)*0.38
        var bytes = [UInt8](repeating:0,count:Self.side*Self.side*4)
        for (y,row) in Self.forms[shape].enumerated() {
            for (x,mark) in row.enumerated() {
                let ink: SIMD3<Double>
                switch mark {
                case "H": ink = body+(sun-body)*0.79
                case "L": ink = body+(sun-body)*0.36
                case "B": ink = body
                case "M": ink = body+(shade-body)*0.29
                case "D": ink = body+(shade-body)*0.56
                case "S": ink = shade
                default: continue
                }
                let index = (y*Self.side+x)*4
                for c in 0..<3 { bytes[index+c] = UInt8(ink[c].rounded()) }
                bytes[index+3] = mark == "S" ? 83 : 255
            }
        }
        return bytes
    }
}

/// Local wall pixels. A runner follows the glass slope, but a leaf keeps
/// its rounded silhouette. Age reveals nodes on the same seeded plant.
struct WallPlantArt {
    struct Pixel: Equatable {
        let x, y, rgb: Int
    }
    let pixels: [Pixel]

    private static let jade = [0x397767,0x41876b,0x5aa579,0x75c58a,0xabe598,0xe2f8b0]
    private static let mint = [0x468473,0x509579,0x69b88a,0x87d598,0xbde99c,0xf1ffc0]
    private static let moss = [0x356957,0x41845e,0x68a756,0x90c959,0xb6e669,0xe0f786]
    private static let flower = [0xba716d,0xe77c77,0xffad91,0xffd6b1,0xffbf40,0xfff4a6]
    private static let coin = ["..000..",".04430.","0454330","0343320","0233220",".01210.","..000.."]
    private static let bud = [".00.","0530","0420",".00."]
    private static let heart = [
        "..000...000..",".04540.04440.","0454440444430","0444443444430",
        "0444433343330","0333332333320",".03333233320.",".02333233220.",
        "..022212220..","....02120....",".....010....."
    ]
    private static let bloom = [
        "...00...","..0330..","00232000","03244230",
        "02155220",".023320.",".030030.",".00..00."
    ]
    private static let pillow = [
        ".....33333.....","...334455433...","..34554445443..",
        ".3444334443432.","234443333343332","343332323233322",
        "233232221222121","122212111111211",".1111110011110.",
        "..00110..0000..","....00........."
    ]

    init(_ plant: WallPlant, at cell: WallCell, seed: UInt32, hour: Int, perimeter: WallPerimeter? = nil) {
        let age = Int((plant.growth(at:hour)*24).rounded())
        let sign = cell.row < WallCell.rows/2 ? -1 : 1
        let slope = cell.alongU ? 1 : -1
        // Unfold the real corner before stamping the leaf. Each column's
        // glass height is shared by every pixel and every branch on it.
        var drops: [Int:Int] = [:]
        func drop(_ x: Int) -> Int {
            if let d = drops[x] { return d }
            let d = perimeter?.drop(from:cell,x:x) ?? slope*Int(floor(Double(x)/2))
            drops[x] = d
            return d
        }
        var random = ReefRandom(seed,cell.level,cell.u,cell.v,cell.row,cell.alongU ? 1 : 0,cell.front ? 1 : 0)
        let side = random.pick(2) == 0 ? 1 : -1
        // Keep a single color per location when stems pass behind leaves.
        var raster: [Int:Pixel] = [:]
        func place(_ x: Int, _ y: Int, _ rgb: Int) {
            raster[y*128+x] = Pixel(x:x,y:y,rgb:rgb)
        }
        func stamp(_ rows: [String], _ ink: [Int], _ x: Int, _ y: Int, turn: Int = 0) {
            let anchorY = y+drop(x)
            for (r,row) in rows.enumerated() {
                for (c,k) in row.utf8.enumerated() where k != 46 {
                    var dx = c-row.utf8.count/2, dy = r-rows.count/2
                    for _ in 0..<turn { (dx,dy) = (-dy,dx) }
                    place(x+dx,anchorY+dy-drop(x+dx),ink[Int(k)-48])
                }
            }
        }
        func stem(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
            let n = max(1,abs(x1-x0),abs(y1-y0))
            for i in 0...n {
                let x = x0+(x1-x0)*i/n, y = y0+(y1-y0)*i/n
                place(x,y,Self.jade[0])
                place(x,y+1,Self.jade[2])
            }
        }
        place(0,0,Self.jade[0])
        switch plant.species {
        case .pearlVines:
            // A horizontal runner sends out one long and two shorter
            // trailing vines. Their tips advance between pairs of leaves.
            for (branch,start,length) in [(0,0,40+random.pick(6)),(1,6,19+random.pick(7)),(2,12,12+random.pick(6))] {
                let x = [0,side*15,-side*13][branch]
                let phase = random.fraction()*3
                guard age >= start else { continue }
                let reach = 6+(length-6)*(age-start)/(24-start)
                func bend(_ d: Int) -> Int {
                    x+Int(((sin(Double(d)*0.17+phase)-sin(phase))*2.4).rounded())
                }
                stem(0,0,x,sign*2)
                if branch > 0 { stamp(Self.coin,Self.jade,x/2,sign*2) }
                for d in 0..<reach {
                    stem(bend(d),sign*(d+2),bend(d+1),sign*(d+3))
                }
                for d in stride(from:1,through:reach,by:4) {
                    let dir = (d/4+branch)%2 == 0 ? side : -side
                    let ink = dir == side ? Self.mint : Self.jade
                    stamp(Self.coin,ink,bend(d)+dir*3,sign*(d+2))
                }
                let tip = sign*(reach+3)
                stamp(Self.bud,Self.mint,bend(reach),tip)
                if age >= 20+branch {
                    place(bend(reach)+1,tip+sign*2,0xfff39b)
                    place(bend(reach),tip+sign*3,0xffd672)
                }
            }
        case .mossLedges:
            // A cushion grows several scallops along each side. Keep the
            // neighboring crowns close even across a reversal of slope.
            for (start,dx,dy) in [(0,0,0),(3,6,2),(6,-6,2),(10,1,5),(14,13,3),(18,-14,4),(22,-7,7)] {
                let x = side*(dx+random.pick(3)-1)
                let y = sign*(dy+random.pick(2)+2)-drop(x)/3
                guard age >= start else { continue }
                if start == 0 { stem(0,0,x,y) }
                if age-start < 2 {
                    stamp(Self.coin,Self.moss,x,y)
                } else {
                    stamp(Self.pillow,Self.moss,x,y)
                }
            }
        case .waterClover:
            // Broad, notched leaves unfold around each node. New fans
            // form to either side before the first peach bloom opens.
            for (start,dx) in [(0,0),(6,13),(12,-13)] {
                let x = side*(dx+random.pick(3)-1)
                let y = sign*(dx == 0 ? 6 : 10+random.pick(6))
                guard age >= start else { continue }
                stem(0,0,x,y)
                let ink = dx > 0 ? Self.jade : Self.mint
                let offsets = [(0,-6),(6,0),(0,6),(-6,0)]
                for (i,t) in [1,3,0,2].enumerated() where age-start >= 2*i {
                    let (a,b) = offsets[t]
                    let cy = y+b+drop(x)-drop(x+a)
                    let young = age-start < 2*i+2
                    if young { stem(x,y,x+a,cy) }
                    stamp(young ? Self.coin : Self.heart,ink,x+a,cy,turn:t)
                }
                place(x,y,Self.jade[1])
                if age >= 18+start {
                    stem(x,y,x+2,y-5)
                    stamp(Self.bloom,Self.flower,x+2,y-6)
                }
            }
        }
        pixels = raster.keys.sorted().compactMap { raster[$0] }
    }
}

#if canImport(UIKit)
import SwiftUI

struct WallPlantBadge: View {
    let species: WallSpecies

    var body: some View {
        Canvas { ctx,size in
            let cell = WallCell(level:0,u:0,v:0,alongU:true,front:false,row:6)
            let plant = WallPlant(species:species,plantedHour:0)
            let art = WallPlantArt(plant,at:cell,seed:58,hour:24)
            var paths: [Int:Path] = [:]
            var box = CGRect.null
            for p in art.pixels {
                let rect = CGRect(x:p.x,y:p.y+Int(floor(Double(p.x)/2)),width:1,height:1)
                box = box.union(rect)
                paths[p.rgb,default:Path()].addRect(rect)
            }
            let unit = min(size.width/box.width,size.height/box.height)
            ctx.translateBy(x:size.width/2-box.midX*unit,y:size.height/2-box.midY*unit)
            ctx.scaleBy(x:unit,y:unit)
            for (rgb,path) in paths {
                ctx.fill(path,with:.color(Color(rgb:rgb)),style:FillStyle(antialiased:false))
            }
        }.accessibilityHidden(true)
    }
}

private extension AlgaePatch {
    func image(_ cell: WallCell, seed: UInt32) -> CGImage? {
        let location = "\(seed):\(cell.level):\(cell.u):\(cell.v):\(cell.row):\(cell.alongU):\(cell.isCeiling)"
        let key = "\(location):\(amount.bitPattern):\(left.bitPattern):\(right.bitPattern):\(bottom.bitPattern):\(top.bitPattern)" as NSString
        return SurfacePixels.image(key,side:Self.side) { pixels(cell,seed:seed) }
    }
}

private extension FloorPatch {
    func image(_ cell: FloorCell, seed: UInt32) -> CGImage? {
        var key = "floor:\(seed):\(cell.level):\(cell.step):\(cell.u):\(cell.v)"
        for sample in samples {
            if let sample {
                key += ":\(sample.material.rawValue),\(sample.rgb),\(sample.coverage.bitPattern)"
            } else { key += ":-" }
        }
        return SurfacePixels.image(key as NSString,side:Self.side) { pixels(cell,seed:seed) }
    }
}

private enum SurfacePixels {
    // Panning, repainting another square and zooming don't change the art.
    // NSCache can evict unused tiles under memory pressure in the widget.
    static let images: NSCache<NSString,CGImage> = {
        let cache = NSCache<NSString,CGImage>()
        cache.countLimit = 1536
        return cache
    }()

    static func image(_ key: NSString, side n: Int, pixels: () -> [UInt8]) -> CGImage? {
        if let cached = images.object(forKey:key) { return cached }
        guard let data = CGDataProvider(data:Data(pixels()) as CFData),
              let bitmap = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                                   space:CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                                   provider:data,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else { return nil }
        images.setObject(bitmap,forKey:key)
        return bitmap
    }
}

extension WallTile {
    func drawAlgae(care: SurfaceCare, seed: UInt32, hour: Int, in context: inout GraphicsContext) {
        guard !path.isEmpty, let patch = AlgaePatch(cell,care:care,seed:seed,hour:hour) else { return }
        let transform = CGAffineTransform(a:b.x-a.x,b:b.y-a.y,c:c.x-a.x,d:c.y-a.y,tx:a.x,ty:a.y)
        guard abs(transform.a*transform.d-transform.b*transform.c) > 0.001 else { return }
        guard let bitmap = patch.image(cell,seed:seed) else { return }
        var pane = context
        let solid = FillStyle(antialiased:false)
        // Keep mature glass opaque right up to its sloping pixel edges.
        if patch.amount == 1 { pane.fill(path,with:.color(Color(rgb:0x326957)),style:solid) }
        pane.clip(to:path,style:solid)
        pane.concatenate(transform)
        pane.draw(Image(decorative:bitmap,scale:1).interpolation(.none),in:CGRect(x:0,y:0,width:1,height:1))
    }
}

enum ReefArt {
    private static let cells: [UIImage] = {
        guard let sheet = UIImage(named:"Reef")?.cgImage, sheet.width == 128, sheet.height == 128 else { return [] }
        return (0..<16).map { i in
            let rect = CGRect(x:i%4*32,y:i/4*32,width:32,height:32)
            return UIImage(cgImage:sheet.cropping(to:rect)!)
        }
    }()

    static func image(_ cell: Int) -> Image {
        guard cells.indices.contains(cell) else { return Image(uiImage:UIImage()) }
        return Image(uiImage:cells[cell])
    }

    static func floor(_ room: Room, plan: Habitat, care: SurfaceCare?, seed: UInt32, pixel: Double, in ctx: inout GraphicsContext,
                      project: (TankPoint) -> CGPoint) {
        // Only the contact shadows belong in the backdrop. The stones and
        // shells themselves share the depth order with Pip and furniture.
        for detail in ReefDetail.scatter(in:room,seed:seed,plan:plan) {
            let alpha = care?.floors[FloorCell(room:room,point:detail.point)]?.reefOpacity ?? 1
            guard alpha > 0 else { continue }
            let a = project(detail.point)
            var shadow = Path()
            shadow.addRect(CGRect(x:a.x-3*pixel,y:a.y-pixel,width:6*pixel,height:3*pixel))
            shadow.addRect(CGRect(x:a.x-4*pixel,y:a.y,width:8*pixel,height:pixel))
            ctx.fill(shadow,with:.color(Color(rgb:0x135679).opacity(0.16*alpha)),style:FillStyle(antialiased:false))
        }
    }

    /// Draw once over the completed sand layer. The floor mask uses just
    /// the underlying carpet, keeping the silhouettes of lower sprites intact.
    static func pebbles(_ cell: FloorCell, care: SurfaceCare, seed: UInt32, pixel: CGFloat,
                        in ctx: inout GraphicsContext, project: (GlassFootprint.Vertex,Double) -> CGPoint) {
        guard let finish = care.floors[cell], finish.material == .pebbles, finish.coverage > 0, pixel > 0,
              ctx.clipBoundingRect.insetBy(dx:-8*pixel,dy:-8*pixel)
                .intersects(FloorArt.diamond(cell,project:project).boundingRect) else { return }
        let a = project(.init(u:cell.u,v:cell.v),cell.height)
        let b = project(.init(u:cell.u+1,v:cell.v),cell.height)
        let c = project(.init(u:cell.u,v:cell.v+1),cell.height)
        let side = CGFloat(FloorPebble.side)*pixel
        var stones = ctx
        stones.opacity *= finish.coverage
        for p in FloorPebble.scatter(cell,seed:seed) {
            let key = "stone:\(p.shape):\(p.tone):\(finish.rgb)" as NSString
            guard let bitmap = SurfacePixels.image(key,side:FloorPebble.side,pixels:{ p.pixels(rgb:finish.rgb) }) else { continue }
            let u = CGFloat(p.u)/12, v = CGFloat(p.v)/12
            let x = ((b.x-a.x)*u+(c.x-a.x)*v)/pixel
            let y = ((b.y-a.y)*u+(c.y-a.y)*v)/pixel
            // Break half-pixel ties consistently at fractional camera zoom.
            let rect = CGRect(x:a.x+((x+1e-8).rounded()-CGFloat(p.width/2))*pixel,
                              y:a.y+((y+1e-8).rounded()-CGFloat(p.height-1))*pixel,width:side,height:side)
            stones.draw(Image(decorative:bitmap,scale:1).interpolation(.none),in:rect)
        }
    }

    /// Draw a single premixed surface. Painting neighboring cells in a
    /// different order cannot darken the shared edge or cover a shaft.
    static func carpet(_ cell: FloorCell, care: SurfaceCare, seed: UInt32, in ctx: inout GraphicsContext,
                       project: (GlassFootprint.Vertex, Double) -> CGPoint) {
        let shape = FloorArt.diamond(cell,project:project)
        guard ctx.clipBoundingRect.intersects(shape.boundingRect),
              let patch = FloorPatch(cell,care:care) else { return }
        let a = project(.init(u:cell.u,v:cell.v),cell.height)
        let b = project(.init(u:cell.u+1,v:cell.v),cell.height)
        let c = project(.init(u:cell.u,v:cell.v+1),cell.height)
        let transform = CGAffineTransform(a:b.x-a.x,b:b.y-a.y,c:c.x-a.x,d:c.y-a.y,tx:a.x,ty:a.y)
        guard abs(transform.a*transform.d-transform.b*transform.c) > 0.001,
              let bitmap = patch.image(cell,seed:seed) else { return }
        var tile = ctx
        tile.clip(to:shape,style:FillStyle(antialiased:false))
        tile.concatenate(transform)
        tile.draw(Image(decorative:bitmap,scale:1).interpolation(.none),in:CGRect(x:0,y:0,width:1,height:1))
    }

    /// Broken horizontal highlights, in source pixels. Sample the grid in
    /// world space so the existing marks stay put when a room is added.
    static func ripples(in context: inout GraphicsContext, box: CGRect, origin: CGPoint,
                        pixel: CGFloat, seed: UInt32, opacity: Double = 1) {
        guard pixel > 0, !box.isEmpty else { return }
        let w = 23*pixel, h = 13*pixel
        var paths = Array(repeating:Path(),count:3)
        for j in Int(Foundation.floor((box.minY-origin.y)/h))-1...Int(ceil((box.maxY-origin.y)/h)) {
            for i in Int(Foundation.floor((box.minX-origin.x)/w))-1...Int(ceil((box.maxX-origin.x)/w)) {
                var rng = ReefRandom(seed,i,j)
                if rng.pick(4) == 0 { continue }
                let x = origin.x+w*CGFloat(i)+pixel*CGFloat(rng.pick(18))
                let y = origin.y+h*CGFloat(j)+pixel*CGFloat(rng.pick(11))
                let len = 2+rng.pick(6), ink = rng.pick(3)
                func mark(_ dx: Int,_ dy: Int,_ length: Int) {
                    paths[ink].addRect(CGRect(x:x+CGFloat(dx)*pixel,y:y+CGFloat(dy)*pixel,
                                              width:pixel*CGFloat(length),height:pixel))
                }
                mark(0,0,len)
                if len >= 5 { mark(1,-1,len-3) }
                if rng.pick(4) == 0 { mark(len+2,1,2) }
            }
        }
        for (path,ink) in zip(paths,[0xffffdc,0xdffff4,0x43b7b1]) {
            context.fill(path,with:.color(Color(rgb:ink).opacity(opacity*0.46)),style:FillStyle(antialiased:false))
        }
    }

    static func bubble(_ p: CGPoint, pixel: CGFloat, alpha: Double, in ctx: inout GraphicsContext) {
        var rim = Path()
        for (x,y,w,h) in [(-1,-2,3,1),(-1,2,3,1),(-2,-1,1,3),(2,-1,1,3)] {
            rim.addRect(CGRect(x:p.x+CGFloat(x)*pixel,y:p.y+CGFloat(y)*pixel,
                               width:CGFloat(w)*pixel,height:CGFloat(h)*pixel))
        }
        ctx.fill(rim,with:.color(Color(rgb:0xe8fff6).opacity(0.58*alpha)),style:FillStyle(antialiased:false))
        ctx.fill(Path(CGRect(x:p.x-pixel,y:p.y-pixel,width:pixel,height:pixel)),with:.color(.white.opacity(alpha)),
                 style:FillStyle(antialiased:false))
    }

    static func particles(_ room: Room, seed: UInt32, phase: Double, pixel: Double,
                          in ctx: inout GraphicsContext, project: (TankPoint) -> CGPoint) {
        var rng = ReefRandom(seed,room.u,room.v,room.level,42)
        let solid = FillStyle(antialiased:false)
        for i in 0..<(room.side*3) {
            let u = 0.06+0.6*rng.fraction(), v = 0.06+0.6*rng.fraction()
            let t = (rng.fraction()+phase/(12+26*rng.fraction())).truncatingRemainder(dividingBy:1)
            let pt = project(TankPoint(u-v+0.04*sin(t*9+Double(i)),u+v,0.94*t))
            let alpha = min(1,8*min(t,1-t))
            let box = CGRect(x:pt.x,y:pt.y,width:pixel,height:pixel)
            switch i%5 {
            case 0:
                bubble(pt,pixel:pixel,alpha:alpha,in:&ctx)
            case 1:
                let flicker = (0.62+0.38*sin(phase*2+Double(i)))*alpha
                ctx.fill(Path(box.insetBy(dx:-pixel*2,dy:0)),with:.color(.white.opacity(flicker)),style:solid)
                ctx.fill(Path(box.insetBy(dx:0,dy:-pixel*2)),with:.color(.white.opacity(flicker)),style:solid)
            default:
                let tint = i%2 == 0 ? 0xffeb97 : 0xd6fffc
                ctx.fill(Path(box.insetBy(dx:-pixel*0.4,dy:-pixel*0.4)),with:.color(Color(rgb:tint).opacity(alpha)),style:solid)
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
