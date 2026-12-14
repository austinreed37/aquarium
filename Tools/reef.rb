# frozen_string_literal: true
# Aquarium reef detail atlas. Each native pixel is a single character.
# The 8x preview and SVG use the same original runs as the runtime PNG.
require 'zlib'
require 'fileutils'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Reef'
FileUtils.mkdir_p(OUT)
PIGMENTS = {
  '#'=>'173947', '0'=>'22505c', '1'=>'336878', '2'=>'548899',
  '3'=>'83aeb4', '4'=>'b1d2ca', '5'=>'dae8cb', '*'=>'fff6d4',
  'g'=>'18635f', 'a'=>'248576', 'b'=>'47a97e', 'c'=>'81ca79',
  'd'=>'c6e584', 'x'=>'469e9c', 'y'=>'74d7bc', 'z'=>'bbf8c7',
  'r'=>'9c404f', 's'=>'cc5054', 't'=>'f97762', 'u'=>'ffad77',
  'v'=>'ffd793', 'p'=>'bf6082', 'q'=>'ec88a0', 'w'=>'ffc1b7',
  'j'=>'594579', 'k'=>'8652a3', 'l'=>'ac70cc', 'm'=>'e69bdd',
  'o'=>'9a553d', 'h'=>'cf7838', 'i'=>'f29f3f', 'f'=>'ffca58'
}.freeze
TILES = {}
def tile(id, *lines)
  plane = Array.new(32) { Array.new(32) }
  width = lines.map(&:length).max
  first = id.start_with?('hanging-') ? 2 : 30-lines.length
  raise "Outside cell: #{id}" unless first>=1 && first+lines.size<=31 && width<=30
  lines.each_with_index do |row,y|
    row.chars.each_with_index do |v,x|
      plane[first+y][16-width/2+x]=PIGMENTS.fetch(v) unless v=='.'
    end
  end
  TILES[id] = plane
end

# Row 0 • Tide-worn stones, all different sizes.
tile('chip',
  '.###.',
  '#431#',
  '.###.')
tile('pebbles',
  '....###..',
  '...#541#.',
  '.####32##',
  '#431#10##',
  '.###.###.')
tile('moss-rock',
  '.....###.......',
  '...##cdc##.....',
  '..#dbbabca##...',
  '.#cbaag4ab31#..',
  '.#ag4433gb21#..',
  '#g4322221a211#.',
  '#3222111121000#',
  '.##211001000##.',
  '...#########...')
tile('basalt-cluster',
  '...........###.......',
  '.........##454##.....',
  '........#543331#.....',
  '.......#44322111#....',
  '.....###32112101#....',
  '...##343#21021010#...',
  '..#55332#12111010##..',
  '..#433211#10100#321#.',
  '.#3322110#1100#4311#.',
  '.#212100###00#322100#',
  '#11010##443###11000#.',
  '.####3353321#0000##..',
  '....#332211000###....',
  '.....##11000##.......',
  '.......#####.........')

# Row 1 • Branches, soft coral, a fan with open lace, and tube sponges.
tile('fire-coral',
  '......#....',
  '..#..#u#...',
  '.#u#.#t#...',
  '.#t#.#t#.#.',
  '.#s###s##u#',
  '..#ttsrrst#',
  '...##ts###.',
  '....#sr#...',
  '...#srt#...',
  '....###....')
tile('rose-coral',
  '.......##......',
  '......#ww#.....',
  '...##.#wq#..##.',
  '..#ww##qp#.#ww#',
  '..#wq##wp##wqp#',
  '..#qp##qp##qp#.',
  '...#p##qr#qp#..',
  '.##.###pr#pr##.',
  '#ww##ww#r##ww#.',
  '#wqp#wqp##wqp#.',
  '.#qpp#qp#qpp#..',
  '..##pr#qppr#...',
  '....##rqpr#....',
  '.....#pqr#.....',
  '......###......')
tile('lace-fan',
  '.............m........',
  '.........m..mlk...m...',
  '......m.ml..lkl..ml...',
  '.....ml..lk.lk..lk.m..',
  '..m..lk.m.klk..ll.ml..',
  '..lm.lk.lk.kl.kl.lk...',
  'm..kl.kklk.klk.llk..m.',
  'lm..llj..lk.kllk..mlk.',
  '.llk.kkm.kl.jk..mlk...',
  '...lk.jkl.k.lk.llk..m.',
  'm..kj..klkk.kl.jk..mlk',
  '.llk.kl.kkklkkklk.lk..',
  '...lk.lk.jklk..kklk...',
  '..m..kllk.jlk.llj...m.',
  '..llk..klkjklkj...mlk.',
  '....klkk.kljklk.klk...',
  '.......lk.jkljklk.....',
  '.........#klj#........',
  '.........#lkj#........',
  '........#llkkj#.......',
  '.......#klkjjkj#......',
  '........#######.......')
