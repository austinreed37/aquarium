# frozen_string_literal: true
# Run from any folder with ruby Tools/furniture.rb. Artwork uses integer
# axes along the aquarium floor. One step on either axis = 2 across, 1 down.
require_relative 'room_art'

pieces=[]
pieces<<RoomArt.new('bookshelf',40,12) do
  # Two generous cubbies and a pair of drawers, with shell-shaped pulls.
  block(1,0,0,38,11,28,OAK,WOOD)
  patch(DEEP,[[3,12,6],[37,12,6],[37,12,28],[3,12,28]])
  [1,20].each do |a|
    block(a,9,1,18,4,6,HONEY,WOOD,1)
    x,y=point(a+9,13,4)
    stamp(x-2,y-1,%w[.ooo. oooox .xxx.],'o'=>CREAM,'x'=>WOOD)
  end
  [7,18].each_with_index do |z,i|
    block(1,8,z,38,5,2,HONEY,WOOD,1)
    a=4
    sets=[[LAGOON,ROSE,SUN,MINT,IRIS,PEARL],[ROSE,PEARL,LAGOON,MINT,SUN,ROSE]]
    sets[i].each_with_index do |pal,j|
      w=[5,4,6,5,4,5][j]
      h=[8,7,6,8,7,8][(i*3+j)%6]
      block(a,9,z+2,w,3,h,pal,INK)
      line(CREAM,[a+1,12,z+4],[a+w-1,12,z+4]) if j.even?
      a+=w
    end
  end
  [0,37].each{|x|block(x,9,0,3,4,29,OAK,WOOD,1)}
  block(-1,-1,28,42,14,3,HONEY,WOOD,2)
  line(CREAM,[2,10,31],[17,10,31])
  line(OAK[2],[22,3,31],[29,3,31])
end

pieces<<RoomArt.new('desk',36,20) do
  [1,30].product([1,14]).each{|a,b|block(a,b,0,5,5,15,OAK,WOOD,1)}
  block(1,2,10,34,16,6,OAK,WOOD,1)
  [2,18].each do |a|
    block(a,16,10,16,3,6,HONEY,WOOD,1)
    line(WOOD,[a+6,19,12],[a+10,19,12])
    line(CREAM,[a+6,19,13],[a+10,19,13])
  end
  block(0,0,16,36,20,3,HONEY,WOOD,2)
  line(OAK[2],[6,4,19],[20,4,19])
  line(CREAM,[3,17,19],[14,17,19])
  # A little jade seedling beside a coral sketchbook.
  block(3,2,19,6,6,5,ROSE,BERRY,1)
  block(2,1,23,8,8,2,PEARL,WOOD,2)
  x,y=point(6,5,25)
  stamp(x-7,y-11,%w[..........oooo. .........ollld. .........ogggd.
    .oooo...oggggd. .ollloo.ogggd.. .oggggooggdd... ..oggggodd.....
    ...odddd....... ......od....... ......od....... ......od.......],
    'o'=>PINE,'l'=>MINT[0],'g'=>MINT[2],'d'=>JADE[1])
  block(11,7,19,18,11,1,ROSE,BERRY,1)
  [12,20].each do |a|
    patch(PEARL[0],[[a,8,21],[a+4,8,22],[a+8,8,21],[a+8,17,21],[a+4,17,22],[a,17,21]],WOOD)
    [11,14].each{|b|line(OAK[2],[a+2,b,22],[a+6,b,22])}
  end
  line(BERRY,[32,5,20],[32,14,20])
  line(ROSE[2],[33,5,20],[33,12,20])
end

pieces<<RoomArt.new('bed',24,36) do
  [1,19].product([1,31]).each{|a,b|block(a,b,0,4,4,6,OAK,WOOD,1)}
  block(0,0,3,24,36,4,OAK,WOOD,2)
  # Scalloped headboard. Pillow stays at the upper right before a turn.
  patch(HONEY[2],[[0,3,6],[0,3,19],[4,3,22],[8,3,22],[10,3,25],
    [15,3,25],[18,3,22],[21,3,22],[24,3,19],[24,3,6]],WOOD)
  [1,20].each{|a|block(a,0,1,3,4,21,HONEY,WOOD,1)}
  bloom(*point(12,3,21))
  block(0,4,7,24,32,5,PEARL,WOOD,3)
  block(3,5,12,18,8,3,PEARL,0xb5787d,2)
  line(CREAM,[6,9,15],[12,9,15])
  block(0,15,6,24,21,6,LAGOON,PINE,2)
  block(0,13,11,24,5,2,MINT,PINE,2)
  [30,32].each{|y|line(MINT[0],[2,y,12],[22,y,12])}
  bloom(*point(12,24,12),PEARL[0],SUN[1])
  [5,19].each{|a|line(CREAM,[a,22,12],[a+1,22,12])}
end

pieces<<RoomArt.new('couch',40,20) do
  [2,33].product([1,14]).each{|a,b|block(a,b,0,5,5,6,OAK,WOOD,1)}
  block(0,0,4,40,20,5,JADE,PINE,3)
  # A softly scalloped back and one continuous seat at Z=12.
  [0,13,25].each_with_index do |a,i|
    block(a,0,8,15,7,i==1 ? 16 : 14,MINT,PINE,3)
    x,y=point(a+7,7,16)
    stamp(x-1,y-1,%w[.aa aab .bb],'a'=>CREAM,'b'=>JADE[1])
  end
  block(3,6,8,34,14,4,MINT,PINE,3)
  line(JADE[2],[9,18,12],[29,18,12])
  [0,33].each{|a|block(a,3,7,7,17,9,JADE,PINE,3)}
  block(7,6,12,9,5,9,ROSE,BERRY,2)
  block(25,6,12,8,5,8,SUN,WOOD,2)
  bloom(*point(11,11,17))
  line(CREAM,[26,11,15],[31,11,15])
