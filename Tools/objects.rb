# Aquarium • 2:1 pixel objects. The base of every object is at (32,46).
# Run with system Ruby. The PNGs and SVG use the same horizontal pixel runs.
require 'zlib'
require 'fileutils'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Objects'
FileUtils.mkdir_p(OUT)
INK = '302638'
MILK = 'fff8d6'
ICE = 'f2ffff'
GOLD = %w[7d4241 b76537 e79b41 ffb855 ffe789 fff4be]
WOOD = %w[5e3943 884745 ad6043 c37b56 e99f66 ffc78d]
WATER = %w[1b405b 225c75 267e8e 338e9c 6bd1bc b7f6dc]
JADE = %w[1c454a 286459 38896b 54ac73 9bd57a d8ec8b]
CORAL = %w[692f4a 9f4057 d45c65 f78778 ffba9b ffdbb1]
LILAC = %w[3e385e 60517a 866f98 b098b0 d7bdc4 f6e7dc]
SLATE = %w[313854 4a4f6d 686f89 8899a5 b9c7c2 e1e9d6]
def png(path, rows)
  def chunk(type, data)
    [data.bytesize].pack('N') + type + data + [Zlib.crc32(type+data)].pack('N')
  end
  colors = Hash.new { |h,col| h[col] = col ? [col+'ff'].pack('H*') : "\0"*4 }
  str = rows.map { |r| "\0"+r.map { |pix| colors[pix] }.join }.join
  File.binwrite(path, "\x89PNG\r\n\x1a\n".b +
    chunk('IHDR',[rows.first.size,rows.size,8,6,0,0,0].pack('NNCCCCC')) +
    chunk('IDAT',Zlib::Deflate.deflate(str,9)) + chunk('IEND',''))
end

class Tile
  attr_reader :rows
  def initialize
    @rows = Array.new(64) { Array.new(64) }
  end
  def dot(x,y,c)
    raise "Pixel outside tile: #{x}, #{y}" unless (0...64).cover?(x) && (0...64).cover?(y)
    rows[y][x] = c
  end
  def rect(x,y,w,h,c)
    h.times { |dy| w.times { |dx| dot(x+dx,y+dy,c) } }
  end
  def line(c,*pts)
    pts.each_slice(2).each_cons(2) do |(x,y),(a,b)|
      n = [(x-a).abs,(y-b).abs,1].max
      (0..n).each do |i|
        dot((x+(a-x)*i.to_f/n).round,(y+(b-y)*i.to_f/n).round,c)
      end
    end
  end
  def poly(fill,edge,*coords)
    pts = coords.each_slice(2).to_a
    pts << pts.first
    (pts.map(&:last).min...pts.map(&:last).max).each do |y|
      xs = pts.each_cons(2).map do |(a,b),(u,v)|
        next unless y >= [b,v].min && y < [b,v].max
        (a+(u-a)*(y-b).to_f/(v-b)).round
      end.compact.sort
      xs.each_slice(2) { |l,r| rect(l,y,r-l+1,1,fill) }
    end
    line(edge || fill,*pts.flatten)
  end
  def oval(x,y,w,h,col,edge=nil)
    return rect(x-w,y,w*2+1,1,col) if h.zero?
    (-h..h).each do |i|
      dx = (w*Math.sqrt(1-(i/(h+0.32))**2)).round
      rect(x-dx,y+i,dx*2+1,1,edge || col)
    end
    oval(x,y,w-1,h-1,col) if edge && w > 0 && h > 0
  end
  def drop(x,y,r,palette=WATER)
    oval(x,y,r,r,palette[2],INK)
    oval(x-1,y-1,r-2,r-2,palette[4])
    rect(x-r/2,y-r/2,[1,r/3].max,[1,r/3].max,ICE)
  end
  # A box starts at the topmost corner of its top plane.
  def box(x,y,u,v,h,palette,side=palette[1],front=palette[2],top=palette[4])
    a,b = x+u,y+u/2
    f,g = x+u-v,y+(u+v)/2
    l,m = x-v,y+v/2
    poly(front,INK,l,m,f,g,f,g+h,l,m+h)
    poly(side,INK,f,g,a,b,a,b+h,f,g+h)
    poly(top,INK,x,y,a,b,f,g,l,m)
    line(palette[5],l+2,m,f-1,g-1)
    line(palette[3],f+1,g+1,f+1,g+h-1) if h>2
  end
  def drum(x,y,w,h,depth,p)
    oval(x,y+depth,w,h,p[1],INK)
    rect(x-w,y,2*w+1,depth,INK)
    rect(x-w+1,y,2*w-1,depth,p[1])
    rect(x-w+2,y,w+2,depth+1,p[2])
    rect(x-w/2,y,3,depth+h-1,p[3])
    oval(x,y,w,h,p[4],INK)
    line(p[5],x-w+2,y+1,x-w/2,y+h-1,x+2,y+h-1)
  end
  def bubble(x,y,r)
    oval(x,y,r,r,WATER[4],WATER[0])
    oval(x+1,y-1,r-1,r-1,WATER[2])
    rect(x-r+1,y-1,1,2,WATER[5])
    rect(x-1,y-r+1,[1,r/2].max,1,ICE)
    rect(x+1,y+1,1,1,WATER[5]) if r>=3
  end
  def sparkle(x,y,c)
    rect(x,y-2,1,5,c); rect(x-1,y,3,1,c)
  end
  def svg
    paths=Hash.new { |h,k| h[k] = '' }
    rows.each_with_index do |r,y|
      x=0
      r.chunk { |v| v || '-' }.each do |col,run|
        w = run.length
        paths[col] << "M#{x} #{y}h#{w}v1h-#{w}Z" if col != '-'
        x+=w
      end
    end
    paths.map { |col,d| %Q[<path fill="##{col}" d="#{d}"/>] }.join("\n")
  end
