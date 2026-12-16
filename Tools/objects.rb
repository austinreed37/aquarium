# Aquarium • 2:1 pixel objects. The base of every object is at (32,46).
# Run with system Ruby. The PNGs and SVG use the same horizontal pixel runs.
require 'zlib'
require 'fileutils'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Objects'
FileUtils.mkdir_p(OUT)
INK = '383856'
CREAM = 'fff3c6'
PEARL = 'fffae1'
ICE = 'efffff'
GOLD = %w[804657 e38a52 ffda76 ffed9b]
OAK = %w[804657 aa615c d58b5b ffcf89]
WATER = %w[305a67 3c829f 51b1ba 70d8ce bcf7de]
JADE = %w[305a67 408485 6fc498 9de6bb d7f59a]
ROSE = %w[893f61 b65672 f28582 ffaf98]
IRIS = %w[645698 8772bd c7bef5 ede5ff]
SLATE = %w[454960 686d85 909fa5 c3d2c0 e1ead0]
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
  def stamp(x,y,rows,inks)
    rows.each_with_index do |row,j|
      row.each_char.with_index{|c,i| dot(x+i,y+j,inks.fetch(c)) unless c=='.'}
    end
  end
  def bubble(x,y,r)
    oval(x,y,r,r,WATER[3],WATER[1])
    rect(x-r+1,y-1,1,2,ICE)
    rect(x-1,y-r+1,r>2 ? 2 : 1,1,ICE)
  end
  def flower(x,y,p=ROSE)
    stamp(x-3,y-3,%w[..ooo.. ..olo.. oollkoo olllllo ooookoo ..olo.. ..ooo..],
      'o'=>p[0],'l'=>p[3],'k'=>p[2])
    rect(x-1,y-1,3,3,GOLD[2])
    dot(x-1,y-1,CREAM)
  end
  def leaf(x,y,u,v,w,p)
    # Three broad stepped lobes, rounded tip and one stroke of reflected light.
    dx=u-x
    dy=v-y
    n=[dx.abs,dy.abs].max
    pts=(0..n).map do |i|
      t=i.to_f/n
      [(x+t*dx).round,(y+t*dy).round,(w*Math.sin(Math::PI*t*0.94)**0.52).round]
    end
    pts.each{|a,b,r|oval(a,b,r,r,p[0])}
    pts[1...-1].each{|a,b,r|oval(a,b,r-1,r-1,p[2]) if r>0}
    pts[(n/2)...-2].each{|a,b,r|rect(a-r+2,b-1,[2,r-1].min,2,p[3]) if r>1}
    line(p[1],x,y,(x+u)/2,(y+v)/2)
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
  # A single swept crest, cream wing and broad coral bill.
  stamp(24,34,%w[
    .....###........
    ...##yyy##......
    ..#ywwwwyy#.....
    ..#yyyyyyy#.....
    ..#yyy##yy#.....
    .###yy##yy#...##
    #rrrr#yyyy####y#
    #bbbb#yyyywwyyy#
    .####yyywwwwyyy#
    ..#yyyyyooowyyo#
    ..#oyyyyyyyyyoo#
    ...#ooyyyyyooo#.
    ....##oooooo##..
    ......######....
  ],'#'=>INK,'y'=>GOLD[2],'o'=>GOLD[1],'w'=>CREAM,
    'r'=>ROSE[2],'b'=>ROSE[1])
end

draw('lamp') do
  # A pearl lantern with a fluted bell shade and wooden foot.
  oval(32,47,8,3,OAK[2],OAK[0])
  rect(30,40,5,7,OAK[0])
  rect(31,40,3,7,GOLD[2])
  oval(32,36,6,7,GOLD[2],GOLD[0])
  oval(31,35,4,5,CREAM)
  rect(29,34,2,3,PEARL)
  oval(32,23,2,2,GOLD[2],GOLD[0])
  poly(WATER[2],WATER[0],24,31,25,28,29,24,35,24,39,28,40,31,39,33,25,33)
  poly(WATER[3],nil,26,30,27,28,30,25,34,25,35,30)
  line(WATER[4],27,29,29,27,31,27)
  [27,32,37].each{|x|oval(x,32,3,2,WATER[3],WATER[0])}
  line(WATER[3],25,31,39,31)