end

pieces<<RoomArt.new('carpet',36,24) do
  [0,36].each do |a|
    3.step(21,3) do |b|
      line(WOOD,[a,b,0],[a==0 ? -2 : 38,b,0])
      line(CREAM,[a,b,1],[a==0 ? -2 : 38,b,1])
    end
  end
  block(0,0,0,36,24,1,ROSE,BERRY,3)
  [CREAM,ROSE[2]].each_with_index do |c,i|
    k=2+i*2
    patch(c,[[k,k,1],[36-k,k,1],[36-k,24-k,1],[k,24-k,1]])
  end
  # Petals arranged in floor space around a round sun.
  stamp(20,38,%w[........ooooo........ .......ooooooo.......
    .......ooooooo....... ..oooo..ooooo..oooo..
    .ooooooooooooooooooo. ooooooooyyyyyoooooooo
    .ooooooyyyyyyyoooooo. ...ooooyyhhhyyoooo...
    .....oooyyyyyooo..... ...ooooooooooooooo...
    ..ooooooooooooooooo.. ..oooooo.....oooooo..
    ...oooo.......oooo...],
    'o'=>CREAM,'y'=>SUN[2],'h'=>SUN[1])
end

pieces<<RoomArt.new('ladder',24,8) do
  # Tread centers are (28,41), (28,33), (28,25) and (28,17).
  [0,20].each{|x|block(x,3,0,4,5,36,OAK,WOOD,1)}
  5.step(31,8){|z|block(1,5,z,22,3,2,HONEY,WOOD,1)}
  [0,20].each do |x|
    [0,31].each{|z|block(x,3,z,4,5,5,LAGOON,PINE,1)}
    [3,11,19,27,34].each do |z|
      a,b=point(x+2,8,z)
      stamp(a-1,b-1,%w[yy yy],'y'=>CREAM)
    end
  end
end

pieces<<RoomArt.new('mirror',24,8) do
  # A sea-glass arch with a sun at the crown.
  block(0,0,0,24,8,4,OAK,WOOD,2)
  [WOOD,HONEY[2],CREAM,PINE,LAGOON[0]].each_with_index do |c,i|
    b=5
    patch(c,[[i,b,3+i],[i,b,26],[3+i,b,31-i],[8+i,b,34-i],
      [16-i,b,34-i],[21-i,b,31-i],[24-i,b,26],[24-i,b,3+i]])
  end
  [0,1,5].each{|k|line(0xc8f7de,[7,5,13+k],[16,5,26+k])}
  bloom(*point(12,5,33),SUN[2],WOOD)
  [1,20].each{|x|block(x,4,1,3,4,5,HONEY,WOOD,1)}
end

pieces<<RoomArt.new('beanbag',24,24) do
  # A peach pouf. Offset its higher rings to cup the back, leaving a
  # broad seat depression at (32,34), level with the couch and mattress.
  0.upto(21) do |z|
    cx=32+[z-10,0].max/2
    cy=46-z-[z-10,0].max/2
    r=(23*Math.sqrt(1-((z-8)/14.0)**2)).round
    (-r..r).each do |dx|
      h=(Math.sqrt(r*r-dx*dx)*0.5).round
      col=dx>r*0.45 ? ROSE[1] : dx< -r*0.58 ? ROSE[0] : ROSE[2]
      (cy-h..cy+h).each{|y|ink(cx+dx,y,col)}
    end
  end
  stamp(17,29,%w[........hhhhhhhhhhhh.........
    .....hhhsssssssssssshhh...... ...hhsssssssssssssssssshh....
    .hhsssssssssssssssssssssshh.. .hssssssssssssssssssssssssh..
    hssssssssssssssssssssssssssh. hssssssssssssssssssssssssssh.
    .hssssssssssssssssssssssssh.. ..hssssssssssssssssssssssh...
    ...hhhhsssssssssssssshhhh.... ......hhhhhhhhhhhhhhhh.......
    .........llllll..............],
    'h'=>ROSE[0],'s'=>ROSE[1],'l'=>CREAM)
  # Tufted seat and stitched seams.
  stamp(19,31,%w[....ffffffffffffffffff.....
    ..ffffffffffffffffffffff... .ffffffffffffffffffffffff..
    fffffffffffffhhfffffffffff. ffffffffffffhbbhffffffffff.
    .ffffffffffffhhffffffffff.. ...ffffffffffffffffffff....
    ......ffffffffffffff.......],
    'f'=>ROSE[2],'h'=>ROSE[1],'b'=>ROSE[0])
  [14,19,24,29,34,39,44].each_with_index do |x,i|
    ink(x,47+[0,2,3,4,4,3,1][i],ROSE[0])
    ink(x+1,47+[0,2,3,4,4,3,1][i],ROSE[0])
  end
  bloom(43,24)
  # Add the outer cord once, without tracing every ring.
  @pixels.map(&:dup).each_with_index do |row,y|
    row.each_with_index do |color,x|
      next unless color
      [[0,1],[0,-1],[-1,0],[1,0]].each do |dx,dy|
        ink(x+dx,y+dy,BERRY) unless @pixels[y+dy][x+dx]
      end
    end
  end
end

export_pieces(pieces)
svg_doc("#{OUT}/Lineup.svg",256,128,pieces.each_with_index.map{|p,i|p.svg((i%4)*64,(i/4)*64)}.join("\n"))
rows=pieces.each_slice(4).flat_map do |set|
  64.times.map{|j|set.flat_map{|p|p.pixels[j]}}
end
png("#{OUT}/Lineup.png",rows.flat_map{|r|[r.flat_map{|n|[n]*6}]*6})