end
TILES = {}
def draw(name, &block)
  tile = Tile.new
  tile.instance_eval(&block)
  png("Art/prop-#{name}.png",tile.rows)
  TILES[name]=tile
end

draw('duck') do
  # One toy, about half Pip's height. Keep the eye and bill legible at 1×.
  inks = {'#'=>INK, 'y'=>GOLD[4], 'o'=>GOLD[3], 'a'=>GOLD[2],
          'w'=>GOLD[5], 'r'=>CORAL[3], 'b'=>CORAL[2], '*'=>ICE}
  %w[
    .....##.#.......
    ...##yy#o#......
    ..#ywwyyyo#.....
    ..#wyyyyyo#.....
    ..#yyyy*#o#.....
    .###yyy##o#...#.
    #rwrr#yyr#..##y#
    #bbbb#yo####wyo#
    .####oooyyyyyoa#
    ..#yyyaoywwyoa#.
    ..#owyoyyyyooa#.
    ...#oyyaoooaa#..
    ....#ooaaaa##...
    .....######.....
  ].each_with_index do |row,y|
    row.chars.each_with_index { |c,x| dot(24+x,34+y,inks.fetch(c)) unless c == '.' }
  end
end

draw('lamp') do
  # Brass lantern with a glowing glass pane and sea-green roof.
  box(32,40,8,8,2,WOOD)
  box(32,38,7,7,2,GOLD)
  box(32,36,6,6,2,WATER)
  box(32,26,6,6,11,GOLD,GOLD[3],GOLD[5],MILK)
  poly(MILK,nil,27,31,31,33,31,39,27,37)
  rect(28,33,2,4,ICE)
  poly(GOLD[4],nil,33,33,37,31,37,37,33,39)
  line(WOOD[2],26,34,32,37,38,34)
  line(INK,32,32,32,43)
  line(GOLD[3],31,34,31,39)
  box(32,22,8,8,2,WATER)
  poly(WATER[3],INK,24,26,32,23,40,26,32,30)
  line(WATER[5],26,26,31,24)
  line(WATER[2],32,24,32,29,38,26)
  line(GOLD[3],25,28,32,31,39,28)
  drop(32,23,2,GOLD)
end

class Tile
  def frond(x,y,m,n,u,v,w,p)
    # Bent leaves in three bands with a scalloped highlight.
    edge=[]; high=[]; low=[]; mid=[]
    (0..22).each do |i|
      t=i/22.0; s=1-t
      a=(s*s*x + 2*s*t*m+t*t*u).round
      b=(s*s*y + 2*s*t*n+t*t*v).round
      d=(w*Math.sin(t*Math::PI)**0.68*(i%5==0 ? 0.79 : 1)).round
      mid << [a,b]
      high << [a-d,b]
      low << [a+d,b]
    end
    poly(p[2],INK,*(high+low.reverse).flatten)
    line(p[4],*high[2..19].map { |a,b| [a+1,b] }.flatten)
    line(p[3],*mid[0..19].flatten)
    line(p[1],*low[4..18].map { |a,b| [a-1,b] }.flatten)
  end
