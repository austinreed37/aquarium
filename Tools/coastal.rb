# frozen_string_literal: true
# Run ruby Tools/coastal.rb to export the nine approved furniture designs.
require_relative 'lounge'
require_relative 'study'
require_relative 'bath'

pieces = lounge_pieces + study_pieces + bath_pieces
export_pieces(pieces)
svg_doc("#{OUT}/Coastal.svg",192,192,pieces.each_with_index.map { |p,i| p.svg((i%3)*64,(i/3)*64) }.join("\n"))
rows = pieces.each_slice(3).flat_map do |set|
  64.times.map { |j| set.flat_map { |p| p.pixels[j] } }
end
png("#{OUT}/Coastal.png",rows.flat_map { |r| [r.flat_map { |n| [n]*6 }]*6 })
