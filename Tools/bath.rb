# frozen_string_literal: true
require_relative 'room_art'

def bath_pieces
  rug = RoomArt.new('rug',36,36) do
    # Half-widths of the five scallops in floor projection. A one-pixel
    # shadow along the front keeps the pile low enough to walk over.
    border = [4,8,11,17,21,23,24,25,26,26,26,26,25,24,22,22,23,23,22,21,20,18,16,14,12]
    center = [0,0,0,5,8,10,16,19,20,21,21,20,19,17,16,16,17,17,16,14,12,10]
    border.each_with_index do |w,i|
      left = 32-w
      notch = i < 22 ? 0 : (i-21)*2
      (left...(32-notch)).each do |x|
        ink(x,34+i,BERRY)
        ink(x,33+i,ROSE[1])
      end
    end
    border.each_with_index do |w,i|
      next if i.zero? || i==border.length-1
      inside = [w-1,border[i-1],border[i+1]].min
      notch = i < 22 ? 0 : (i-21)*2
      (32-inside...(32-notch)).each do |x|
        ink(x,33+i,i>15 ? ROSE[2] : ROSE[0])
      end
    end
    center.each_with_index do |w,i|
      (32-w...(i==21 ? 30 : 32)).each{|x|ink(x,33+i,0xffe6bd)}
    end
    # Broken cream chain stitch around the edge.
    [[28,35],[24,36],[21,37],[17,37],[13,38],[10,40],[8,42],[9,45],
     [12,47],[11,49],[12,51],[15,53],[19,54],[23,55],[27,54],[30,53]].each do |x,y|
      ink(x,y,PEARL[0])
      ink(x+1,y,PEARL[0])
    end
    # Five hollow petals, outlined in coral.
    stamp(17,37,%w[
      ..............s
      .............sp
      ............spp
      ............spp
      .ssssss.....spp
      ..sppppsss...sp
      ...sssppppss..s
      ......sssssss..
      ...............
      .........ssss..
      .......ssppps..
      ......spppss...
      .....sppps.....
      ....sppss......
      ...ssss........
    ],'s'=>0xe97b65,'p'=>CREAM)
    @pixels.each_with_index do |row,y|
      32.times{|x|ink(63-x,y,row[x])}
    end
  end

  tub = RoomArt.new('tub',32,18) do
    # The high rolled lip frames the seat at (32,34). Golden feet sit
    # behind the hull except for the nearest one, on the near corner.
    gold = {'o'=>DEEP,'h'=>CREAM,'y'=>SUN[2],'a'=>HONEY[2],'s'=>HONEY[1]}
    leg = %w[......ooo ....oohya ...ohhyya ..ohyaaso .ohhysso. .oyyaoo.. oyyao.... oyao..... oao...... .o.......]
    stamp(19,37,leg,gold)
    stamp(45,38,leg.map(&:reverse),gold)
    stamp(9,38,leg,gold)
    # Taper toward a rounded foot. Each span is one pixel row of the bowl.
    spans = [[11,26],[11,28],[11,30],[11,32],[11,34],[11,36],[12,38],
             [12,40],[12,42],[13,44],[13,46],[14,48],[14,49],[15,49],
             [15,49],[16,48],[17,48],[18,47],[19,47],[21,46],[23,45],
             [25,44],[27,43],[29,42],[31,40],[34,38]]
    spans.each_with_index do |(left,right),i|
      (left..right).each do |x|
        color = if x==left || x==right || i==spans.length-1 || !x.between?(*spans[i+1])
                  PINE
                elsif x>44 || x-left<2 || i>22
                  JADE[1]
                elsif x>40 || i>20 || i<10
                  JADE[2]
                else
                  MINT[2]
                end
        ink(x,24+i,color)
      end
    end
    stamp(38,44,leg.map(&:reverse),gold)

    # Warm enamel on the rim, pale mint on the inner wall.
    stamp(9,19,%w[
      ........ooooooo
      .....ooowwwwwwwoo
      ...oowwwwwwwwwwwwoo
      ..owwwwsssssssswwwwoo
      .owwwssddmmmmmmsswwwwoo
      owwwsdgggmmmmmmmmsswwwwoo
      owwsdggggmmmmmmmmmmsswwwwoo
      owwsdggggmmmmmmmmmmmmsswwwwoo
      owwsdgggggmmmmmmmmmmmmmsswwwwoo
      oswwsdgggggmmmmmmmmmmmmmmsswwwwoo
      .oswwwddgggggmmmmmmmmmmmmmmsswwwwoo
      ..osswwwddgggggmmmmmmmmmmmmmmsswwwwoo
      ....osswwwddgggggmmmmmmmmmmmmmmsswwwwoo
      ......osswwwddgggggmmmmmmmmmmmmmmsswwwwoo
      ........osswwwddgggggmmmmmmmmmmmmmmsswwwoo
      ..........osswwwddgggggmmmmmmmmmmmmmdswwwo
      ............osswwwddgggggmmmmmmmmmmmdswwwo
      ..............osswwwddgggggmmmmmmmmdswwwso
      ................osswwwddgggggmmmmddwwwwso
      ..................osswwwdddddddddwwwwsso
      ....................osswwwwwwwwwwwwssoo
      ......................ossssssssssssoo
      .......................oooooooooooo
    ],'o'=>DEEP,'w'=>PEARL[0],'s'=>PEARL[2],'d'=>PINE,'g'=>MINT[2],'m'=>MINT[0])
    stamp(22,32,%w[
      ..oooo
      .ohhhyoo
      ohyyaao
      oyysoo
      oyao
      .oao
      ..oo
    ],gold)
    stamp(27,35,%w[
      .ooo
      ohhpoo
      ohhpppoo
      ophhppppo
      oppphhppo
      oppppphho
      opppppppo
      owwpppppo
      .opwwpppo
      ..oppwwpo
      ...oopppo
      .....oooo
    ],'p'=>ROSE[2],'h'=>ROSE[0],'o'=>BERRY,'w'=>CREAM)
    stamp(33,36,%w[
      .oooo
      ohhhyoo
      .oooyyao
      ...oyyao
      ..oyyao
      .ohyao
      ..ooo
    ],gold)
  end

  hamper = RoomArt.new('hamper',22,14) do
    # Woven laundry boat, high stern and a single mint course.
    stamp(14,29,%w[
      .....................ooooooo
      ...................oohhhhhhhoo
      .................oohhayyaayyyhoo
      ...............oohhaasssssaayyyhoo
      .............oohhaasssssssssaayyyho
      ...........oohhaasssssssssssssaayyo
      .........oohhaasssssssssssssoohhyso
      .......oohhaasssssssssssssoohhyyaso
      .....oohhaasssssssssssssoohhyyasso
      ...oohhaasssssssssssssoohhyyassayo
      .oohhaassssssssssssssohhyyassayhyo
      ohhhaassssssssssssssohyyassayhyaao
      .oyyhhaasssssssssssohyyaoohhyaasso
      ..oayyhhaassssssssohyyaommmmmgggo
      ...osayyhhaasssssohyyaommmgggdddo
      ...ohhsayyhhaassohyyaommgddddsayo
      ....oyhhsayyhhhhyyaaoogddssayhhyo
      ....ommyhhsayyyyaammggdsayyyaaso
      .....ogmmmyhssaaammggdsahhssyso
      .....oaygmmmmyyymmgdsayhassayo
      ......ohyaagmmmmmgsayhassyyoo
      .......osayhaggggshyassyyoo
      .........ohsayyyyaassoooo
      ...........oosahaysoo
      ..............oooooo
    ],'o'=>WOOD,'h'=>HONEY[0],'y'=>HONEY[2],'a'=>OAK[2],'s'=>OAK[1],
      'm'=>MINT[0],'g'=>JADE[2],'d'=>PINE)
    # Cream bag gathered at the mast, its hem folded over the basket.
    stamp(17,17,%w[
      ....................oo
      ...................ohyo
      ...................ohyo
      ..................owwwo
      .................owhssyo
      ................owwwosyo
      ...............owwwhosyo
      ..............owwwwwosyo
      .............owwwwwhosyo
      ............owwwwwwhosyo
      ...........owwwwwwhohoyyo
      ..........owwwwwwwhohoyyo
      .........owwwwwwwpho.osyo
      ........owwwwwwwppho.osyo
      .......owwwwwwwpppho..osyo
      ......owwwwwwwppppho..osyo
      .....owwwwwwwpppppho..osyo
      ....owwwwwwwppppppho..oooo
      ...owwwwwwppppppppho
      ..owwwwwppppppppppho
      .owwwwppppppppppppho
      owwwppppppppppppssso
      .oowwwppppppsssshho
      ...oowwwsssshhhhoo
      .....oohhhhhoooo
      .......ooooo
    ],'o'=>WOOD,'h'=>HONEY[0],'y'=>HONEY[2],'s'=>OAK[2],'w'=>PEARL[0],'p'=>CREAM)
    stamp(33,20,%w[....ooo ...ohhyo ..ohhhoo ..oyyo ..oyo. .oyo.. .oo...],
          'o'=>WOOD,'h'=>PEARL[0],'y'=>HONEY[0])
    stamp(38,14,%w[
      .oooo
      ohwhho
      opwpppo
      oppppppoooo
      ooppwppppwho
      ..oowppppwho
      ....ooooooo
    ],'o'=>BERRY,'p'=>ROSE[2],'h'=>ROSE[0],'w'=>PEARL[0])
  end
  [rug,tub,hamper]
end
