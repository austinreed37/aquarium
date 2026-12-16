# frozen_string_literal: true
require_relative 'room_art'

# All three pieces face the near left. Coordinates below are source pixels
# relative to the full cell so the curved silhouettes share the same grid.
def study_pieces
  oak={'w'=>WOOD,'d'=>OAK[1],'o'=>OAK[2],'t'=>HONEY[2],
       'v'=>HONEY[1],'a'=>HONEY[0],'h'=>CREAM}
  stool = RoomArt.new('stool',14,14) do
    # Three short oak feet and six padded wedges, tufted at (32,38).
    [[22,45],[39,45],[30,48]].each do |x,y|
      stamp(x,y,%w[wwwww whhow wvoow .www.],
            'w'=>WOOD,'h'=>HONEY[2],'v'=>HONEY[1],'o'=>OAK[1])
    end
    stamp(21,33,%w[
      ........bbbbbbb........
      .....bbbhiiiiiibbb.....
      ...bblllbpppppblllbb...
      ..blrrrssbpppbsrrrslb..
      .blrsppppsbssbppppsssb.
      .blppppppblllbpppppppb.
      bpppppppbsrrrsbpppppppb
      bppppppblrllrrsbppppppb
      bhppppblrrrrrrrsbpppphb
      bshhhbrrrrrrrrrrsbhhhsb
      .bsssbrrrssssssssbsssb.
      .blphhbbbbbbbbbbbhhplb.
      ..bppbsrrrrrrrrrsbppb..
      ...bbhbrrrrrrrrrbhbb...
      .....bbsrrrsssssbb.....
      ......bssrrrrrssb......
      .......bbbbbbbbb.......
    ],'b'=>BERRY,'l'=>ROSE[0],'r'=>ROSE[2],'s'=>ROSE[1],
      'p'=>PEARL[0],'h'=>PEARL[2],'i'=>CREAM)
    # A twisted cord wraps below the piped seam.
    [42,43,43,44,44,44,45,45,45,45,45,45].each_with_index do |y,i|
      [21+i,43-i].uniq.each do |x|
        ink(x,y-1,WOOD)
        ink(x,y,[HONEY[2],CREAM,SUN[2]][x%3])
        ink(x,y+1,[HONEY[1],HONEY[2],SUN[2]][x%3])
        ink(x,y+2,WOOD)
      end
    end
    [21,43].each { |x| [42,43].each { |y| ink(x,y,WOOD) } }
    stamp(30,36,%w[.bbb. bhlrb brrsb .bbb.],
          'b'=>BERRY,'h'=>CREAM,'l'=>ROSE[0],'r'=>ROSE[2],'s'=>ROSE[1])
  end

  nightstand = RoomArt.new('nightstand',18,16) do
    # Turned plinth underneath a gilded seahorse.
    stamp(24,41,%w[
      ......wwwww......
      ...wwwtttttwww...
      .wwaattvvvvtttww.
      whaaattvvvvvttttw
      wtahhaaaaatttttvw
      wvtthhhaaaatttvdw
      .wovttttttttvddw.
      ..wwwovvvvdddww..
      .....wwwwwwww....
    ],oak)
    stamp(24,33,%w[
      .....wwwwwww....
      ....whhyyyytw...
      ...whyyyyyytvw..
      ...wyyiyyyytvw..
      .wwyyyyyyytvw...
      whyyyyyyytvvw...
      .wwwwwwaytvwayw.
      ......whytwytw..
      .....whaytwww...
      .....waytwyyyw..
      .....wyywytwyyw.
      ......wytwwwayw.
      ......wtyyyyyyw.
      .......wtttttw..
      ........wwwww...
    ],oak.merge('i'=>INK,'y'=>SUN[2]))
    # A 27px-wide round display surface at (32,23). The pearl handle
    # sits left of centre on the face toward the near-left floor edge.
    stamp(19,17,%w[
      ..........wwwwwww..........
      .......wwwaaaaaaawww.......
      .....wwaaaaaaaaaaaaaww.....
      ...wwahhaaaaaaaaaaaaaaww...
      ..waahaaaaaaaaaaaaaaaaaaw..
      .waaaaaaaaaaaaaaaaaaaaaaaw.
      whaaaaaaaaaaaaaaaaaaaaaaatw
      whhaaaaaaaaaaaaaaaaaaaaatvw
      wthhhaaaaaaaaaaaaaaaaatttvw
      wotthhhaaaaaaaaaaaatttttvdw
      .wovttthhhhhhaaaattttvvvdw.
      .wddvvvtttttttttttvvvddddw.
      ..woooddvvvvvvvvvdddddddw..
      ..wotttttttttttttoovddddw..
      ...wottttttttttttoovdddw...
      ....wwoottttttttoovddww....
      ......wwwoooooovvwww.......
      .........wwwwwwww..........
    ],oak)
    stamp(25,28,%w[.www. whhpw whppw wpprw .www.],
          'w'=>WOOD,'h'=>0xffffff,'p'=>PEARL[0],'r'=>PEARL[1])
  end

  nook = RoomArt.new('nook',24,22) do
    # The broad, weighted stand keeps the sling clear of the floor.
    stamp(18,38,%w[
      .........wwwwwwwwwww.........
      ......wwwtttttttttttwww......
      ....wwtttttttttttttttttww....
      ..wwaatttttttttttttttttttww..
      .waaaaaatttttttttttttttttttw.
      whaaaaaaattttttttttttttttttvw
      whaaaaaaaaattttttttttttttttvw
      wthhaaaaaaaaatttttttttttttvvw
      wvthhhaaaaaaaaaattttttttvvvdw
      .wotthhhhhaaaaaaaaaatttvdddw.
      ..wootttthhhhhhaaaattvdddw..
      ...wwvoottttttttttvvvdddww...
      .....wwwooooooovvvdddwww.....
      ........wwwwwwwwwwwww........
    ],oak)
    # One bent oak beam, each row is the left edge of the curving arc.
    [31,30,30,30,31,42,44,45,46,47,48,49,49,50,50,50,50,51,51,51,
      51,51,51,51,51,50,50,50,49,49,48,48,47,46,45,44,43,42,40,38,35,33,34,36].each_with_index do |x,i|
      row=case i
      when 0 then 'wwwwwwww'
      when 1 then 'waaaaaaaawww'
      when 2 then 'whaattttttttww'
      when 3 then 'watwwwwovtttttw'
      when 4 then 'www....wwwwottttw'
      when 5..8 then 'wwatttvw'
      when 9 then 'wwattvw'
      when 10..32 then 'wattvw'
      when 33..37 then 'wattvvw'
      when 38..39 then 'waattvvw'
      when 40 then 'wwaaattvvw'
      when 41 then 'wtttttvvvw'
      when 42 then 'wvvvvvwww'
      else 'wwwww'
      end
      stamp(x,i+1,[row],oak)
    end
    # Cupped canvas seat, open toward the left. Cushion centre (32,34).
    stamp(19,21,%w[
      ..............wwwwww......
      ............wwhhhhhhww....
      ...........whhhhhhhhppw...
      ..........whhhhhhhhhhppw..
      .........whhhhhhhhhhhppw..
      ........whhhhhhhhhhhppphw.
      .......whhhhhhhhhhhpppphw.
      .....whhhhhhhhpppppppphhpw
      ....whhhpppppppppppppphhpw
      ...whppppppppppppppprhhppw
      ..whppprrrrrrrrrrppprhhppw
      .whpprrpppppppppprrrhhpprw
      whprrhhhhhhhhhhhhprhhhpprw
      whrhhhhhhhhhhhhhhphhhpprw.
      whphhhhhhhhhhhhhphhhppprw.
      .whpphhhhhhhhppphhhppprw..
      .wphhpppppppphhhhpppprrw..
      ..wrphhhhhhhhhppppprrrw...
      ...wwrpppppppprrrrww......
      .....wwwrrrrrrrwww........
      ........wwwwwww...........
    ],'w'=>DEEP,'h'=>PEARL[0],'p'=>PEARL[2],'r'=>PEARL[1])
    [[25,19,33],[29,31,22],[38,41,24],[40,43,28]].each do |start,finish,y|
      (15..y).each do |j|
        x=start+(finish-start)*(j-15)/(y-15)
        ink(x,j,HONEY[0])
        ink(x+1,j,WOOD)
      end
    end
    # Scalloped bell and five lilac drops.
    [[19,16],[25,17],[32,18],[39,17],[45,16]].each do |x,y|
      stamp(x-2,y,%w[..w.. ..t.. ..w.. .wlw. whlmw wllmw .www.],
            'w'=>IRIS[1],'t'=>HONEY[2],'l'=>IRIS[0],'h'=>0xffe1f6,'m'=>IRIS[2])
    end
    stamp(17,6,%w[
      ..........eeeeeeeeeee..........
      ........eehhhhhhhhhhaee........
      ......eehhhhhaaaaaaaabbee......
      .....ehhlllaaaaaaaaaabbbbe.....
      ....ehhllllaaaaaaaaaaabbbbe....
      ...ehhlllaalaaaaaaaaaabbbbbe...
      ...ehhlaaaaaaaaaaaaaabbbbbbe...
      ..ehhaaaaaaaaaaaaaabbbbbbbbbe..
      ..ehaaaaaaaaaaabbbbbbbbbbbbbe..
      .ehhaaaabaaaaabbbbaabbbbbbbbbe.
      ehaaaaabbaaaaabbbbaaabbbbcbbbce
      ebaabbeabbbaabbebbaabbbecbbbcee
      .ebbbeeabbbbbbeebbbbbbe.eccce..
      ..eee..ebbbbce..ebbbce...eee...
      ........eeeee....eeee..........
    ],'e'=>PINE,'h'=>0xc8f7de,'l'=>PEARL[0],'a'=>MINT[0],
      'b'=>MINT[2],'c'=>JADE[2])
    stamp(30,3,%w[.www. watow .wtw. wtwtw .wow. .www.],oak)
  end
  [stool,nightstand,nook]
end