tile('sun-sponges',
  '...........#####............',
  '..........#vfffih#..........',
  '.........#vf###oih#.........',
  '.........#fi#oo#hh#.........',
  '.........#ivfiiioh#.........',
  '..........#fiffih#..........',
  '..........#iiihho#..........',
  '.....####.#fihhho#....###...',
  '...##vffi##ifihho#..##vfi#..',
  '..#vf###hh#fihhio#.#vf##ih#.',
  '..#ii#o#oh#fihhho##fi#o#hh#.',
  '..#ifiiioh#ihioho##ifiiho#..',
  '...#iffih#ifihoho##fiifoh#..',
  '...#fiihh#fihhho##ifihho#...',
  '....#iifoh#i####o#fihhio#...',
  '....#fiihh##vffi##iihho#....',
  '.....#ifi#vf###oih#fihh#....',
  '.....#fih#fi#oo#hh#iiio#....',
  '......#ii#ifvffiih#fih#.....',
  '......#hi##ifiiho#iihh#.....',
  '.......#fh#ffiihh#fih#......',
  '......###i#fiihho#ho#.......',
  '....##vfh##iifiho#io##......',
  '....#f##ih#fiihoh##ffi#.....',
  '....#ffioh#iiihho#f##hh#....',
  '.....#iih#fihihoo#fiih#.....',
  '......##hoohhhooohho##......',
  '........############........')

# Row 2 • Hanging forms, then rooted forms.
tile('hanging-velvet',
  '..cc...db.c..',
  '.cbbaacbcbbac',
  'gabggbbaagba.',
  '.gg.baag..ga.',
  '.ba..ag...bg.',
  '.ag..ba....g.',
  '..g..gab.....',
  '.....ga......',
  '.....b.......',
  '.....g.......')
tile('hanging-pearls',
  '..cd..bc...cy...bc..',
  '.cabgacbcxabbccbbcg.',
  'bggaaggaxgaagaagag..',
  '..gbg..ga..ag..g..x.',
  '.ba.g..yg..b...ag...',
  '.ga.xg.xa..ag...ag..',
  '.g..ga..g..g...cbg..',
  'bc...ag.yg...g.ga...',
  'ag...cg.ga...a..g...',
  '.g..bg...ag.bag.yg..',
  '....ag...ba.ag..ga..',
  '....g....ag.g....g..',
  '...ba...ga..x....g..',
  '...ga...gb..ag......',
  '....g..bgg...a......',
  '.......ag....x......',
  '.......g............',
  '......yx............',
  '......xg............',
  '.......g............')
tile('moss-tuft',
  '......d............',
  '.....cb....c.......',
  '.....bb...db...d...',
  '..c..ba...bc..cb...',
  '..bc.bag.cb...ba...',
  '..ab..ag.bc..ab..c.',
  '...bc.ga.ba..ag.cb.',
  '.c.ba.aa.ab..ag.ba.',
  'cb.agg.aagbdag.bc..',
  '.bc.ba.gaacbga.ab..',
  '..bgaaggbbbaagab.dc',
  '..abaagbbaagaabcba.',
  '.gcbaagagaggbabag..',
  '..gabgaggggaagag...',
  '...ggggg00gggg.....')
tile('ribbon-algae',
  '.................z..........',
  '................yx..........',
  '...............yxg..........',
  '...............xg...........',
  '.......c.......yg......y....',
  '......cb.......yx.....yx....',
  '.....cba........xg...yxg....',
  '.....ba.........yg...xg.....',
  '.....ab.........xg..yx......',
  '..y..bcg.......yx...xg......',
  '..xy..abg......xg...yx...b..',
  '...xg..ba.....yx....yxg.ba..',
  '...yg..ab...c.xg.....xggbg..',
  '...yx...g..cb.yx......ga....',
  '...xg..ba..ba.yxg.....ag....',
  '..yx..cba..ag..yx...cbg..y..',
  '..xg..ba....bg..xg..ba..yx..',
  '..yx..ab...cbg..yg..ag..xa..',
  '...xg..ag..ba..yxg..ab.yx...',
  '...yg..cbg.ba..xg..bag.xg...',
  '....yx..bagag..yx..ba.yx....',
  '.cb..xg.gbaabg.gxg.bg.xg.cb.',
  '..ba.yxg.abgag.gyx.abgx.cb..',
  '..gbg.xy.gaaga.gxgbbaxgba...',
  '...bbgxgg.gbagaxgagabggag...',
  '....abgxxgabgggagbaagbg.....',
  '.....gggggg0ggg0gggggg......',
  '.........000000000..........')