end
draw('plant') do
  # A small pot with a flared lip and a two-tone spray of kelp.
  poly(CORAL[2],INK,22,37,32,42,42,37,40,46,32,50,24,46)
  poly(CORAL[1],nil,33,43,41,39,39,45,33,48)
  line(CORAL[3],24,40,25,45,30,47)
  line(GOLD[4],25,44,32,47,39,44)
  line(CORAL[0],32,42,32,49)
  box(32,31,11,11,2,WOOD,CORAL[1],CORAL[3],CORAL[4])
  poly(WOOD[0],CORAL[1],23,36,32,32,41,36,32,40)
  frond(32,36,21,27,26,21,3,WATER)
  frond(34,36,42,28,40,22,3,JADE)
  frond(30,36,23,33,19,26,3,JADE)
  frond(34,36,45,31,46,26,3,WATER)
  frond(31,36,30,25,35,20,3,JADE)
  frond(35,37,37,31,40,30,2,WATER)
  frond(31,37,26,35,25,29,2,WATER)
  [[23,28],[38,25],[33,33]].each { |a,b| drop(a,b,2,CORAL) }
end

draw('camera') do
  # Teak tripod under a mint instant camera.
  [[22,46],[33,51],[42,45]].each do |x,y|
    [-1,1].each { |i| line(INK,32+i,35,x+i,y) }
    line(INK,32,36,x,y+1)
    line(WOOD[3],32,35,x,y)
    rect(x-1,y,3,2,INK); dot(x,y,GOLD[3])
  end
  box(31,32,7,5,3,WOOD)
  box(29,22,15,9,9,WATER)
  poly(WATER[4],INK,20,26,35,33,35,36,20,29)
  poly(WATER[2],INK,35,33,44,29,44,32,35,36)
  line(WATER[5],21,27,34,33)
  line(GOLD[4],21,33,35,40,43,36)
  line(WATER[4],21,34,35,41,43,37)
  line(INK,37,37,42,35)
  box(28,21,6,4,2,SLATE)
  rect(26,24,3,2,INK); dot(27,24,WATER[4])
  drum(37,27,2,1,1,CORAL)
  poly(MILK,INK,30,31,34,33,34,36,30,34)
  line(ICE,31,32,33,33)
  oval(28,34,5,5,WATER[1],INK)
  oval(26,36,5,5,GOLD[3],INK)
  oval(26,36,4,4,LILAC[2],GOLD[5])
  oval(26,36,3,3,WATER[0],INK)
  rect(24,34,2,2,ICE); rect(27,37,2,1,WATER[4])
end

draw('bubbler') do
  # Graduated organ pipes on a tiled copper plinth.
  box(27,36,20,10,3,WOOD)
  box(27,34,20,10,2,WATER)
  line(GOLD[3],18,42,37,51,46,47)
  [[24,34,42],[32,30,46],[40,38,49]].each do |x,y,b|
    drum(x,b-2,4,2,2,WATER)
    drum(x,y+1,3,2,b-y-3,GOLD)
    rect(x-2,y+3,1,b-y-5,GOLD[4])
    drum(x,y+2,4,2,2,WATER)
    drum(x,y,4,2,1,GOLD)
    oval(x,y,2,1,INK)
    rect(x-1,y,2,1,WATER[2])
  end
  [[23,28,2],[26,22,1],[32,23,3],[42,31,2],[39,26,1]].each { |x,y,r| bubble(x,y,r) }
end

