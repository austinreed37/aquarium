import Foundation

@main
struct AtmosphereChecks {
    static func main() throws {
        checkWallPlants()
        checkOpenings()
        let original = Tank()
        let old = try JSONEncoder().encode(original)
        let legacy = Tank.decode(old)!
        precondition(legacy.care == nil && legacy.reefSeed == nil)
        try checkBrush()
        try checkFloorPasses()
        checkBrushFootprint()
        try checkFloorPixels()
        checkGroundPatterns()
        try checkGlassCare()
        checkAlgaePixels()
        var tank = original
        tank.reefSeed = 913
        let base = ReefDetail.scatter(in:.starter,seed:tank.scenery)
        var variants = Set<Int>()
        for side in Room.sizes {
            for level in -4...4 {
                let room = Room(u:-2,v:3,side:side,level:level)
                let details = ReefDetail.scatter(in:room,seed:tank.scenery)
                precondition(details != ReefDetail.scatter(in:room,seed:914))
                precondition(details.allSatisfy { [0,1,2,3,12,15].contains($0.cell) })
                precondition(details.contains { (0...3).contains($0.cell) })
                for detail in details {
                    variants.insert(detail.cell)
                    let p = detail.point
                    precondition(abs(p.x)+abs(p.depth-TankPoint.halfSpan) < TankPoint.halfSpan)
                }
            }
        }
        precondition(variants == [0,1,2,3,12,15])
        let up = tank.plan.vertical(from:.main,delta:1,side:8)!
        let down = tank.plan.vertical(from:.main,delta:-1,side:4)!
        let above = tank.plan.add(up)!
        let below = tank.plan.add(down)!
        precondition(base != ReefDetail.scatter(in:up,seed:tank.scenery))
        tank.plan.homes[.rock] = above
        tank.plan.homes[.seaweed] = below
        let data = try JSONEncoder().encode(tank)
        let saved = Tank.decode(data)!
        precondition(saved == tank)
        precondition(base == ReefDetail.scatter(in:saved.plan.sections[.main]!,seed:saved.scenery))
        for zoom in [0.7,1.0,2.25,3] {
            var view = TankViewport()
            view.resize(to:zoom)
            let map = HabitatLens(CGSize(width:400,height:600),plan:saved.plan,viewport:view)
            for site in saved.plan.sites {
                let lens = map.lens(site)
                precondition(abs(lens.pixel*12 - Room.unit*map.radius) < 1e-9)
                let room = saved.plan.sections[site]!
                for detail in ReefDetail.scatter(in:room,seed:saved.scenery) {
                    let anchor = lens.snapped(lens.project(detail.point))
                    let delta = (anchor.x-map.origin.x)/lens.pixel
                    precondition(abs(delta - delta.rounded()) < 1e-8)
                }
            }
        }
        var pip = TankMotion()
        let map = HabitatLens(CGSize(width:400,height:600),plan:saved.plan)
        for kind in [Decoration.rock,.seaweed] {
            pip.visit(kind,saved,requested:true)
            var reached = false
            for _ in 0..<300 {
                let point = pip.screenPosition(map)
                precondition(point.x.isFinite && point.y.isFinite)
                if pip.advance(1.0/30,saved,lens:map.lens(pip.site),editing:false) == kind {
                    reached = true
                    break
                }
            }
            precondition(reached && pip.site == saved.plan.home(kind))
        }
        checkVerticalSwim(up,through:TankPoint(0,TankPoint.halfSpan,1))
        // Only a 1 × 3 strip overlaps. Its midpoint is (7.5, 3.5) on the
        // home grid, away from the line connecting the two room centers.
        checkVerticalSwim(Room(u:7,v:2,side:3,level:1),through:TankPoint(4*Room.unit,11*Room.unit,1))
        print("Reef variants, wall growth and scrubbing, colored floors, floor joins, common pixel grid, multi-level visits and vertical swims passed.")
    }