# Row 3 • Small details scattered on the floor.
tile('moon-shell',
  '.....###.....',
  '...##*vv##...',
  '..#**uuuvv#..',
  '.#*vvooouv#..',
  '.#vuo#vuovv#.',
  '.#uuouu#ovv#.',
  '#*vuo##ouu#..',
  '#vuuooouu#...',
  '.###ooo##....',
  '....###......')
tile('anemone',
  '......w.......w...',
  '...w..qp..w..wq...',
  '...qp..q..qp.qp.w.',
  '.w..q..pp..q.pp.q.',
  '.qq.p..pq..p.q.qp.',
  '..pqqp..qppppq.q..',
  'w..pqqpqppqpqqp.w.',
  '.qq.pqwwqqqqqpqqp.',
  '..ppqwwvvuwwpqpp..',
  '...prquoffuqprr...',
  '...#rrppppprrr#...',
  '....##rrrpppr#....',
  '....#pppprrrr#....',
  '.....########.....')
tile('eelgrass',
  '.......c..........',
  '......bc..........',
  '......ba...y......',
  '..c...ga...yxg....',
  '..ba..gb....xg....',
  '..bb..ba....yxg...',
  '...ba.ba.....xg.c.',
  '...ab.ag..c..x.cb.',
  '....b.gacba.xy.ba.',
  '..y.ag.abba.x.ba..',
  '..yx.gba.ba.x.ag..',
  '...xgaab.ga.agb...',
  '.c..xygbg.g.xga.y.',
  '.bc..xxagbgxgabxy.',
  '..bbggaggbgagggg..',
  '...ggaaaababggg...',
  '.....gggggggg.....')
tile('sun-star',
  '...........##.....',
  '..........#ut#....',
  '.........#vt#.....',
  '..####..#utts#....',
  '.#utttu#ttst#####.',
  '..#stututttstttur#',
  '...##sttvvttssr##.',
  '.....#stttttrs#...',
  '....#tussrstts#...',
  '...#utsr##rsut#...',
  '..#tsr#...#rst#...',
  '...##......###....')

def chunk(type,data)
  [data.size].pack('N')+type+data+[Zlib.crc32(type+data)].pack('N')
end
def png(path,rows,zoom)
  pixels=rows.map { |row| ("\0".b + row.map { |ink| [ink ? ink+'ff' : '00000000'].pack('H*')*zoom }.join)*zoom }.join
  side=128*zoom
  File.binwrite(path,"\x89PNG\r\n\x1A\n".b+chunk('IHDR',[side,side,8,6,0,0,0].pack('NNCCCCC'))+
    chunk('sRGB',[0].pack('C'))+chunk('IDAT',Zlib.deflate(pixels,9))+chunk('IEND',''))
end
raise 'Expected 16 cells' unless TILES.size==16
atlas=Array.new(128) { Array.new(128) }
svg=['<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 128 128" shape-rendering="crispEdges">']
TILES.each_with_index do |(name,cell),index|
  x0,y0=index%4*32,index/4*32
  paths=Hash.new { |h,k| h[k]=+'' }
  cell.each_with_index do |r,y|
    atlas[y0+y][x0,32]=r
    x=0
    r.chunk { |v| v || '-' }.each do |ink,run|
      w=run.size
      paths[ink] << "M#{x+x0} #{y+y0}h#{w}v1h-#{w}Z" if ink!='-'
      x+=w
    end
  end
  xs=cell.transpose.each_index.select { |x| cell.any? { |row| row[x] } }
  ys=cell.each_index.select { |y| cell[y].any? }
  raise "Bad anchor #{name}" unless name.start_with?('hanging-') ? ys.min==2 : ys.max==29
  puts "#{name} #{xs.max-xs.min+1}×#{ys.max-ys.min+1}, x #{xs.min}..#{xs.max} y #{ys.min}..#{ys.max}"
  svg << %Q[<g id="#{name}">]
  paths.each { |ink,d| svg << %Q[<path fill="##{ink}" d="#{d}"/>] }
  svg << '</g>'
end
File.write("#{OUT}/Reef.svg",(svg+['</svg>']).join("\n"))
png('Art/Reef.png',atlas,1)
png("#{OUT}/Reef.png",atlas,8)
