# frozen_string_literal: true
# Run from any folder with ruby Tools/furniture.rb. Artwork uses integer
# axes along the aquarium floor. One step on either axis = 2 across, 1 down.
require 'zlib'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Furniture'
INK = 0x302638
WOOD = [0xf6c585,0x96534a,0xc37b56]
TRIM = [0xffdead,0xc17a55,0xe7a462]
DARK = [0xbc7456,0x5e3e43,0x815052]
AQUA = [0x9ceddf,0x257894,0x3bb3bd]
SAGE = [0x6bd1bc,0x235475,0x33888f]
IVORY = [0xfff3d6,0xba8783,0xf5cfad]
PINK = [0xffba9b,0xbb5265,0xf67b77]
NAVY = [0x6480a1,0x333553,0x48527b]
GOLD = [0xffe29a,0xcf7450,0xffb855]
DEEP = 0x4f384b

def chunk(tag,str)
  [str.length].pack('N')+tag+str+[Zlib.crc32(tag+str)].pack('N')
end

def png(path, rows)
  image = rows.map{|row| "\0".b+row.map{|n| n ? (n<<8)|255 : 0}.pack('N*')}.join
  File.binwrite(path,"\x89PNG\r\n\x1a\n".b+chunk('IHDR',[rows.first.length,rows.size,8,6,0,0,0].pack('NNCCCCC'))+chunk('IDAT',Zlib.deflate(image,9))+chunk('IEND',''))
end

class RoomArt
  attr_reader :pixels,:name
  def initialize(name,w,d,&block)
    @name=name
    @pixels=Array.new(64){Array.new(64)}
    @ox=32-(w-d)/2
    @oy=46-(w+d)/4
    instance_eval(&block)
    png("Art/prop-#{name}.png",@pixels)
  end

  def point(a,b,z)
    [(@ox+a-b).round,(@oy+(a+b)*0.5-z).round]
  end

  def ink(x,y,c)
    raise "#{@name} beyond canvas at #{x},#{y}" unless (0..63).cover?(x) && (0..63).cover?(y)
    @pixels[y][x]=c
  end

  def dot(a,b,z,c)
    ink(*point(a,b,z),c)
  end

  def line(c,v,w)
    x,y=point(*v)
    ex,ey=point(*w)
    n=[(ex-x).abs,(ey-y).abs,1].max
    0.upto(n){|t| ink(x+(t*(ex-x)).div(n),y+(t*(ey-y)).div(n),c)}
  end

  def patch(c,vs,edge=nil)
    pts=vs.map{|p|point(*p)}
    lo,hi=pts.map(&:last).minmax
    (lo...hi).each do |y|
      xs=[]
      pts.each_with_index do |(x1,y1),i|
        x2,y2=pts[i-1]
        next unless (y1<=y && y<y2)||(y2<=y && y<y1)
        xs << x1+(x2-x1)*(y+0.5-y1)/(y2-y1)
      end
      xs.sort.each_slice(2){|a,b| (a.floor...b.ceil).each{|x|ink(x,y,c)} }
    end
    vs.each_with_index{|v,i|line(edge||c,vs[i-1],v)}
  end

  def box(a,b,z,w,d,h,colors,edge=INK)
    top,right,front=colors
    l=[a,b+d,z]; r=[a+w,b,z]; f=[a+w,b+d,z]
    lt=[a,b+d,z+h]; rt=[a+w,b,z+h]; ft=[a+w,b+d,z+h]
    patch(front,[l,f,ft,lt],edge)
    patch(right,[f,r,rt,ft],edge)
    patch(top,[[a,b,z+h],rt,ft,lt],edge)
    line(colors[0], [a+1,b+d,z+h-1], [a+w-1,b+d,z+h-1]) if h>=4 && w>=4
  end

  def bead(a,b,z,light,shade=DEEP)
    x,y=point(a,b,z)
    ink(x,y+1,shade); ink(x+1,y,shade); ink(x,y,light)
  end

  def cushion(a,b,z,w,d,h,pal)
    # Chamfered corners and a one-pixel piped seam.
    base=[[2,0],[w-2,0],[w,2],[w,d-2],[w-2,d],[2,d],[0,d-2],[0,2]]
    0.upto(h) do |i|
      color=i==h ? pal[0] : pal[1]
      patch(color,base.map{|x,y|[a+x,b+y,z+i]},i==0 || i==h ? INK : pal[2])
    end
    line(pal[1],[a+w,b+2,z+1],[a+w,b+d-2,z+1])
    line(pal[2],[a+3,b+d,z+h-1],[a+w-3,b+d,z+h-1])
  end

  def leafpot(a,b,z)
    box(a,b,z,5,5,5,PINK)
    box(a-1,b-1,z+4,7,7,2,IVORY)
    [[-5,5],[-3,8],[3,7],[5,4],[1,9],[1,4]].each do |x,y|
      line(0x224858,[a+2,b+2,z+6],[a+2+x,b+2,z+6+y+x*0.5])
      line(0x3c987a,[a+2,b+2,z+7],[a+2+x,b+2,z+7+y+x*0.5])
      dot(a+2+x,b+2,z+7+y+x*0.5,0xbcec99)
    end
  end

  def svg(x=0,y=0)
    runs=Hash.new{|h,k|h[k]=+''}
    @pixels.each_with_index do |row,j|
      i=0
      row.chunk(&:itself).each do |color,run|
        w=run.size
        runs[color]<<"M#{x+i} #{y+j}h#{w}v1h-#{w}Z" if color
        i+=w
      end
    end
    "<g id=\"#{name}\">\n"+runs.map{|c,path|'<path fill="#%06x" d="%s"/>'%[c,path]}.join("\n")+"\n</g>"
  end