end

draw('plant') do
  # A low terracotta planter and a fan of rounded paddle leaves.
  poly(ROSE[2],ROSE[0],21,38,43,38,40,47,36,50,28,50,24,47)
  poly(ROSE[1],nil,36,49,40,38,42,38,39,47)
  rect(26,43,2,3,ROSE[3])
  line(CREAM,25,47,30,48,36,48)
  oval(32,38,12,4,ROSE[3],ROSE[0])
  oval(32,37,10,3,OAK[0])
  leaf(32,36,32,22,5,JADE)
  leaf(31,36,20,26,4,WATER)
  leaf(32,36,46,26,4,JADE)
  leaf(31,37,26,31,4,JADE)
  leaf(34,37,39,32,4,WATER)
  flower(33,29)
end

draw('camera') do
  # Cream body, round glass lens and short splayed legs.
  [[22,47],[33,51],[42,46]].each do |x,y|
    [-1,0,1].each{|i|line(OAK[0],32+i,36,x+i,y)}
    line(OAK[2],32,36,x,y)
    rect(x-1,y,3,2,INK)
  end
  poly(WATER[1],INK,20,26,29,21,44,28,44,37,36,42,20,35)
  poly(PEARL,INK,20,26,29,21,44,28,35,33)
  poly(CREAM,INK,20,26,35,33,35,42,20,35)
  poly(WATER[3],WATER[0],20,31,35,38,35,42,20,35)
  line(WATER[3],37,39,42,36)
  rect(30,21,5,4,INK)
  rect(31,22,3,2,ROSE[2])
  rect(24,26,4,3,INK)
  rect(25,27,2,1,WATER[4])
  rect(31,33,3,3,GOLD[2])
  oval(26,36,6,6,INK)
  oval(26,36,5,5,WATER[2])
  oval(26,36,4,4,INK)
  rect(23,33,3,3,ICE)
  rect(27,38,2,1,WATER[3])
end

draw('bubbler') do
  # Pipe organ on an oval stand. Different colored glazed collars
  # distinguish the three notes without changing their bubble anchors.
  oval(32,48,15,6,OAK[2],OAK[0])
  oval(32,45,15,6,GOLD[3],OAK[0])
  [[24,34,43,ROSE],[32,30,46,WATER],[40,38,48,JADE]].each do |x,y,b,p|
    oval(x,b,4,2,p[2],p[0])
    rect(x-4,y,9,b-y,p[0])
    rect(x-3,y,7,b-y+1,p[2])
    rect(x+2,y,2,b-y,p[1])
    rect(x-2,y+3,1,b-y-3,p[3])
    oval(x,y+2,4,2,GOLD[2],GOLD[0])
    oval(x,y,4,2,GOLD[3],GOLD[0])
    oval(x,y,2,1,INK)
  end
  bubble(23,26,2)
  bubble(33,23,3)
  bubble(41,30,2)
end

draw('oyster') do
  # Fluted shell around a single oversized iridescent pearl.
  stamp(20,28,%w[
    ............oooooo.......
    .......ooooowwwwwwooo....
    ......owwwowwllwwowwwo...
    ....oowllwowllllowllwo...
    ...owwolllollwllolllwooo.
    ...owllollollwllollwowwwo
    ...owllollolwwllollollllo
    ....owllolllwwllllolllloo
    ....owwllollwwllllollwoo.
    .....owlllollwlllolllwo..
    ......owllolllllolllwo...
    .......owllllwllllllwo...
    ........ossssssssssso....
    .........ooooooooooo.....
  ],'o'=>ROSE[0],'l'=>ROSE[2],'w'=>ROSE[3],'s'=>ROSE[1])
  poly(ROSE[1],ROSE[0],20,44,43,43,40,49,37,49,35,52,29,52,27,50,24,50)
  oval(32,44,12,5,ROSE[3],ROSE[0])
  oval(32,44,9,3,ROSE[1])
  oval(32,40,6,6,IRIS[2],IRIS[0])
  oval(31,39,5,5,WATER[4])
  oval(31,38,4,4,PEARL)
  rect(29,36,3,3,ICE)
  rect(34,42,2,2,ICE)
