// Run from the project root with swift Tools/PipStudies.swift.
// One indexed pixel per character. All three studies plant their feet on row 35.
import AppKit

let palette: [Character:Int] = [
    "o":0x796489, "z":0x594769, "w":0xfffcf1,"v":0xe5def1,"u":0xbbb1d4,
    "s":0xffefdc,"p":0xffd7bc,"q":0xf7ada0,"r":0xfa8d91,
    "b":0xaa6076,"h":0xff9499,"g":0xf77684,"f":0xd5637c,"i":0xffc3af,
    "d":0x587e85,"m":0x9de5d2,"n":0x6acebe,"t":0x4dadab,"a":0xd3f8df,
    "y":0xffd477, "l":0xffefad,"k":0xcc8759
]
struct Study {
    let name: String
    let accent, ground: Int
    let rows: [String]
    let eyes: (Int,Int,Int)
}
let studies = [
    Study(name:"Pearl",accent:0x786790,ground:0xe6e0f5,rows:[
        "..........ooo.......",
        ".........owwvo......",
        ".........ovuo.......",
        "........ovo.........",
        "......oooowooo......",
        "....oowwwwwwwwoo....",
        "...owwwwwwwwwwwvo...",
        "..owwwwwwwwwwwwvvo..",
        "..owwwwwwwwwwwwwvo..",
        ".owwwwwwwwwwwwwwvvo.",
        ".owwwwwwwwwwwwwwwvo.",
        ".owwwwwwwwwwwwwwwvo.",
        ".owwwwwwwwwwwwwwwvo.",
        ".owwwwzzwwwwwzzwwvo.",
        ".owwwwzzwwwwwzzwwvo.",
        ".owwqqwwwwwwwwwqqvo.",
        "..owwwwwwwwwwwwwvo..",
        "..ovwwwwwwwwwwwvoo..",
        "...oovwwwwwwwwvo....",
        ".....ovvwwwwwvo.....",
        ".....bhhhiihhgb.....",
        "....obgghhhggbbo....",
        "....owwbbggbbvvo....",
        "....owwowbbwwovo....",
        "....ovwowwwwwovo....",
        ".....oowwwwvvoo.....",
        "......owwwwwvo......",
        "......owwwwwvo......",
        "......owwoowvo......",
        "......owvo.owo......",
        "......ovo..ovo......",
        "......ooo..ooo......"
    ],eyes:(6,13,13)),
    Study(name:"Poppy",accent:0xb76577,ground:0xffdfd2,rows:[
        ".......bbb..........",
        "......bihhbbbbb.....",
        ".....bbhhhihhhgb....",
        "...bbihiiihhhhggbb..",
        "..biiiiiihhhhhhhggb.",
        "..biiwwihhhihhhgggb.",
        ".bihwwihhhhhhhhgggfb",
        ".bihhhhhhhhhhgggfgfb",
        ".bhhhhghhhhgggfgfgfb",
        ".bhhhghhhgggfbfgggfb",
        ".bhhghhgggfppfbgggfb",
        ".bhggggfbpsssspbggfb",
        ".bhggfbpssssssspbffb",
        ".bgfbpsssssssssspbfb",
        ".bgfbsszzsssszzssbfb",
        ".bgfpsszzsssszzsspfb",
        ".bfgpqqssssssssqqpfb",
        ".bffbssssszssssspbfb",
        "..bffbpssssssssppfb.",
        ".bffbbopsssssspoffb.",
        "..bb.oompppppmoo.bb.",
        ".....ommywwwymno....",
        ".....omommmmnomo....",
        ".....opomllmnopo....",
        ".....osommmmnoso....",
        "......oonmmmnoo.....",
        "......ommmmmnno.....",
        ".....oommnnnnto.....",
        "......ooopooopo.....",
        ".......oso.oso......",
        ".......ovo.ovo......",
        ".......ooo.ooo......"
    ],eyes:(7,13,14)),
    Study(name:"Finn",accent:0x478686,ground:0xd4f1e6,rows:[
        "....dd.........dd...",
        "...dand.......dmd...",
        "...damnd.dddddmnd...",
        "...dammmmaaaammnd...",
        "...dmaaaaaaaaaamd...",
        "...dmaaawwaaaammd...",
        "..dmaawwaaaaammnnd..",
        "..dmaaammammmmnntd..",
        "..dmmmmmnnnnnttttd..",
        "..dnnntttddddddttd..",
        "dddntddwwwwwwwwddd..",
        "damddwwwwwwwwwwwddd.",
        ".dmndwwwwwwwwwwwdand",
        "dmmndwwzzwwwwzzwdnd.",
        ".dntdwwzzwwwwzzwdmd.",
        "..dddqqwwwwwwwwqqdd.",
        "...ddwwwwwwwwwwwvd..",
        "....dvvwwwwwwwwvd...",
        ".....dtvwwwwwwvd....",
        "......dnvwwwvvd.....",
        ".....dmmnwwwwnd.....",
        ".....dammylymmd.....",
        ".....dmmnwywnmd.....",
        ".....dvwdwwwdwd.....",
        ".....dwwdwwwdwd.....",
        "..dd..ddwwwwwd......",
        "..dnd.dmmwwwvd......",
        "...dnddmwwwwvd......",
        "....dttmwwddwd......",
        ".....ddnwd.dwd......",
        ".......dvd.dvd......",
        ".......ddd.ddd......"
    ],eyes:(7,13,13))
]

