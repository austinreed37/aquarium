# frozen_string_literal: true
# Shared 2:1 pixel art primitives and exports.
require 'zlib'
Dir.chdir(File.expand_path('..', __dir__))
OUT = 'Design/Isometric/Furniture'
# Top, shaded return and front face. Keep the faces broad and let the
# outline carry the silhouette at the scale of the smallest widget.
INK = 0x383856
CREAM = 0xfff3c6
OAK = [0xffcf89,0xaa615c,0xd58b5b]
HONEY = [0xffe29a,0xc57855,0xf1a65e]
WOOD = 0x804657
DEEP = 0x65465b
MINT = [0x9de6bb,0x408485,0x6fc498]
JADE = [0x6fc498,0x316e75,0x459d8c]
PINE = 0x305a67
LAGOON = [0x70d8ce,0x3c829f,0x51b1ba]
PEARL = [0xfffae1,0xcd97a1,0xffdbb2]
ROSE = [0xffaf98,0xb65672,0xf28582]
BERRY = 0x893f61
IRIS = [0xc7bef5,0x705b9d,0x9b8bd3]
SUN = [0xffed9b,0xe38a52,0xffda76]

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

  # Chamfer all four corners with one shared outline. A rounded seat
  # has softer edges than a wooden board but keeps the same footprint.
  def block(a,b,z,w,d,h,pal,edge=INK,corner=0)
    cut=[corner,w/2,d/2].min
    plane=[[cut,0],[w-cut,0],[w,cut],[w,d-cut],
           [w-cut,d],[cut,d],[0,d-cut],[0,cut]].uniq
    vertices=->(level){plane.map{|x,y| [x+a,y+b,z+level]}}
    h.times do |i|
      patch(pal[2],vertices.call(i),i==0 ? edge : pal[2])
    end
    if h>1
      side=[[w,cut],[w,d-cut]].map{|x,y| [a+x,b+y,z+1]}
      cap=side.map{|x,y,_| [x,y,z+h]}
      patch(pal[1],side+cap.reverse)
      [[0,d-cut],[w,cut]].each{|x,y|line(edge,[a+x,b+y,z],[a+x,b+y,z+h])}
    end
    [[0,d-cut],[cut,d],[w-cut,d],[w,d-cut],[w,cut]].uniq.each_cons(2) do |(x,y),(u,v)|
      line(edge,[a+x,b+y,z],[a+u,b+v,z])
    end
    patch(pal[0],vertices.call(h),edge)
    if h>=4 && w>=2*cut+4
      line(pal[0],[a+cut+1,b+d,z+h-1],[a+w-cut-1,b+d,z+h-1])
    end
  end

  def stamp(x,y,rows,palette)
    rows.each_with_index do |row,j|
      row.each_char.with_index{|c,i| ink(x+i,y+j,palette.fetch(c)) unless c=='.'}
    end
  end

  def bloom(x,y,c=CREAM,heart=SUN[1])
    stamp(x-3,y-3,%w[..ooo.. ..ooo.. ooooooo oooxooo ooooooo ..ooo.. ..ooo..],
          'o'=>c,'x'=>heart)
  end

  def svg(x=0,y=0)
    runs=Hash.new{|h,k|h[k]=+''}
    @pixels.each_with_index do |row,j|
      i=0
      # Enumerable#chunk drops nil groups. Count transparent runs in x too.
      row.chunk { |pixel| pixel || false }.each do |color,run|
        w=run.size
        runs[color]<<"M#{x+i} #{y+j}h#{w}v1h-#{w}Z" if color
        i+=w
      end
    end
    "<g id=\"#{name}\">\n"+runs.map{|c,path|'<path fill="#%06x" d="%s"/>'%[c,path]}.join("\n")+"\n</g>"
  end
end

def svg_doc(path,width,height,data)
  File.write(path, %Q{<svg xmlns="http://www.w3.org/2000/svg" width="#{width*8}" height="#{height*8}" viewBox="0 0 #{width} #{height}" shape-rendering="crispEdges">\n#{data}\n</svg>\n})
end

def export_pieces(pieces)
  pieces.each { |s| svg_doc("#{OUT}/#{s.name}.svg",64,64,s.svg) }
end