end

pieces=[]
pieces<<RoomArt.new('bookshelf',40,12) do
  box(1,0,0,38,11,28,DARK)
  box(1,0,1,38,11,3,WOOD)
  box(0,0,2,3,12,26,WOOD)
  3.times do |row|
    z=4+row*8
    box(1,0,z-1,38,12,2,TRIM)
    x=3
    colors=[PINK,SAGE,GOLD,NAVY,IVORY,AQUA,DARK]
    while x<35
      k=(x*2+row*5)%7
      w=[2,2,3,4,2,3,3][k]
      h=[6,5,4,6,6,5,4][k]
      c=colors[(k+row*2+x)%7]
      box(x,6,z+1,w,5,h,c)
      line(c[0],[x+1,11,z+3],[x+w-1,11,z+3])
      x+=w
    end
  end
  [0,37].each do |x|
    box(x,x==0 ? 11 : 0,2,3,x==0 ? 1 : 12,26,WOOD)
    [4,25].each{|h|bead(x+1,12,h,TRIM[0])}
    line(WOOD[1],[x+2,12,12],[x+2,12,17])
  end
  line(WOOD[1],[40,4,8],[40,4,21])
  line(TRIM[1],[40,5,12],[40,5,17])
  line(WOOD[1],[40,9,21],[40,9,25])
  box(-1,-1,28,42,14,3,TRIM)

  [4,16,23].each{|a|line(WOOD[2],[a,5,31],[a+5,5,31])}
end

pieces<<RoomArt.new('desk',36,20) do
  [1,31].product([1,15]).each{|a,b|box(a,b,0,4,4,15,WOOD)}
  [1,31].each do |a|
    line(WOOD[1],[a+2,19,2],[a+2,19,10])
    bead(a+1,19,4,GOLD[0])
  end
  box(0,3,12,36,16,5,WOOD)
  [1,18].each do |a|
    box(a,18,12,16,1,5,TRIM,DEEP)
    bead(a+7,19,15,GOLD[0])
  end
  box(0,0,17,36,20,2,TRIM)
  line(WOOD[2],[2,6,19],[33,6,19])
  line(WOOD[2],[3,16,19],[29,16,19])
  leafpot(3,3,19)
  box(12,8,19,14,9,1,NAVY)
  [12,19].each do |x|
    box(x,8,20,7,9,1,IVORY,WOOD[1])
    [10,12,14].each{|y|line(0xad7770,[x+2,y,21],[x+5,y,21])}
  end
  box(28,2,19,5,5,6,SAGE)
  line(INK,[30,5,25],[32,5,34])
  line(PINK[2],[31,5,25],[35,5,33])
  line(GOLD[2],[30,5,25],[28,5,32])
end

