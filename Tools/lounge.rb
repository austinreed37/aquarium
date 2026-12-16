# frozen_string_literal: true
require_relative 'room_art'

def lounge_pieces
  pieces = []
  pieces << RoomArt.new('armchair',26,20) do
    # Half-pixel origin keeps the seat exactly twelve pixels above the anchor.
    @oy -= 0.5
    [2,20].product([1,15]).each { |u,v| block(u,v,0,4,4,6,HONEY,WOOD,1) }
    block(0,0,4,26,20,4,ROSE,BERRY,3)

    # Fan lobes in screen pixels. The inner seams converge behind the cushion.
    fan = lambda do |color, path, edge = nil|
      patch(color, path.map { |x,y| [x-@ox,0,@oy+(x-@ox)*0.5-y] },edge)
    end
    fan.call(ROSE[1], [[18,12],[46,15],[52,18],[57,22],[57,27],[49,40],[22,29]], BERRY)
    fan.call(ROSE[2], [[20,27],[14,16],[14,12],[17,9],[22,9],[24,11],
                       [26,7],[29,6],[32,7],[33,9],[36,7],[40,7],[43,9],[44,13],
                       [48,12],[52,14],[53,18],[56,19],[58,22],[57,26],
                       [51,30],[43,37]], BERRY)
    fan.call(ROSE[0], [[15,14],[15,12],[18,10],[21,10],[23,12],[19,12],[16,15]])
    fan.call(ROSE[0], [[24,13],[27,8],[30,7],[32,9],[29,9],[26,12]])
    fan.call(ROSE[0], [[33,12],[35,9],[39,8],[42,10],[37,10],[34,13]])
    fan.call(ROSE[0], [[41,22],[45,15],[48,13],[51,15],[48,15],[44,18]])
    fan.call(ROSE[0], [[44,27],[49,21],[53,19],[56,21],[52,21],[47,25]])
    # Tapered seams and a pearl button with a mint reflected edge.
    fan.call(ROSE[1], [[23,11],[27,16],[30,27],[27,19],[25,15]])
    fan.call(ROSE[1], [[32,9],[34,15],[35,30],[33,19]])
    fan.call(ROSE[1], [[44,12],[41,18],[37,31],[39,20]])
    fan.call(ROSE[1], [[53,18],[47,22],[41,32],[45,23]])
    stamp(34,16,%w[..ddd.. .dwwwd. dwhwwmd dwwwcmd dcccmmd .dmmmd. ..ddd..],
          'd'=>ROSE[1],'m'=>MINT[0],'c'=>CREAM,'w'=>PEARL[0],'h'=>0xffffff)

    # Rounded velvet rails surround a single cream cushion.
    arm = lambda do |u|
      block(u,2,6,5,18,9,ROSE,BERRY,2)
      block(u-1,2,14,7,18,4,ROSE,BERRY,3)
      line(0xffd2a7,[u+1,7,18],[u+1,16,18])
    end
    arm.call(0)
    block(4,4,7,18,16,5,PEARL,0xb05e69,3)
    # The piping reads as a continuous line at thumbnail size.
    (17..32).each do |x|
      y = 36 + (x-17)/2
      ink(x,y,CREAM)
      ink(x,y+1,PEARL[2])
      ink(x,y+2,PEARL[2])
    end
    arm.call(21)
  end

  pieces << RoomArt.new('table',36,20) do
    # A recessed pool behind the front opening, with solid supporting ends.
    block(0,1,0,5,18,12,HONEY,WOOD,1)
    block(5,2,1,26,17,2,HONEY,WOOD,1)
    patch(PINE,[[5,18,3],[31,18,3],[31,18,12],[5,18,12]])
    patch(JADE[2],[[6,18,3],[31,18,3],[31,18,9],[6,18,9]])
    patch(LAGOON[0],[[6,18,3],[31,18,3],[31,18,6],[6,18,6]])
    [7,12,17,22].each { |u| line(MINT[0],[u,18,5],[u+2,18,8]) }
    block(31,1,0,5,18,12,HONEY,WOOD,1)
    stamp(17,42,%w[.ww....... wwc..w.... cc.wwcw... ...cc..ww. .......ccw],
          'w'=>PEARL[0],'c'=>PEARL[1])
    stamp(26,45,%w[...s.... ...ps... ssspps.. .sppppss ..spps.. .ss..s.. .....ss.],
          's'=>ROSE[2],'p'=>PEARL[2])
    block(0,0,11,36,20,3,HONEY,WOOD,3)
    # Only the outer bevel catches light. Leave the glass clear for objects.
    line(CREAM,[3,19,14],[32,19,14])
    block(2,2,14,32,16,0,[0xb9f2da]*3,0x6bb3ab,3)
    line(PEARL[0],[3,5,14],[3,13,14])
    line(CREAM,[5,17,14],[14,17,14])
  end

  pieces << RoomArt.new('tv',26,14) do
    # Low splayed feet, rounded walnut cabinet and inset tuning panel.
    leg = %w[wbbbw.. whoow.. .whoow. .whoow. ..whoow ..wooow ...www.]
    oak = { 'w'=>WOOD, 'b'=>OAK[1], 'o'=>OAK[2], 'h'=>HONEY[0] }
    stamp(12,38,leg.map(&:reverse),oak)
    stamp(46,44,leg,oak)
    stamp(34,50,leg,oak)
    block(0,0,5,26,14,21,OAK,WOOD,2)
    line(CREAM,[2,13,26],[23,13,26])
    line(HONEY[2],[24,13,26],[25,12,26])
    patch(HONEY[2],[[1,14,6],[18,14,6],[18,14,24],[1,14,24]],WOOD)
    patch(CREAM,[[18,14,6],[24,14,6],[24,14,24],[18,14,24]],WOOD)
    [34,40].each do |y|
      stamp(31,y-2,%w[.ddd. dhhsd dhssd dssbd .ddd.],
            'd'=>WOOD,'h'=>ROSE[0],'s'=>ROSE[2],'b'=>ROSE[1])
    end
    [43,45].each { |y| stamp(31,y,%w[dd... ..dd.],'d'=>WOOD) }

    # Convex blue bowl, center (21,32), gently sheared to follow the face.
    (-8..8).each do |dx|
      (-10..10).each do |dy|
        r = (dx/8.0)**2 + ((dy-dx*0.31)/9.4)**2
        next if r > 1
        color = if r > 0.75 then PINE
                elsif r > 0.55 || dy < -5 then LAGOON[1]
                elsif dy > 4 then LAGOON[0]
                else LAGOON[2]
                end
        ink(21+dx,32+dy,color)
      end
    end
    stamp(16,24,%w[www..... wwwmm... ...mmmm. ......mm],
          'w'=>PEARL[0],'m'=>LAGOON[0])
    stamp(15,29,%w[.o. o.o .o. ... .oo .oo],'o'=>0xb9f2da)
    stamp(17,36,%w[.www..... wwwwwccc. .cccwwwww ...ccccc.],
          'w'=>PEARL[0],'c'=>CREAM)
    stamp(18,29,%w[..oo..... .oyyyo..o oyiyyyooo oyyyyyyyo .oyyyo..o ..ooo....],
          'o'=>SUN[1],'y'=>SUN[2],'i'=>INK)

    # Two kelp aerials bend away from their brass sockets.
    [9,14].each { |u| block(u,5,26,4,4,2,HONEY,WOOD,1) }
    stamp(24,7,%w[.ooo..... ollgo.... olgo..... olgo..... .olgoo... ..ollgoo. ...olllgo ....ogggo .....ogdo .....odo. ......o..],
          'o'=>PINE,'l'=>MINT[0],'g'=>MINT[2],'d'=>JADE[1])
    stamp(34,11,%w[......oo. .....olgo .....oggo ..oooggdo .olllgdo. ollgddo.. ogdoo.... odo...... .o.......],
          'o'=>PINE,'l'=>MINT[0],'g'=>MINT[2],'d'=>JADE[1])
  end
  pieces
end