end

draw('seaweed') do
  # The kelp forms an open arch with large, overlapping leaves.
  oval(32,46,22,7,JADE[1],JADE[0])
  leaf(25,45,10,24,5,WATER)
  leaf(37,43,56,18,5,JADE)
  leaf(33,45,40,4,7,WATER)
  leaf(26,44,20,9,7,JADE)
  leaf(26,43,30,25,5,JADE)
  leaf(38,45,47,33,7,WATER)
  leaf(21,44,11,37,5,JADE)
  [[18,33],[47,23],[36,41]].each{|x,y|flower(x,y)}
  [[14,47,6],[23,49,7],[42,49,7],[49,46,5]].each do |x,y,r|
    oval(x,y,r,4,SLATE[1],SLATE[0])
    oval(x-1,y-1,r-2,2,SLATE[3])
  end
  leaf(32,51,26,43,3,JADE)
  leaf(32,51,36,45,3,JADE)
end

draw('fountain') do
  # Low shell pool, sea-glass upper bowl and four ivory streams.
  oval(32,46,21,10,OAK[2],OAK[0])
  oval(32,43,21,10,GOLD[3],OAK[0])
  oval(32,43,18,8,WATER[2],WATER[0])
  oval(32,44,16,6,WATER[3])
  line(WATER[4],21,45,26,47,30,47)
  oval(32,41,8,4,WATER[1],WATER[0])
  rect(28,28,9,13,WATER[0])
  rect(29,28,7,13,WATER[2])
  rect(30,28,2,13,WATER[3])
  oval(32,30,14,7,ROSE[2],ROSE[0])
  oval(32,27,14,6,ROSE[3],ROSE[0])
  oval(32,27,11,4,WATER[3],WATER[0])
  [21,27,36,42].each_with_index do |x,i|
    y=i==0 || i==3 ? 29 : 32
    rect(x-1,y,3,13,WATER[4])
    rect(x-1,y,1,12,WATER[1])
    rect(x,y+1,1,6,ICE)
    oval(x,y+12,3,1,ICE)
  end
  oval(32,25,5,3,GOLD[2],OAK[0])
  oval(32,23,4,2,GOLD[3],OAK[0])
  oval(32,23,2,1,WATER[0])
  bubble(32,15,4)
  bubble(26,4,3)
  bubble(40,8,3)
end

draw('rock') do
  # A broad, flat resting place exactly 16 pixels above the base.
  poly(SLATE[1],SLATE[0],5,42,9,34,16,32,19,26,25,23,39,23,47,26,
    50,34,55,36,59,43,58,47,52,51,42,52,38,55,23,55,17,52,10,51,5,47)
  poly(SLATE[2],nil,6,42,10,35,21,30,37,33,35,42,31,50,21,51,11,48,6,47)
  poly(SLATE[0],nil,35,44,40,35,48,30,49,38,54,43,52,47,44,49,38,49)
  poly(SLATE[1],nil,39,43,43,36,48,34,47,41,45,45,39,47)
  poly(SLATE[3],SLATE[0],14,32,18,26,24,22,39,22,47,26,49,30,43,34,36,37,24,37,18,35)
  poly(SLATE[4],nil,17,31,20,27,25,24,35,24,28,28,26,31)
  line(SLATE[2],33,34,38,34,43,31)
  [[14,46,7],[26,50,8],[50,45,8]].each do |x,y,r|
    oval(x,y,r,5,SLATE[1],SLATE[0])
    oval(x-1,y-2,r-2,2,SLATE[3])
  end
  [[8,38],[12,36],[45,29],[50,34],[49,31]].each do |x,y|
    oval(x,y,3,2,JADE[1])
    oval(x-1,y-1,2,1,JADE[2])
  end
  flower(47,28)
  stamp(16,36,%w[.....oo..... ....ollo.... ....ollo.... oooowllooooo
    ollllllllllo .oolllwlloo. ...ollllo... ..ollolllo.. ..oloooolo..
    ..oo....oo..],'o'=>ROSE[0],'l'=>ROSE[2],'w'=>CREAM)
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