    static func checkWallPlants() {
        // A clover already crosses a corner before its second fan buds.
        // Unfolding and projecting must preserve the original leaf shape.
        let perimeter = WallPerimeter(Habitat(),level:0)
        let corner = WallCell(level:0,u:0,v:0,alongU:true,front:false,row:5)
        let clover = WallPlant(species:.waterClover,plantedHour:0)
        let flat = WallPlantArt(clover,at:corner,seed:42,hour:4)
        let wrapped = WallPlantArt(clover,at:corner,seed:42,hour:4,perimeter:perimeter)
        precondition(wrapped.pixels != flat.pixels)
        func projected(_ art: WallPlantArt, _ drop: (Int) -> Int) -> [Int:Int] {
            Dictionary(uniqueKeysWithValues:art.pixels.map { ($0.x+128*($0.y+drop($0.x)),$0.rgb) })
        }
        let expected = projected(flat) { Int(floor(Double($0)/2)) }
        precondition(projected(wrapped) { perimeter.drop(from:corner,x:$0) } == expected)
        for species in WallSpecies.allCases {
            let plant = WallPlant(species:species,plantedHour:80)
            for alongU in [true,false] {
                for row in 0..<WallCell.rows {
                    let wall = WallCell(level:-2,u:-3,v:7,alongU:alongU,front:true,row:row)
                    func art(_ age: Int) -> [WallPlantArt.Pixel] {
                        WallPlantArt(plant,at:wall,seed:258,hour:80+age).pixels
                    }
                    let sprout = art(0), half = art(12), full = art(24)
                    precondition(sprout == art(-4) && full == art(700))
                    precondition(sprout.count > 12 && half.count > sprout.count && full.count > half.count)
                    for pixels in [sprout,half,full] {
                        precondition(pixels.contains { $0.x == 0 && $0.y == 0 })
                        precondition(Set(pixels.map { $0.y*128+$0.x }).count == pixels.count)
                        precondition(pixels.allSatisfy { abs($0.x) <= 26 && abs($0.y) <= 51 })
                    }
                    let width = full.map(\.x).max()! - full.map(\.x).min()! + 1
                    precondition((32...52).contains(width))
                    precondition(full != WallPlantArt(plant,at:wall,seed:521,hour:104).pixels)
                    if species == .waterClover {
                        precondition(!half.contains { $0.rgb == 0xffad91 })
                        precondition(full.contains { $0.rgb == 0xffad91 })
                    }
                    if species == .pearlVines {
                        precondition(full.contains { (row < 4 ? -$0.y : $0.y) > 36 })
                    }
                }
            }
        }
    }

    static func checkBrush() throws {
        var tank = Tank()
        let wall = WallCell(level:0,u:3,v:8,alongU:true,front:true,row:2)
        let back = WallCell(level:0,u:0,v:3,alongU:false,front:false,row:6)
        precondition(wall.exists(in:tank.plan) && back.exists(in:tank.plan))
        var care = SurfaceCare(started:100)
        let initial = care.algae(back,seed:53,hour:100)
        precondition(initial > 0 && initial < care.algae(back,seed:53,hour:200))
        precondition(care.algae(wall,seed:53,hour:100) == 0)
        precondition(care.algae(wall,seed:53,hour:500) == 1)
        care.walls[wall] = .painted
        care.walls[back] = .scrubbed(530)
        precondition(care.algae(wall,seed:53,hour:531) == 1)
        precondition(care.algae(back,seed:53,hour:531) == 0)
        precondition(care.algae(back,seed:53,hour:510) == 0)
        precondition(care.algae(back,seed:53,hour:620) > 0)
        precondition(care.plants.isEmpty)
        care.plant(.pearlVines,on:back,hour:620)
        precondition(care.plant(nil,on:back,hour:644) && care.plants.isEmpty)
        precondition(care.walls[back] == .scrubbed(530) && care.walls[wall] == .painted)
        let deck = FloorCell(level:0,step:8,u:2,v:3)
        tank.plan.floors.insert(deck)
        care.floors[deck] = FloorFinish(material:.pebbles,rgb:0x0176ff)
        for (i,material) in [FloorMaterial.moss,.grass,.bare].enumerated() {
            let cell = FloorCell(level:0,step:0,u:i,v:3)
            care.floors[cell] = FloorFinish(material:material,rgb:0xffdb62)
        }
        tank.care = care
        let data = try JSONEncoder().encode(tank)
        precondition(Tank.decode(data) == tank)
        var changed = tank.plan
        changed.floors.remove(deck)
        _ = changed.add(Room(u:0,v:8,side:8))
        tank.applyLayout(changed)
        precondition(tank.care?.floors.count == 3 && tank.care?.floors[deck] == nil)
        precondition(tank.care?.walls[wall] == nil && tank.care?.walls[back] != nil)
    }

