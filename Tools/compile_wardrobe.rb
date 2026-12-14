# Convert the artist's horizontal SVG pixel runs into indexed 40x40 layers.
# Both targets compile the generated Swift so widgets need no SVG engine.
Dir.chdir(File.expand_path('..', __dir__))
slots = %w[skin0 skin1 skin2 skin3 hair0 hair1 hair2 hair3 cloth0 cloth1 cloth2 cloth3]
# Match the exported Swimmer.png's sRGB outline and eye white inks.
inks = { '352951' => '281d40', 'fffbeb' => 'fffae6' }
fixed = []
layers = %w[body fins crest bob braid tide slicker courier].map do |name|
  rows = Array.new(40) { '.' * 40 }
  svg = File.read("Design/Art/Layers/#{name}.svg")
  paths = svg.scan(/<path (?:class="(\w+)" )?fill="#([a-f0-9]{6})" d="([^"]+)"\/>/)
  raise "Unexpected SVG: #{name}" unless paths.size == svg.scan(/<path /).size && paths.any?
  paths.each do |slot, hex, commands|
    index = slots.index(slot)
    if index.nil?
      raise "Unexpected color slot #{slot}" if slot && !slot.start_with?('fin')
      hex = inks.fetch(hex, hex)
      fixed << hex unless fixed.include?(hex)
      index = slots.count + fixed.index(hex)
    end
    commands.split('Z').each do |run|
      match = /\AM(\d+) (\d+)h(\d+)v1h-\3\z/.match(run) or raise "Non-pixel run: #{run}"
      x,y,width = match.captures.map(&:to_i)
      raise 'Run outside frame' if x + width > 40 || y >= 40
      rows[y][x,width] = (65 + index).chr * width
    end
  end
  "        \"#{name}\": \"\"\"\n" + rows.map { |r| '        ' + r }.join("\n") + "\n        \"\"\","
end
File.write('Shared/WardrobePixels.swift', <<~SWIFT)
  // Generated from Design/Art/Layers by Tools/compile_wardrobe.rb.
  // A–D skin, E–H hair, I–L clothing, M onward fixed inks. Dots are transparent.
  enum WardrobePixels {
      static let fixed = [#{fixed.map { |v| '0x'+v }.join(', ')}]
      static let layers: [String: [UInt8]] = [
  #{layers.join("\n")}
      ].mapValues { $0.utf8.filter { $0 != 10 } }
  }
SWIFT
