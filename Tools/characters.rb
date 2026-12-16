# Draw the editable, indexed wardrobe strips. Each contains a forward,
# right and rear 40x40 view. Left is reflected in the pixel compositor.
Dir.chdir(File.expand_path('..', __dir__))
COLORS = %w[bbb1d4 e5def1 fffcf1 ffffff
            4dadab 6acebe 9de5d2 d3f8df
            4dadab 6acebe 9de5d2 d3f8df
            587e85 594769 f7ada0 ffd477 ffefad fffcf1]
SLOTS = %w[skin0 skin1 skin2 skin3 hair0 hair1 hair2 hair3 cloth0 cloth1 cloth2 cloth3]

class Strip
  def initialize
    @rows = Array.new(40) { '.' * 120 }
  end

  def line(y, a, b, ink)
    return if a > b
    raise "out of bounds #{a}–#{b},#{y}" unless a >= 0 && b < 40 && (0...40).cover?(y)
    @rows[y][40*@column+a,b-a+1] = ink*(b-a+1)
  end

  def block(x,y,w,h,ink)
    h.times { |i| line(y+i,x,x+w-1,ink) }
  end

  def stamp(x,y,*rows)
    rows.each_with_index do |row,i|
      row.chars.each_with_index { |ink,j| line(y+i,x+j,x+j,ink) unless ink == '.' }
    end
  end

  def save(name)
    [:front,:side,:rear].each_with_index do |heading,i|
      @column = i
      yield heading
    end
    paths = Hash.new { |h,k| h[k] = '' }
    @rows.each_with_index do |row,y|
      row.scan(/([A-Z])\1*/) do |ink|
        x = Regexp.last_match.begin(0)
        w = Regexp.last_match[0].size
        paths[ink.first.ord-65] << "M#{x} #{y}h#{w}v1h-#{w}Z"
      end
    end
    File.open("Design/Art/Layers/#{name}.svg",'w') do |f|
      f.puts '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="40" viewBox="0 0 120 40" shape-rendering="crispEdges">'
      f.puts %Q{<g id="#{name}">}
      paths.sort.each do |index,runs|
        slot = SLOTS[index] ? %Q{class="#{SLOTS[index]}" } : ''
        f.puts %Q{<path #{slot}fill="##{COLORS.fetch(index)}" d="#{runs}"/>}
      end
      f.puts '</g></svg>'
    end
  end

  # The front of Finn is separated into independently dyed stamps. Use
  # w/v for the face and limbs, W for the fixed ivory shine on the hood.
  def draw(x,y,rows,outfit:false)
    stamp(x,y,*rows.map { |r| r.tr('wvtnmadzqylW',outfit ? 'CBIJKLMNOPQR' : 'CBEFGHMNOPQR') })
  end

  def face(heading)
    case heading
    when :front
      draw(15,14,%w[
        ..wwwwwwww..
        wwwwwwwwwww.
        wwwwwwwwwww.
        wwzzwwwwzzw.
        wwzzwwwwzzw.
        qqwwwwwwwwqq
        wwwwwwwwwwwv
        vvwwwwwwwwv.
        ..vwwwwwwv..
        ...vwwwvv...
      ])
    when :side
      draw(19,14,%w[
        ...wwwww..
        .wwwwwwww.
        wwwwwwwwww
        wwzzwwwzzw
        wwzzwwwzzw
        qqwwwwwwwq
        wwwwwwwwwv
        vwwwwwwwv.
        vwwwwwvv..
        vwwwvv....
      ])
    when :rear
      draw(18,23,['vvvv'])
    end
  end

  def fins(heading)
    draw(10,14,%w[ddd. damd .dmn dmmn .dnt ..dd]) unless heading == :side
    draw(27,15,%w[dd. and nd. md. dd.]) unless heading == :side
    draw(10,14,%w[dddd.. dammdd .dammn dmmnnt .dnttd ..ddd.]) if heading == :side
    draw(12,29,%w[dd.... dnd... .dnd.. ..dttm ...ddn],outfit:true)
  end

  def hair(style,heading)
    # The tiny dots are the Finn hood's eyes, separate from the blinking face.
    front = %w[
      ....dd.........dd...
      ...dand.......dmd...
      ...damnd.dddddmnd...
      ...dammmmaaaammnd...
      ...dmaaaaaaaaaamd...
      ...dmaaaWWaaaammd...
      ..dmaaWWaazaazmnnd..
      ..dmaaammammmmnntd..
      ..dmmmmmnnnnnttttd..
      ..dnnntttddddddttd..
      ..dntdd........ddd..
      ..ddd...........dd..
      ...dd...........d...
      ...dd...........d...
      ...dd...........d...
      ...dd............d..
      ...dd............d..
      ....d...........d...
      .....dt........d....
      ......dn......d.....
    ]
    side = %w[
      .....dd.......dd....
      ....dand.....dmd....
      ....damndddddmnd....
      ...ddammmaaaaamdd...
      ...dmaaaaaaaaaaamd..
      ..dmaaWWaaaaaaaamd..
      ..dmaaWWaaaazaazmnd.
      ..dmaaammmmmmmmnnnd.
      ..dmmmmmmmnnnnttttd.
      ..dmmmmmnnnttdddddd.
      ..dmmmmmnntd.....d..
      ..dmmmmnnd........d.
      ..dmmmmnd..........d
      ..dmmmmnd..........d
      ..dmmmnnd..........d
      ...dmnnnd..........d
      ...dnnntd..........d
      ....dnntd.........d.
      .....dntd........d..
      ......dnd......dd...
    ]
    rear = front.first(6) + %w[
      ..dmaaWWaaaaammnnd..
      ..dmaaammammmmnntd..
      ..dmmmmmmmmmmnnnnd..
      ..dmmmmmmmmmmnnntd..
      ..dmmmmmmmmnnnnntd..
      ..dmmaammmmmnnnntd..
      ..dmmaammmnnnnnntd..
      ..dmmmmmmnnnnnnttd..
      ..dnmmmnnnnnnttttd..
      ...dnnnnnnnnttttd...
      ...dnntnnnttttttd...
      ....dttttttttttd....
      .....dnttttttnd.....
      ......dnnnnnnd......
    ]
    rows = {front:front,side:side,rear:rear}.fetch(heading)
    if style != :crest
      rows[0,8] = %w[
        .........ddd........
        .......ddaaadd......
        .....ddaaaaaaadd....
        ....daaaWWaammamd...
        ...daaWWaammmmmnnd..
        ...daWaammmmmmmnnd..
        ..daaammmmmmnmnntd..
        ..dmmmmmmnnnmnnttd..
      ]
    end
    draw(10,4,rows)
    case style
    when :bob
      draw(12,14,%w[dmn dmn dmn dnn dnt dnt dnt dmnd .dmnd ..dd]) unless heading == :side
      draw(26,14,%w[nd nd nd nd nd .d .d nd nd dd]) unless heading == :side
      draw(12,13,%w[.am .mn .nt .nt .nt .nt .nt .nt .mt .mnd ..dd]) if heading == :side
      draw(13,11,%w[.dd. dWWd dWyd .dd.])
    when :braid
      draw(11,5,%w[...ddd ..daamd .daWmnd .damnnd .dmnntd ..dttd ..dyydd ...dd])
      draw(12,12,%w[.dmd damnd .dntd .dmd dmmnd .dtd .dyd .dnd ..d.])
    end
  end

  def coat(style,heading)
    # The last four rows are planted feet. Moving poses replace them
    # with narrow articulated legs registered to this same hip width.
    rows = %w[
      dmmnwwwwnd
      dammylymmd
      dmmnwywnmd
      dvwdwwwdwd
      dwwdwwwdwd
      .ddwwwwwd.
      .dmmwwwvd.
      .dmwwwwvd.
      ..mwwddwd.
      ..nwd.dwd.
      ..dvd.dvd.
      ..ddd.ddd.
    ]
    if heading == :side
      rows[0,8] = %w[
        dmmmnwwwnd
        dammmnylyd
        dmmmnnwynd
        .dvwddwwwd
        .dwwdwwwvd
        .dddwwwwvd
        .dmmwwwvd.
        .dmwwwwvd.
      ]
    elsif heading == :rear
      rows[0,8] = %w[
        dmmnnnnnmd
        dammmnmmmd
        dmnmmmmnmd
        dvwdmmndwd
        dwwdmmndwd
        .ddmmmntd.
        .dmmmnntd.
        .dmmnnttd.
      ]
    end
    case style
    when :slicker
      rows[0,8] = %w[dmmnwwwwnd damWWWWmmd dammnnmmnd dvmdmmmdmd dwmdmymdmd dmnmmmmmnd dammmymmnt dmnnnnnntd]
      rows[1,4] = %w[dammWWWmmd dammmnmmnd dvmdnmmnmd dwmdmmmnmd] if heading == :rear
    when :courier
      rows[0,8] = %w[dmmnwwwwnd dammmWWmmd dmmmWWmmnd dvmdWmmdwd dwmdmmmdwd dyyydmmmnd dylldmmnnd dyyydnnntd]
    end
    draw(15,24,rows,outfit:true)
  end
end

Strip.new.tap { |s| s.save('body') { |heading| s.face(heading) } }
Strip.new.tap { |s| s.save('fins') { |heading| s.fins(heading) } }
[:crest,:bob,:braid].each { |style| s = Strip.new; s.save(style) { |heading| s.hair(style,heading) } }
[:tide,:slicker,:courier].each { |style| s = Strip.new; s.save(style) { |heading| s.coat(style,heading) } }
