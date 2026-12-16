# Compile the artist's 3-view SVG strips to indexed, tightly cropped stamps.
Dir.chdir(File.expand_path('..', __dir__))
slots = %w[skin0 skin1 skin2 skin3 hair0 hair1 hair2 hair3 cloth0 cloth1 cloth2 cloth3]
fixed = %w[587e85 594769 f7ada0 ffd477 ffefad fffcf1]
layers = %w[body fins crest bob braid tide slicker courier].map do |name|
  rows = Array.new(40) { '.' * 120 }
  svg = File.read("Design/Art/Layers/#{name}.svg")
  paths = svg.scan(/<path (?:class="(\w+)" )?fill="#([a-f0-9]{6})" d="([^"]+)"\/>/)
  raise "Unexpected SVG: #{name}" unless paths.size == svg.scan(/<path /).size && paths.any?
  paths.each do |slot, hex, commands|
    index = slot ? slots.index(slot) : fixed.index(hex)&.+(slots.count)
    raise "Unknown ink #{slot || hex}" unless index
    commands.split('Z').each do |run|
      match = /\AM(\d+) (\d+)h(\d+)v1h-\3\z/.match(run) or raise "Non-pixel run: #{run}"
      x,y,width = match.captures.map(&:to_i)
      raise 'Run outside strip' if x + width > 120 || y >= 40
      rows[y][x,width] = (65 + index).chr * width
    end
  end
  stamps = 3.times.map do |column|
    art = rows.map { |row| row[column*40,40] }
    first = art.index { |row| row.match?(/[A-Z]/) }
    last = art.rindex { |row| row.match?(/[A-Z]/) }
    left = art.map { |row| row.index(/[A-Z]/) }.compact.min
    right = art.map { |row| row.rindex(/[A-Z]/) }.compact.max
    pixels = art[first..last].map { |r| '            ' + r[left..right] }.join("\n")
    "            Stamp(x:#{left}, y:#{first}, width:#{right-left+1}, data:Array(\"\"\"\n#{pixels}\n            \"\"\".utf8.filter { $0 != 10 })),"
  end
  "        \"#{name}\": [\n" + stamps.join("\n") + "\n        ],"
end
File.write('Shared/WardrobePixels.swift', <<~SWIFT)
  // Generated from Design/Art/Layers by Tools/compile_wardrobe.rb.
  // A–D skin, E–H hair, I–L clothing, M onward fixed inks. Dots are transparent.
  enum WardrobePixels {
      struct Stamp {
          let x, y, width: Int
          let data: [UInt8]
      }
      static let fixed = [#{fixed.map { |v| '0x'+v }.join(', ')}]
      static let layers: [String: [Stamp]] = [
  #{layers.join("\n")}
      ]
  }
SWIFT