    static func checkFloorPasses() throws {
        let old = Data(#"[{"material":"moss","rgb":65280},{"material":"bare","rgb":0}]"#.utf8)
        let legacy = try JSONDecoder().decode([FloorFinish].self,from:old)
        let moss = FloorFinish(material:.moss,rgb:0x00ff00)
        let clean = FloorFinish(material:.bare,rgb:0)
        let pebbles = FloorFinish(material:.pebbles,rgb:0x6c2ae3)
        precondition(legacy == [moss,clean] && moss.coverage == 1 && clean.coverage == 0)
        precondition(legacy.allSatisfy { $0.reefOpacity == 0 })

        var care = SurfaceCare(started:500)
        let tile = FloorCell(level:0,step:0,u:3,v:4)
        func pass(_ finish: FloorFinish?, _ strength: Double = 0.25) -> Bool {
            care.applyFloor(to:tile,finish:finish,strength:strength)
        }
        precondition(!pass(nil) && !pass(moss,0))
        for i in 1...4 {
            precondition(pass(moss))
            precondition(care.floors[tile]?.coverage == Double(i)/4)
            precondition(care.floors[tile]?.reefOpacity == 1-Double(i)/4)
        }
        precondition(!pass(moss) && pass(pebbles))
        let tint = care.floors[tile]!.rgb
        precondition(tint != moss.rgb && tint != pebbles.rgb)
        for _ in 0..<3 { precondition(pass(pebbles)) }
        precondition(care.floors[tile] == pebbles)
        for _ in 0..<4 { precondition(pass(clean)) }
        precondition(!pass(clean) && care.floors[tile]?.material == .bare && care.floors[tile]?.reefOpacity == 0)
        for _ in 0..<4 { precondition(pass(nil)) }
        precondition(care.floors[tile] == nil)
        precondition(pass(clean) && pass(moss,0.125))
        precondition(care.floors[tile]?.reefOpacity == 0.625 && care.floors[tile]?.coverage == 0.125)
        var tank = Tank()
        tank.care = care
        let bytes = try JSONEncoder().encode(tank)
        precondition(Tank.decode(bytes) == tank)
        precondition(pass(nil) && pass(nil) && care.floors[tile] == nil)
    }

    static func checkBrushFootprint() {
        let tile = WallCell.ceiling(level:0,u:2,v:3)
        var pass = BrushPass<WallCell>()
        func dab(_ center: WallCell) -> [WallCell:Double] {
            Dictionary(uniqueKeysWithValues:pass.dab(at:center,neighbor:center.neighbor))
        }
        let side = tile.neighbor(dx:1,dy:0), corner = tile.neighbor(dx:1,dy:1)
        let weights = dab(tile)
        precondition(weights.count == 9 && weights[tile] == 0.25)
        precondition(weights[side] == 0.125 && weights[corner] == 0.0625)
        precondition(dab(tile).isEmpty)
        let moved = dab(side)
        precondition(moved[tile] == nil && moved[side] == 0.125 && moved[corner] == 0.0625)
        precondition(dab(corner)[corner] == 0.125)
        precondition(dab(tile)[tile] == nil)
        _ = dab(tile.neighbor(dx:2,dy:0))
        precondition(dab(tile)[tile] == 0.25)

        // A diagonal cannot cross a corner with both edge neighbors missing.
        pass = BrushPass()
        let disconnected = pass.dab(at:tile) { x,y in x == 1 && y == 1 ? corner : nil }
        precondition(disconnected.count == 1 && disconnected.first?.0 == tile)
        let connected = pass.dab(at:tile) { x,y in x == 1 && y >= 0 ? tile.neighbor(dx:x,dy:y) : nil }
        precondition(connected.contains { $0 == corner && $1 == 0.0625 })

        var care = SurfaceCare(started:500)
        for (cell,weight) in weights {
            precondition(care.applyAlgae(to:cell,adding:true,seed:1,hour:500,strength:weight))
            precondition(care.algae(cell,seed:1,hour:500) == weight)
        }
        precondition(care.applyAlgae(to:side,adding:false,seed:1,hour:500,strength:0.0625))
        precondition(care.algae(side,seed:1,hour:500) == 0.0625)

        // A slow sweep delivers many more touch events over the same path.
        func sweep(samples: Int) -> [WallCell:Double] {
            var stroke = BrushPass<WallCell>()
            var total: [WallCell:Double] = [:]
            for dx in 0...3 {
                let center = tile.neighbor(dx:dx,dy:0)
                for _ in 0..<samples {
                    for (key,value) in stroke.dab(at:center,neighbor:center.neighbor) {
                        total[key,default:0] += value
                    }
                }
            }
            return total
        }
        let single = sweep(samples:1)
        precondition(single == sweep(samples:20) && single.count == 18)
        precondition(single[tile] == 0.25 && single[side] == 0.25)
        precondition(single[corner] == 0.125 && single[tile.neighbor(dx:4,dy:1)] == 0.0625)
    }

    static func checkFloorPixels() throws {
        let n = FloorPatch.side
        func tile(_ x: Int, _ y: Int) -> FloorCell {
            FloorCell(level:0,step:0,u:3+x,v:3+y)
        }
        let center = tile(0,0), side = tile(1,0), corner = tile(1,1)
        for material in [FloorMaterial.moss,.grass,.pebbles] {
            var tank = Tank()
            tank.reefSeed = 913
            var care = SurfaceCare(started:500)
            func alpha(_ key: FloorCell) -> UInt8 {
                guard let bytes = FloorPatch(key,care:care)?.pixels(key,seed:tank.scenery) else { return 0 }
                precondition(bytes.count == n*n*4)
                return bytes[4*(n/2*n+n/2)+3]
            }
            var previous = alpha(center)
            precondition(previous == 0)
            for adding in [true,false] {
                let finish = FloorFinish(material:adding ? material : .bare,rgb:0x92d870)
                for _ in 1...4 {
                    var stroke = BrushPass<FloorCell>()
                    for (key,weight) in stroke.dab(at:center,neighbor:tile) {
                        precondition(care.applyFloor(to:key,finish:finish,strength:weight))
                    }
                    let current = alpha(center)
                    precondition(adding ? current > previous : current < previous)
                    if current > 0 {
                        precondition(current > alpha(side) && alpha(side) > alpha(corner) && alpha(corner) > 0)
                    }
                    previous = current
                }
                precondition(previous == (adding ? 255 : 0))
                if adding {
                    tank.care = care
                    let saved = Tank.decode(try JSONEncoder().encode(tank))!
                    for key in care.floors.keys {
                        let before = FloorPatch(key,care:care)!.pixels(key,seed:tank.scenery)
                        let after = FloorPatch(key,care:saved.care!)!.pixels(key,seed:saved.scenery)
                        precondition(before == after)
                    }
                } else {
                    precondition(care.floors.keys.allSatisfy { FloorPatch($0,care:care) == nil })
                }
            }
        }
    }

    static func checkGroundPatterns() {
        let cell = FloorCell(level:-1,step:3,u:-1,v:0)
        func render(_ material: FloorMaterial, seed: UInt32 = 913) -> [UInt8] {
            var care = SurfaceCare(started:500)
            for u in -2...0 {
                for v in -1...1 {
                    let key = FloorCell(level:cell.level,step:cell.step,u:u,v:v)
                    care.floors[key] = FloorFinish(material:material,rgb:0x6397ba)
                }
            }
            return FloorPatch(cell,care:care)!.pixels(cell,seed:seed)
        }
        let pebbles = render(.pebbles)
        precondition(pebbles == render(.pebbles) && pebbles != render(.pebbles,seed:914))
        precondition(pebbles != render(.moss) && render(.grass) != render(.moss))
        // Quiet sand under the raised stones still blocks the lower floor.
        let starts = stride(from:0,to:pebbles.count,by:4)
        precondition(starts.allSatisfy { pebbles[$0+3] == 255 })
        let reds = starts.map { pebbles[$0] }
        precondition(Set(reds).count > 8 && reds.max()! - reds.min()! < 38)
        let stones = FloorPebble.scatter(cell,seed:913)
        precondition(stones == FloorPebble.scatter(cell,seed:913))
        precondition(stones != FloorPebble.scatter(cell,seed:914))
        precondition(stones.allSatisfy { (1...11).contains($0.u) && (1...11).contains($0.v) })
        let samples = (0..<20).flatMap { FloorPebble.scatter(cell,seed:UInt32($0)) }
        precondition(Set(samples.map(\.width)).count >= 5 && Set(samples.map(\.tone)).count == 7)
        for stone in samples {
            let data = stone.pixels(rgb:0x6397ba)
            precondition(data != stone.pixels(rgb:0xf79a72))
            let alpha = stride(from:3,to:data.count,by:4).map { data[$0] }
            precondition(Set(alpha) == [0,83,255])
        }
    }

    static func checkGlassCare() throws {
        let roof = WallCell.ceiling(level:0,u:3,v:3)
        let edge = roof.neighbor(dx:-3,dy:2)
        let wall = WallCell(level:0,u:3,v:0,alongU:true,front:false,row:0)
        let side = WallCell(level:0,u:8,v:5,alongU:false,front:true,row:7)
        precondition(roof.isCeiling && edge == .ceiling(level:0,u:0,v:5))
        precondition(!wall.isCeiling && wall != WallCell.ceiling(level:0,u:3,v:0))
        precondition(wall.neighbor(dx:1,dy:-1) == WallCell(level:-1,u:4,v:0,alongU:true,front:false,row:7))
        precondition(side.neighbor(dx:2,dy:1) == WallCell(level:1,u:8,v:3,alongU:false,front:true,row:0))
        precondition(side.neighbor(dx:-1,dy:-17).neighbor(dx:1,dy:17) == side)

        // Existing tanks have no ceiling clock and retain their original wall keys.
        let legacy = """
        {"started":1,"floors":[],"walls":[
            {"level":0,"u":3,"v":0,"alongU":true,"front":false,"row":0},{"painted":{}},
            {"level":0,"u":8,"v":5,"alongU":false,"front":true,"row":7},{"scrubbed":{"_0":998}}
        ]}
        """
        var care = try JSONDecoder().decode(SurfaceCare.self,from:Data(legacy.utf8))
        func amount(_ key: WallCell, _ hour: Int = 1000) -> Double {
            care.algae(key,seed:53,hour:hour)
        }
        precondition(care.ceilingStarted == nil && amount(roof) == 0 && amount(wall) == 1 && amount(side) == 0)
        precondition(SurfaceCare(started:600).ceilingStarted == 600)
        care.ceilingStarted = 1000
        precondition(amount(roof) == 0 && amount(roof,1006) == 0 && amount(roof,1400) == 1)
        for i in 1...4 {
            precondition(care.applyAlgae(to:roof,adding:true,seed:53,hour:1000))
            precondition(amount(roof) == Double(i)/4)
        }
        precondition(!care.applyAlgae(to:roof,adding:true,seed:53,hour:1000))
        for i in 1...4 {
            precondition(care.applyAlgae(to:roof,adding:false,seed:53,hour:1000))
            precondition(amount(roof,1006) == 1-Double(i)/4)
        }
        precondition(!care.applyAlgae(to:roof,adding:false,seed:53,hour:1006))
        precondition(care.walls[roof] == .scrubbed(1000))
        let grown = amount(roof,1060)
        precondition(grown > 0 && grown < 0.75)
        precondition(care.applyAlgae(to:roof,adding:true,seed:53,hour:1060))
        precondition(amount(roof,1066) == grown+0.25 && amount(roof,1200) > grown+0.25)
        care.applyAlgae(to:edge,adding:true,seed:53,hour:1060)
        var tank = Tank()
        tank.care = care
        let saved = try JSONEncoder().encode(tank)
        precondition(Tank.decode(saved) == tank)

        // An overhang removes just the covered squares. A painted deck at
        // the join does not count as an exposed exterior ceiling.
        var plan = tank.plan
        precondition(roof.exists(in:plan) && edge.exists(in:plan))
        _ = plan.add(Room(u:2,v:2,side:4,level:1))
        plan.floors.insert(FloorCell(level:1,step:0,u:3,v:3))
        precondition(!roof.exists(in:plan) && edge.exists(in:plan))
        precondition(WallCell.ceiling(level:1,u:3,v:3).exists(in:plan))
        tank.applyLayout(plan)
        precondition(tank.care?.walls[roof] == nil && tank.care?.walls[edge] == care.walls[edge])
    }

    static func checkAlgaePixels() {
        let n = AlgaePatch.side, hour = 600
        let seed: UInt32 = 91
        let front = WallCell(level:0,u:8,v:3,alongU:false,front:true,row:3)
        for cell in [front,WallCell.ceiling(level:0,u:3,v:3)] {
            var care = SurfaceCare(started:hour)
            func alpha(_ tile: WallCell) -> [UInt8] {
                func rgba() -> [UInt8]? {
                    AlgaePatch(tile,care:care,seed:seed,hour:hour)?.pixels(tile,seed:seed)
                }
                guard let bytes = rgba() else { return Array(repeating:0,count:n*n) }
                precondition(bytes.count == n*n*4 && rgba() == bytes)
                return stride(from:3,to:bytes.count,by:4).map { bytes[$0] }
            }

            var previous = alpha(cell)
            precondition(previous.allSatisfy { $0 == 0 })
            precondition(!care.canScrub(cell,seed:seed,hour:hour))
            precondition(!care.applyAlgae(to:cell,adding:false,seed:seed,hour:hour))
            precondition(care.walls[cell] == nil)
            for adding in [true,false] {
                for _ in 1...4 {
                    precondition(care.applyAlgae(to:cell,adding:adding,seed:seed,hour:hour))
                    let current = alpha(cell)
                    // Rounding may leave some pixels unchanged, but no
                    // pixel should move against the brush direction.
                    precondition(current != previous)
                    precondition(zip(previous,current).allSatisfy { adding ? $0 <= $1 : $0 >= $1 })
                    previous = current
                }
                precondition(previous.allSatisfy { $0 == (adding ? 255 : 0) })
            }

            // Compare the shared edge to the far edge without prescribing
            // a particular feather width, color palette or opacity curve.
            let right = cell.neighbor(dx:1,dy:0)
            care.walls[right] = .painted
            precondition(alpha(cell).allSatisfy { $0 == 0 })
            care.walls[cell] = nil
            let pixels = alpha(cell)
            let near = (0..<n).map { pixels[$0*n+n-1] }
            let far = (0..<n).map { pixels[$0*n] }
            precondition(near.contains { $0 > 0 && $0 < 255 })
            precondition(near.map(Int.init).reduce(0,+) > far.map(Int.init).reduce(0,+))
            precondition(care.algae(cell,seed:seed,hour:hour) == 0)
            precondition(care.canScrub(cell,seed:seed,hour:hour))
            precondition(care.applyAlgae(to:cell,adding:false,seed:seed,hour:hour))
            precondition(alpha(cell).allSatisfy { $0 == 0 } && care.walls[right] == .painted)
            precondition(!care.canScrub(cell,seed:seed,hour:hour+1))
            precondition(!care.applyAlgae(to:cell,adding:false,seed:seed,hour:hour+1))
            precondition(care.walls[cell] == .scrubbed(hour))
            precondition(care.canScrub(cell,seed:seed,hour:hour+100))
        }
    }

    static func checkOpenings() {
        var plan = Habitat()
        _ = plan.add(Room(u:8,v:0,side:8))
        let base = GlassFootprint(floor:plan,level:0)
        precondition(base.loops.count == 1 && base.loops[0].count == 4)
        // Put a 4 × 4 lower room under a join. A 0% stroke from both
        // sides closes the hole with no extra rim or independent patches.
        let lower = Room(u:6,v:2,side:4,level:-1)
        precondition(plan.add(lower) != nil)
        precondition(GlassFootprint(floor:plan,level:0).loops.count == 2)
        for u in 6..<10 {
            for v in 2..<6 { plan.floors.insert(FloorCell(level:0,step:0,u:u,v:v)) }
        }
        let filled = GlassFootprint(floor:plan,level:0)
        precondition(filled.loops.count == 1 && Set(filled.loops[0]) == Set(base.loops[0]))
        // An extra deck must not fill a hole in the base or grow a reef.
        let tile = FloorCell(level:0,step:0,u:6,v:2)
        plan.floors.remove(tile)
        plan.floors.insert(FloorCell(level:0,step:5,u:6,v:2))
        precondition(GlassFootprint(floor:plan,level:0).loops.count == 2)
        let above = Room(u:0,v:0,side:8,level:1)
        precondition(plan.add(above) != nil)
        precondition(ReefDetail.scatter(in:above,seed:913,plan:plan).isEmpty)
        precondition(ReefDetail.scatter(in:lower,seed:913,plan:plan) == ReefDetail.scatter(in:lower,seed:913))
    }

    static func checkVerticalSwim(_ room: Room, through overlap: TankPoint) {
        var tank = Tank()
        let upper = tank.plan.add(room)!
        tank.plan.homes[.rock] = upper
        var destination = Decoration.rock
        if room.side == 3 {
            // A centered rock now reserves the full 3 × 3 floor. Finn cannot
            // enter through it. Use a small duck to test the narrow opening.
            var blocked = TankMotion()
            blocked.visit(.rock,tank)
            precondition(blocked.activity == .roam)
            tank.plan.homes[.rock] = nil
            destination = .duck
            tank.plan.homes[.duck] = upper
            tank.positions[.duck] = room.floorPoint(CGPoint(x:9.5,y:4.5))
        }
        let map = HabitatLens(CGSize(width:400,height:600),plan:tank.plan)
        let openings = tank.plan.swimOpenings(from:.starter,to:room)
        let expected = Room.starter.gridPoint(overlap)
        precondition(openings.first.map { hypot($0.x-expected.x,$0.y-expected.y) < 1e-8 } == true)
        // A legacy prop may sit in the center of this opening. Require a
        // clear crossing in both rooms, not a passage through the prop.
        let body = 32*Room.pixel/GlassFootprint.height
        let joins = openings.compactMap { grid -> CGPoint? in
            let low = FloorPoint(site:.main,point:Room.starter.floorPoint(grid,height:1-body))
            let high = FloorPoint(site:upper,point:room.floorPoint(grid))
            guard tank.swimClearance(from:low,to:low) == nil,
                  tank.swimClearance(from:high,to:high) == nil else { return nil }
            return map.lens(.main).project(Room.starter.floorPoint(grid,height:1))
        }
        var pip = TankMotion()
        for ascending in [true,false] {
            let target: Site = ascending ? upper : .main
            pip.visit(ascending ? destination : .seaweed,tank)
            // A walking prefix and the launch now precede the swim. Sample
            // the actual crossing, independent of either one's duration.
            var previous = pip.screenPosition(map)
            var crossed = false
            let bound = map.radius*Room.unit*6/60*1.8
            for _ in 0..<600 {
                _ = pip.advance(1.0/60,tank,lens:map.lens(pip.site),editing:false)
                let p = pip.screenPosition(map)
                if pip.site == target {
                    precondition(joins.contains { hypot(p.x-$0.x,p.y-$0.y) < bound })
                    precondition(hypot(p.x-previous.x,p.y-previous.y) < bound)
                    precondition(pip.pose.action == .swim)
                    crossed = true
                    break
                }
                previous = p
            }
            precondition(crossed && pip.path.isEmpty)
        }
    }
}