draw('oyster') do
  # Fluted shell and a pearl small enough to sit in the lower valve.
  poly(CORAL[3],INK,25,41,24,35,26,32,29,32,31,30,34,30,36,28,39,29,40,32,43,33,44,37,42,42,37,44)
  poly(CORAL[4],nil,25,36,27,33,30,33,32,31,35,31,37,29,39,31,42,34,43,37,40,41,30,42)
  [[26,35],[30,32],[35,30],[40,32],[43,36]].each do |x,y|
    line(CORAL[2],x,y,33,42)
    line(CORAL[5],x+1,y+1,34,41)
  end
  line(CORAL[1],25,39,32,41,42,40)
  poly(CORAL[2],INK,20,44,22,41,30,39,40,40,44,43,42,47,39,47,37,50,33,50,30,52,26,51,24,49,21,48)
  line(CORAL[0],25,46,26,50); line(CORAL[0],32,47,32,50)
  poly(CORAL[5],INK,20,44,23,41,30,39,39,40,44,43,39,45,36,48,32,47,29,49,25,47,22,47)
  oval(32,43,8,3,LILAC[1])
  oval(31,42,7,2,CORAL[1])
  oval(32,40,5,5,LILAC[3],LILAC[0])
  oval(32,40,4,4,WATER[4])
  oval(32,39,4,3,WATER[5])
  oval(31,39,3,3,'ffe6df')
  rect(29,37,3,2,ICE); rect(33,40,2,1,MILK)
  sparkle(39,35,MILK)
end

draw('seaweed') do
  oval(32,46,21,7,WATER[0],INK)
  oval(32,44,19,6,JADE[1])
  # Ribbon kelp and a little branching fan of fire coral.
  def ribbon(sides,p)
    left=[]; right=[]; light=[]; seam=[]
    sides.each_cons(2) do |(x,y,w),(u,v,z)|
      (y-v).times do |i|
        t=i.to_f/(y-v)
        a=(x+t*(u-x)).round
        b=y-i
        d=(w+t*(z-w)).round
        left << [a-d,b]
        right << [a+d,b]
        light << [a-d+1,b]
        seam << [a,b]
      end
    end
    poly(p[2],INK,*(left+right.reverse).flatten)
    line(p[4],*light[0...-2].flatten)
    line(p[3],*seam[1...-4].flatten)
    line(p[1],*right[2...-4].map { |x,y| [x-1,y] }.flatten)
  end
  ribbon([[18,43,2],[19,34,4],[12,25,4],[12,20,3],[15,14,1]],WATER)
  ribbon([[39,46,2],[44,37,2],[46,33,4],[44,24,5],[38,16,4],[38,8,2],[41,1,1]],JADE)
  ribbon([[44,46,1],[52,32,4],[50,28,4],[51,21,3],[56,15,1]],WATER)
  ribbon([[31,47,2],[31,36,4],[24,26,5],[22,18,5],[26,10,4],[23,3,1]],JADE)
  ribbon([[32,49,2],[36,38,5],[33,30,4],[35,22,3],[34,16,1]],WATER)
  ribbon([[20,48,1],[24,41,4],[19,32,3],[20,26,1]],JADE)
  [[42,48,45,42,44,35,48,30],[45,41,40,38,40,34],[45,42,51,39,53,35],[14,47,12,37,8,35,8,31],[12,41,16,37,16,34]].each do |l|
    [-2,-1,0,1,2].each { |i| line(CORAL[0],*l.each_slice(2).map { |x,y| [x+i,y] }.flatten) }
    [-1,0,1].each { |i| line(CORAL[3-i],*l.each_slice(2).map { |x,y| [x+i,y] }.flatten) }
    rect(l[-2]-1,l[-1],2,2,CORAL[5])
  end
  [[13,46,4],[19,49,4],[26,48,3],[28,52,2],[44,48,5],[38,51,3],[32,50,4]].each do |x,y,r|
    oval(x,y,r+1,r-1,SLATE[2],INK)
    rect(x-r/2,y-r+2,r,1,SLATE[4])
  end
  [[24,42],[36,39],[27,45],[15,44]].each { |x,y| drop(x,y,2,GOLD) }
end

draw('fountain') do
  # Stacked ceramic tiers and gold spillways.
  box(32,31,21,21,5,WATER)
  box(32,29,20,20,4,CORAL)
  line(GOLD[4],13,41,32,50,51,41)
  poly(WATER[3],INK,32,31,48,39,32,47,16,39)
  line(WATER[5],19,39,32,45,45,39)
  drum(32,35,11,5,4,GOLD)
  drum(32,28,7,3,7,WATER)
  drum(32,27,13,6,4,CORAL)
  oval(32,27,10,4,WATER[3],INK)
  line(WATER[5],24,27,30,30,36,29)
  [23,28,36,41].each_with_index do |x,i|
    y = i==0 || i==3 ? 29 : 32
    rect(x-1,y,3,10,WATER[2]);rect(x-1,y,2,9,WATER[4])
    rect(x-1,y+1,1,4,ICE);rect(x-2,y+9,5,1,WATER[5])
  end
  drum(32,23,5,2,4,GOLD)
  oval(32,23,3,1,WATER[0])
  [[32,16,4],[26,6,3],[40,10,3],[38,19,2]].each { |x,y,r| bubble(x,y,r) }
