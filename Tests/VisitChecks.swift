import Foundation

@main
struct VisitChecks {
    static func main() {
        let lens = TankLens(CGSize(width:390,height:520))
        let idle = VisitInput()
        let right = VisitInput(stick:CGSize(width:1,height:0))
        let swim = VisitInput(held:true)
        var pip = TankMotion()
        var tank = Tank()
        var learned: [Decoration] = []
        func tick(_ input: VisitInput, _ frames: Int = 1) {
            for _ in 0..<frames {
                if let item = pip.advance(1/30,tank,lens:lens,editing:false,visitInput:input) {
                    learned.append(item)
                }
            }
        }

        // A canceled tap never teaches a preference, even after a long wait.
        tank.positions = [.armchair:TankPoint(0.23,0.54),.tv:TankPoint(-0.25,0.56),.stool:TankPoint(0.08,0.69)]
        let original = tank
        _ = pip.tapProp(.tv,in:tank)
        precondition(pip.activity == .visit(.armchair))
        tick(right)
        tick(idle,600)
        precondition(learned.isEmpty && pip.currentProp == nil)
        let start = pip.position
        tick(idle,600)
        precondition(pip.position == start)

        // The furniture the visitor requested wins over an automatic pairing.
        _ = pip.tapProp(.tv,in:tank)
        for _ in 0..<300 where learned.isEmpty { tick(idle) }
        precondition(learned == [.tv] && pip.currentProp == .armchair)
        precondition(pip.companions.contains(.tv))
        tick(idle,1200)
        precondition(learned == [.tv] && tank == original && pip.currentProp == nil)

        // Tap for a short jump. Hold to ascend, release to sink gradually.
        tank.positions = [:]
        tank.swimmer = Room.starter.floorPoint(CGPoint(x:4,y:4))
        pip = TankMotion()
        tick(idle)
        let floor = pip.position.height
        tick(VisitInput(jump:true))
        tick(idle,6)
        let jump = pip.position.height
        precondition(jump > floor && !pip.grounded)
        tick(swim,12)
        let higher = pip.position.height
        precondition(higher > jump)
        tick(idle)
        precondition(pip.position.height < higher && pip.position.height > jump)
        tick(idle,120)
        precondition(pip.grounded && abs(pip.position.height-floor)<1e-8)

        // A connected room can be crossed, while exterior glass stops Pip.
        let side = tank.plan.add(Room(u:8,v:0,side:8))!
        let diagonal = VisitInput(stick:CGSize(width:1,height:0.5))
        tick(diagonal,60)
        precondition(pip.site == side && pip.grounded)
        tick(diagonal,300)
        let grid = tank.plan.sections[side]!.gridPoint(pip.position)
        precondition(grid.x <= 16 && grid.x > 15)

        // A stacked opening connects levels until the owner covers the join.
        tank.plan = Habitat()
        let upper = tank.plan.add(Room(u:0,v:0,side:8,level:1))!
        pip = TankMotion()
        tick(swim,90)
        precondition(pip.site == upper)
        tick(idle,240)
        precondition(pip.site == .main && pip.grounded)
        for u in 0..<8 {
            for v in 0..<8 { tank.plan.floors.insert(FloorCell(level:1,step:0,u:u,v:v)) }
        }
        tick(swim,90)
        precondition(pip.site == .main && pip.position.height < 1)
        precondition(learned == [.tv])
        print("Friend visit controls and interaction checks passed")
    }
}