pieces<<RoomArt.new('bed',24,36) do
  [1,20].product([1,32]).each{|a,b|box(a,b,0,3,3,7,DARK)}
  box(0,0,4,24,36,4,WOOD)
  box(0,0,7,24,4,15,TRIM)
  box(2,3,11,20,1,9,WOOD,DEEP)
  [0,21].each{|x|box(x,0,0,3,4,24,WOOD);box(x,0,23,3,4,2,TRIM)}
  cushion(0,4,8,24,32,4,IVORY)
  cushion(3,5,12,17,8,3,IVORY)
  line(0xf4c899,[6,10,15],[14,10,15])
  cushion(0,14,7,24,22,6,SAGE)
  [19,23,27,31].each do |d|
    line(AQUA[0],[1,d,13],[23,d,13])
    line(AQUA[1],[1,d+1,13],[23,d+1,13])
    line(SAGE[0],[24,d,12],[24,d,9])
  end
  cushion(0,13,12,24,5,2,AQUA)
  [3,19].each{|x|bead(x,4,19,GOLD[0])}
  # A stitched five-point sea star.
  ["...X...","...X...","XXXYXXX",".XYYYX.","..XYX..",".XX.XX.","X.....X"].each_with_index do |row,y|
    row.each_char.with_index do |c,x|
      ink(x+24,y+27,c=='X' ? 0xe97957 : 0xffdf82) unless c=='.'
    end
  end
  [6,10,15,19].each{|x|line(SAGE[1],[x,36,8],[x,36,11])}
end

pieces<<RoomArt.new('couch',40,20) do
  [1,35].product([1,15]).each{|a,b|box(a,b,0,4,4,6,DARK)}
  box(0,0,4,40,20,5,SAGE)
  [0,20].each do |a|
    cushion(a,0,8,20,6,15,SAGE)
    [a+5,a+14].each{|x|bead(x,6,17,0x96e6ca,SAGE[1])}
    cushion(a+2,6,8,16,14,4,AQUA)
  end
  [0,20].each do |x|
    line(AQUA[1],[x+4,19,12],[x+14,19,12])
    line(AQUA[0],[x+4,20,11],[x+14,20,11])
    line(SAGE[0],[x+2,6,21],[x+17,6,21])
  end
  [0,34].each{|a|cushion(a,3,8,6,17,8,SAGE)}
  [[6,PINK],[25,GOLD]].each do |a,c|
    cushion(a,6,12,8,4,9,c)
    line(c[0],[a+1,10,16],[a+5,10,16])
    line(c[0],[a+3,10,14],[a+3,10,18])
    line(c[1],[a+7,10,14],[a+7,10,19])
  end
end

pieces<<RoomArt.new('carpet',36,24) do
  [0,36].each do |a|
    2.step(22,2){|b|line(WOOD[1],[a,b,0],[a==0 ? -2 : 38,b,0])}
  end
  [INK,GOLD[2],NAVY[1],IVORY[2],SAGE[1],SAGE[2]].each_with_index do |c,i|
    patch(c,[[i,i,1],[36-i,i,1],[36-i,24-i,1],[i,24-i,1]])
  end
  [6,30].each{|a|[6,18].each{|b|bead(a,b,1,GOLD[0])}}
  # Pearl and coral star woven into a sea-green medallion.
  patch(NAVY[1],[[8,12,1],[18,4,1],[28,12,1],[18,20,1]],GOLD[0])
  [".....+.....","....+*.....","...+**.....","++****++..+",
   ".+**o*****.","..+**++....","..**.**....",".+*...**...",
   "........+.."].each_with_index do |row,y|
    row.each_char.with_index do |ch,x|
      c={'+' => IVORY[0], '*' => GOLD[2], 'o' => PINK[2]}[ch]
      ink(28+x,41+y,c) if c
    end
  end
end

pieces<<RoomArt.new('ladder',24,8) do
  [0,21].each{|a|box(a,4,0,3,4,36,WOOD)}
  5.step(31,8){|z|box(1,6,z,22,2,2,TRIM)}
  [0,21].each do |x|
    [0,31].each{|z|box(x,4,z,3,4,4,SAGE)}
    [3,34].each{|z|bead(x+1,8,z,GOLD[0])}
  end
  box(0,1,34,24,3,2,WOOD)
end