end

draw('rock') do
  # Layered basalt outcrop with a little sea star and barnacles.
  poly(SLATE[1],INK,5,41,10,33,18,31,21,24,39,21,48,25,53,34,56,36,59,45,45,52,30,56,14,51,12,48,6,47)
  poly(SLATE[2],nil,6,41,11,34,22,33,31,37,31,45,22,51,14,50,12,47,7,46)
  poly(SLATE[0],nil,35,39,46,34,52,32,52,39,57,40,56,44,48,49,37,52)
  poly(SLATE[3],INK,15,37,20,26,26,30,38,34,34,46,19,43)
  poly(SLATE[2],INK,38,34,48,26,52,33,48,40,34,46)
  poly(SLATE[4],INK,19,28,22,24,37,21,46,24,48,27,38,35,30,34)
  poly(SLATE[5],nil,22,27,24,25,36,23,28,27,26,30)
  line(SLATE[3],32,32,38,33,44,28)
  line(SLATE[0],42,32,41,37,44,38,41,41)
  line(SLATE[4],20,31,18,37,21,39)
  poly(SLATE[2],INK,11,47,16,42,22,40,31,44,38,44,41,49,33,55,23,54,16,51)
  poly(SLATE[3],nil,13,47,18,43,22,41,31,45,37,45,39,48,28,50,19,50)
  poly(SLATE[4],nil,14,47,21,42,28,45,23,47)
  line(SLATE[1],14,49,22,51,30,52,39,49)
  [[45,44,5],[52,42,4],[11,42,4],[39,51,3]].each do |x,y,r|
    oval(x,y,r,r-1,SLATE[2],INK)
    oval(x-1,y-1,r-2,r-3,SLATE[4])
  end
  [[40,26],[31,29],[27,37],[21,34],[33,47],[27,48],[45,34]].each { |x,y| rect(x,y,2,1,SLATE[2]) }
  poly(CORAL[3],CORAL[0],16,40,20,40,23,36,24,40,29,41,25,43,26,47,22,44,18,46,19,43)
  line(GOLD[4],20,41,23,42,26,41); rect(22,40,2,2,CORAL[5])
  line(SLATE[3],40,25,44,27,40,30)
  line(SLATE[1],34,36,32,38,32,42)
  line(SLATE[2],36,36,34,39,34,42)
  rect(24,27,2,1,SLATE[3]); rect(29,25,2,1,SLATE[3])
  line(WATER[1],9,36,12,34,16,34)
  line(WATER[3],10,36,12,35,15,35)
  line(WATER[4],11,36,13,36)
  line(WATER[1],49,32,50,34,49,38)
  rect(49,35,1,2,JADE[3])
end

# Arrange the editable pixel runs as nine named groups for Pixelmator Pro.
def sheet
  rows = Array.new(192) { Array.new(192) }
  svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="1536" viewBox="0 0 192 192" shape-rendering="crispEdges">']
  TILES.each_with_index do |(id,tile),i|
    x,y=(i%3)*64,(i/3)*64
    File.write("#{OUT}/#{id}.svg",
      %Q[<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64" shape-rendering="crispEdges"><g id="#{id}">\n#{tile.svg}\n</g></svg>])
    tile.rows.each_with_index { |r,j| rows[y+j][x,64]=r }
    svg << %Q[<g id="#{id}" transform="translate(#{x} #{y})">\n#{tile.svg}\n</g>]
  end
  File.write("#{OUT}/Objects.svg",(svg+['</svg>']).join("\n"))
  png("#{OUT}/Objects.png",rows.flat_map { |r| [r.flat_map { |p| [p]*6 }]*6 })
  png("#{OUT}/study.png",rows.flat_map { |r| [r.flat_map { |p| [p || 'e9ece6']*5 }]*5 })
end
sheet