let width = 1248, height = 696
let sheet = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,
    samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
let graphics = NSGraphicsContext(bitmapImageRep:sheet)!
NSGraphicsContext.current = graphics
let cg = graphics.cgContext
func color(_ rgb: Int) -> NSColor {
    NSColor(srgbRed:CGFloat(rgb>>16)/255,green:CGFloat(rgb>>8&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
}
func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ rgb:Int) {
    cg.setFillColor(color(rgb).cgColor)
    cg.fill(CGRect(x:x,y:height-y-h,width:w,height:h))
}
func text(_ label:String,_ x:Int,_ y:Int,_ size:CGFloat,_ rgb:Int) {
    let font = NSFont.systemFont(ofSize:size,weight:.bold)
    let string = NSAttributedString(string:label,attributes:[
        .font:NSFont(descriptor:font.fontDescriptor.withDesign(.rounded)!,size:size)!,
        .foregroundColor:color(rgb)])
    string.draw(at:CGPoint(x:CGFloat(x)-(string.size().width/2).rounded(),y:CGFloat(height-y)-string.size().height))
}
rect(0,0,width,height,0xfff9ee)
for (i,study) in studies.enumerated() {
    let x = 224+400*i
    rect(x-186,32,372,636,study.ground)
    rect(x-194,40,388,620,study.ground)
    text(["A","B","C"][i]+"    "+study.name,x,55,32,study.accent)
    for (pose,mid,base,pixel) in [(0,x,476,11),(1,x-90,626,3),(2,x+90,626,3)] {
        var rows = study.rows.map { Array($0) }
        func stamp(_ x:Int,_ y:Int,_ lines:[String]) {
            for (dy,line) in lines.enumerated() {
                for (dx,v) in line.enumerated() where v != "." { rows[y+dy][x+dx] = v }
            }
        }
        if i == 0 { stamp(2,20,["..bb",".bigb","bhgb","bgb","bb"]) }
        if i == 1 { stamp(1,8,["..k..",".klk.","klylk",".klk.","..k.."]) }
        if i == 2 { stamp(10,6,["z..z","..."]) }
        let (left,right,eye) = study.eyes
        if pose == 1 {
            let skin:Character = i == 1 ? "s" : "w"
            for eyeX in [left,right] {
                for offset in 0..<2 {
                    rows[eye][eyeX+offset] = skin
                    rows[eye+1][eyeX+offset] = "z"
                }
            }
        }
        if pose == 2 {
            let edge = i == 2 ? "d" : "o"
            let palm = i == 1 ? "s" : "w"
            stamp(13,19,["..."+edge+edge, ".."+edge+palm+palm+edge, "."+edge+palm+palm+edge,
                         edge+palm+palm+edge, palm+palm+edge, edge+edge])
        }
        rect(mid-7*pixel,base-pixel,14*pixel,2*pixel,i == 0 ? 0xcac1e0 : i == 1 ? 0xf5bfb0 : 0xacddcc)
        for (j,row) in rows.enumerated() {
            for (k,v) in row.enumerated() where v != "." {
                rect(mid+(k-10)*pixel,base+(j-32)*pixel,pixel,pixel,palette[v]!)
            }
        }
    }
}
try sheet.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Design/Art/PipPrototypes.png"))