pieces<<RoomArt.new('mirror',24,8) do
  box(0,0,0,24,8,3,WOOD)
  box(2,2,3,20,4,30,DARK)
  box(1,0,31,22,7,3,TRIM)
  box(0,0,3,3,8,27,TRIM)
  box(21,1,3,3,7,27,WOOD)
  [INK,GOLD[2],SAGE[1],AQUA[2]].each_with_index do |c,i|
    patch(c,[[3+i,6,4+i],[21-i,6,4+i],[21-i,6,31-i],[3+i,6,31-i]])
  end
  0.upto(2){|j|line(AQUA[0],[6,6,14+j],[17,6,25+j])}
  line(AQUA[0],[7,6,10],[18,6,21])
  line(IVORY[0],[8,6,22],[12,6,26])
  line(WOOD[1],[24,5,6],[24,5,26])
  line(WOOD[0],[24,4,6],[24,4,26])
  [0,21].each do |x|
    [8,25].each{|z|bead(x+1,8,z,GOLD[0])}
  end
  box(8,2,33,8,4,3,GOLD)
  bead(12,6,36,IVORY[0],PINK[2])
end

pieces<<RoomArt.new('beanbag',24,24) do
  # Offset horizontal slices give the pouf a slumped, stitched back.
  0.upto(21) do |h|
    center=point(12,(12-h*0.4),h+1)
    rad=(22*Math.sqrt(1-((h-6)/16.0)**2)).round
    cx,cy=center
    (-rad..rad).each do |dx|
      dy=(Math.sqrt(rad**2-dx**2)*0.52).round
      c=dx>rad*0.52 ? 0x833d63 : dx< -rad*0.62 ? PINK[0] : dx>rad*0.16 ? PINK[1] : PINK[2]
      c=DEEP if h==0 || dx.abs==rad
      (cy-dy..cy+dy).each{|y|ink(cx+dx,y,c)}
      ink(cx+dx,cy-dy,INK)
      ink(cx+dx,cy+dy,c==PINK[2] ? PINK[0] : PINK[1]) if h==6 || h==19
    end
  end
  # Deep seat furrow, corded rim and tufted center.
  (-14..14).each do |x|
    y=(Math.sqrt(1-(x/14.0)**2)*6).round
    ink(31+x,34-y,0x8d3f5a)
    ink(31+x,35-y,PINK[1])
    ink(31+x,36+y,PINK[0])
    ink(31+x,37+y,0xda6574)
    ink(31+x,38+y,PINK[1])
    ink(31+x,39+y,PINK[0])
  end
  10.times{|y|ink(46-y/4,y+40,0xffb492);ink(47-y/4,y+40,0xb04f66)}
  5.times{|y|ink(45-y,y+50,0xb04f66)}
  line(0xda6574,[7,16,14],[12,16,14])
  bead(12,15,14,GOLD[0])
  # Lower piping and a broad crescent of shade give the seat a round base.
  64.times do |x|
    bottom = 63.downto(0).find{|y| @pixels[y][x]}
    next unless bottom
    ink(x,bottom,DEEP)
    if bottom>45
      ink(x,bottom-1,0x833d63)
      ink(x,bottom-2,PINK[1]) if x<40
      ink(x,bottom-3,0xda6574) if x.between?(25,35)
    end
  end
  @pixels.map(&:dup).each_with_index do |row,y|
    row.each_with_index do |color,x|
      next unless color
      [[0,1],[0,-1],[-1,0],[1,0]].each do |dx,dy|
        ink(x+dx,y+dy,INK) unless @pixels[y+dy][x+dx]
      end
    end
  end
end

def svg_doc(path,width,height,data)
  File.write(path, %Q{<svg xmlns="http://www.w3.org/2000/svg" width="#{width*8}" height="#{height*8}" viewBox="0 0 #{width} #{height}" shape-rendering="crispEdges">\n#{data}\n</svg>\n})
end

pieces.each{|s| svg_doc("#{OUT}/#{s.name}.svg",64,64,s.svg)}
svg_doc("#{OUT}/Lineup.svg",256,128,pieces.each_with_index.map{|p,i|p.svg((i%4)*64,(i/4)*64)}.join("\n"))
rows=pieces.each_slice(4).flat_map do |set|
  64.times.map{|j|set.flat_map{|p|p.pixels[j]}}
end
png("#{OUT}/Lineup.png",rows.flat_map{|r|[r.flat_map{|n|[n]*6}]*6})
