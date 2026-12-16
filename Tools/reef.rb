# frozen_string_literal: true
# Aquarium reef detail atlas. Each native pixel is a single character.
# The 8x preview and SVG use the same original runs as the runtime PNG.
require 'zlib'
require 'fileutils'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Reef'
FileUtils.mkdir_p(OUT)
# A few families of related inks. The darkest shade of each material
# outlines its silhouettes instead of surrounding everything in black.
PIGMENTS = {
  '#'=>'454960','1'=>'686d85','2'=>'909fa5','3'=>'c3d2c0','4'=>'e1ead0',
  'g'=>'305a67','a'=>'408485','b'=>'6fc498','c'=>'9de6bb','d'=>'d7f59a',
  'x'=>'3c829f','y'=>'51b1ba','z'=>'70d8ce','*'=>'fff3c6',
  'r'=>'893f61','s'=>'b65672','t'=>'f28582','u'=>'ffaf98',
  'j'=>'645698','k'=>'8772bd','l'=>'c7bef5','m'=>'ede5ff',
  'o'=>'804657','h'=>'d58b5b','i'=>'ffb85f','f'=>'ffda76'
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

# Row 0 • Rounded tide stones with broad, light top faces.
tile('chip',
  '.###.',
  '#431#',
  '.###.')
tile('pebbles',
  '.....###.',
  '.###.#43#',
  '#443##11#',
  '#3211###.',
  '.####....')
tile('moss-rock',
  '....gggggg.....',
  '..ggcbbbcbgg...',
  '.gcbbbbaabbg#..',
  '.gbaaaggabbg2#.',
  '#4gggg22ggg22#.',
  '#3333322222111#',
  '#2222222111111#',
  '.##111111111##.',
  '...#########...')
tile('basalt-cluster',
  '.........######......',
  '........#443332#.....',
  '.......#44333332#....',
  '......#443333332#....',
  '......#3333333221#...',
  '.....#22222222211#...',
  '...#####222221111#...',
  '..#44333#21111#####..',
  '.#4433333#111#44333#.',
  '#333333322#1#3333322#',
  '#222222211#1#2222111#',
  '.#1111111#111#11111#.',
  '..#######11111#####..',
  '......########.......')

# Row 1 • Coral forks and little golden tubes.
tile('fire-coral',
  '....rrr....',
  '...ruttr...',
  '.rrruttr.r.',
  'rutrutsrrur',
  'rutrutsrutr',
  '.rttttttsr.',
  '..rrrtssr..',
  '....rtssr..',
  '....rtsr...',
  '.....rr....')
tile('rose-coral',
  '......rrr......',
  '.....ruutr.....',
  '.....rutttr....',
  '.rrr.rutttr.rr.',
  'ruutr.rttsrutur',
  'ruttr.rttsrutur',
  'ruttr.rttsruttr',
  '.rtstrrttsrtsr.',
  '..rtstttttssr..',
  '...rrtsttssr...',
  '.rrr.rrttsr.rr.',
  'ruttrrtttssrur.',
  '.rttttttttssr..',
  '..rrrssssrrr...',
  '.....rrrr......')
tile('lace-fan',
  '.........jjj..........',
  '...jj...jmllj..jjj....',
  '..jmlj..jmlkj.jmllj...',
  '..jmlj..jllkj.jmlkj...',
  '..jllkj.jllkj.jllkj...',
  '...jlkj.jllkjjllkj.jj.',
  'jj.jlkj.jllkjllkj.jmlj',
  'jljjlljjjllkllkj..jlkj',
  'jllkjllkllkllkj..jllkj',
  '.jllkjllllllkj.jjllkj.',
  '..jjllkklllkjjjlllkj..',
  '....jjklllkllllkkjj...',
  '..jj..jlllkllkjjj.....',
  '.jmljjjllkkkjj........',
  '..jllllllkkj..........',
  '...jjjjllkkj..........',
  '......jllkkj..........',
  '......jllkkj..........',
  '.....jllkkkkj.........',
  '......jjjjjj..........')
tile('sun-sponges',
  '..........oooooo.........',
  '.........offffffo........',
  '........of*ooooifo.......',
  '........ofohhhhofo.......',
  '........oifffffiho.......',
  '.........ofiiihho........',
  '.........ofiiihho........',
  '.........ofiiihho..oooo..',
  '..oooo...ofiiihho.offffo.',
  '.offffo..ofiiihhoof*ooifo',
  'of*ooifo.ofiiihhoofohhofo',
  'ofohhofo.ofiiihhoifffiiho',
  'oifffiihooiiiihhooifiihho',
  '.ofiihho.oiiiihhoofiihho.',
  '.ofiihho.oiiiihhoofiihho.',
  '.ofiihho.oiiiihhooiiihho.',
  '..oiiihhoooooihooiihhho..',
  '..oiiihhofffiohooiihhho..',
  '...oiihof*ooifooiihhho...',
  '...oiihofhhhifooiihhho...',
  '....oihoifffihohihhho....',
  '....oiihofiihhoihhhho....',
  '.....ohhofiihhohhhho.....',
  '......ohofiihhohhho......',
  '.......ooooooooooo.......')

# Row 2 • Hanging forms and clustered paddle leaves.
tile('hanging-velvet',
  '.cbb..dc..cb.',
  'gbbbbccbbbcbg',
  'gabbaaabbabg.',
  '.gg.bbag.gag.',
  '..g.bbag..g..',
  '....aag...ag.',
  '.....ag....g.',
  '.....gg......',
  '.....b.......',
  '.....g.......')
tile('hanging-pearls',
  '...cc..cd....dc....',
  '.cbbbabbcbcbbbabcc.',
  'bbaagaabagaaagabbba',
  '.ag..gg..ag..ga..g.',
  '.g...ag..gg..ag..g.',
  'gbg..g..gcg..gg.gbg',
  '.g..gbg.gbg.gbg..g.',
  '....gag..g...g...g.',
  '.....g...g...g..gcg',
  '.....g..gbg.gcg..g.',
  '....gcg..g...g.....',
  '.....g...g...g.....',
  '.........g..gbg....',
  '........gcg..g.....',
  '........gag........',
  '.........g.........',
  '.........g.........',
  '........gbg........',
  '.........g.........')
tile('moss-tuft',
  '........gg.........',
  '..gg...gdbg..ggg...',
  '.gdbg.gcbbg.gcbbg..',
  '.gcbbggcbbggcbbag..',
  '..gbbaggbaagbbag...',
  '...gbbggbaagbag.gg.',
  '.gg.gbbgbaabag.gcbg',
  'gcbbggbbggbbggcbbag',
  'gbbbbggaabbbgbbbag.',
  '.gaabbgbbbbabbagg..',
  '...ggaabbbbbagg....',
  '.....gggggggg......')
tile('ribbon-algae',
  '...............ggg........',
  '..............gzzzg.......',
  '..............gzyyg.......',
  '....gg.......gzyyyg.......',
  '...gcbg......gzyyyg.......',
  '...gcbbg....gzyyyxg..gg...',
  '...gcbbg....gzyyyxg.gcgg..',
  '...gcbbag...gyyyxg.gcbbg..',
  '....gbbag..gyyyxg.gcbbag..',
  '....gbbbag.gyyxg.gcbbag...',
  '.....gbbag.gyyxggcbbag....',
  '.ggg.gbbbaggyyxggbbbag....',
  'gzzzg.gbbaggyyxgbbbag..gg.',
  'gzyyyggbbaggyyxgbbag..gzzg',
  '.gyyyxggbaagyyxgbbag.gzyyg',
  '..gyyyxggbagyyxgbaggzyyxg.',
  '...gyyyxggagyyxgaggzyyxg..',
  '....gyyyxgggyyxgggyyyxg...',
  '.....ggyyxggyyxggyyxxg....',
  '.......ggyyxyyyyxxxgg.....',
  '.........gggggggggg.......')

# Row 3 • A shell, an anemone, eelgrass and a friendly sea star.
tile('moon-shell',
  '....ooooo...',
  '...o**fffo..',
  '..o*ffiiifo.',
  '.o*fiiooifo.',
  '.offioffoifo',
  'offioffioifo',
  'ofiiooooiio.',
  '.offiiiiio..',
  '..ooohhoo...',
  '.....oo.....')
tile('anemone',
  '.......rrr.......',
  '...rr.ruutr.rr...',
  '..rutr.uttrrutr..',
  '.rruttruttruttrr.',
  'ruurtttttttttruur',
  'rttttuuuuuuuttttr',
  '.rttufffffffuttr.',
  '..rtufiiiiifutr..',
  '...rtuuuuuuutr...',
  '...rsstttttssr...',
  '....rsssssssr....',
  '.....rrrrrrr.....')
tile('eelgrass',
  '.......gg.......',
  '......gcbg......',
  '..gg..gcbg......',
  '.gcbg.gbbg..gg..',
  '.gcbg.gbbg.gcbg.',
  '..gbbggbag.gcbg.',
  '..gbbggbaggcbbg.',
  '...gbagbaggbbg..',
  '.gggbagbaggbbgg.',
  'gbbggaagagbagbbg',
  '.gbbbgagaggbbbg.',
  '..gaabbbbbbaag..',
  '....gggggggg....')
tile('sun-star',
  '...........rr....',
  '..........rutr...',
  '.........ruttr...',
  '..rrr...ruttsr...',
  '..ruturrruttsrrrr',
  '...rttttttttttttr',
  '....rrttuuuttsrr.',
  '....ruttttttssr..',
  '...ruttsrrrttsr..',
  '..rttsr....rtsr..',
  '..rrrr......rr...')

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
