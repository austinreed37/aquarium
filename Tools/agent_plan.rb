# Build a schedule for one Aquarium prompt. No file changes or agent launches.
require 'json'
require 'tsort'

module AgentPlan
  module_function

  # Reserve the full output set even when the artist changes just one sprite.
  def generator(name)
    script = "Tools/#{name}.rb"
    case name
    when 'compile_wardrobe'
      layers = Dir.glob(File.join(__dir__, '../Design/Art/Layers/*.svg'))
      [[script] + layers.map { |p| "Design/Art/Layers/#{File.basename(p)}" }, ['Shared/WardrobePixels.swift']]
    when 'coastal'
      dir = 'Design/Isometric/Furniture'
      names = %w[armchair table tv stool nightstand nook rug tub hamper]
      outputs = names.flat_map { |id| ["Art/prop-#{id}.png", "#{dir}/#{id}.svg"] }
      [[script, 'Tools/room_art.rb', 'Tools/lounge.rb', 'Tools/study.rb', 'Tools/bath.rb'],
       outputs + ["#{dir}/Coastal.png", "#{dir}/Coastal.svg"]]
    when 'furniture', 'objects'
      furniture = name == 'furniture'
      directory = "Design/Isometric/#{name.capitalize}"
      names = furniture ? %w[bookshelf desk bed couch carpet ladder mirror beanbag] :
                          %w[duck lamp plant camera bubbler oyster seaweed fountain rock]
      sheets = furniture ? %w[Lineup.svg Lineup.png] : %w[Objects.svg Objects.png study.png]
      outputs = names.flat_map { |id| ["Art/prop-#{id}.png", "#{directory}/#{id}.svg"] }
      [furniture ? [script, 'Tools/room_art.rb'] : [script], outputs + sheets.map { |file| "#{directory}/#{file}" }]
    else
      raise ArgumentError, "Unknown generator #{name}"
    end
  end

  def list(row, key)
    items = row.fetch(key, [])
    unless items.is_a?(Array) && items.all? { |v| v.is_a?(String) && !v.strip.empty? }
      raise ArgumentError, "#{row['id']} needs a list of strings for #{key}"
    end
    items.dup
  end

  def path_key(path)
    if path.match?(/[\x00-\x1f*?\[\]{}\\]/) || path.split('/', -1).any? { |s| ['', '.', '..'].include?(s) }
      raise ArgumentError, "Use exact project-relative files: #{path.inspect}"
    end
    path.unicode_normalize(:nfc).downcase
  end

  def schedule(rows)
    raise ArgumentError, 'Expected a nonempty task array' unless rows.is_a?(Array) && !rows.empty?
    jobs = {}
    choices = {}
    rows.each do |row|
      unless row.is_a?(Hash) && (row.keys - %w[id reads writes after rules generate]).empty?
        raise ArgumentError, "Invalid task or unknown field: #{row.inspect}"
      end
      id = row['id']
      unless id.is_a?(String) && id.match?(/\A[a-z0-9_-]+\z/) && !jobs.key?(id)
        raise ArgumentError, "Invalid or duplicate id: #{id.inspect}"
      end
      reads, writes, after = %w[reads writes after].map { |key| list(row, key) }
      list(row, 'generate').each do |name|
        inputs, outputs = generator(name)
        reads.concat(inputs)
        writes.concat(outputs)
      end
      rules = row.fetch('rules', {})
      raise ArgumentError, "Expected rules object for #{id}" unless rules.is_a?(Hash)
      rules.each do |key, value|
        unless key.match?(/\A[a-z0-9_.-]+\z/) && value.is_a?(String) && !value.strip.empty?
          raise ArgumentError, "Expected a rule key and text value in #{id}"
        end
        other, choice = choices[key]
        if other && choice != value
          raise ArgumentError, "Resolve #{key} before dispatch: #{other} wants #{choice.inspect}, #{id} wants #{value.inspect}"
        end
        choices[key] = [id, value]
      end
      jobs[id] = { reads: reads.map { |p| path_key(p) }, writes: writes.uniq,
                   keys: writes.map { |p| path_key(p) }, after: after, rules: rules }
    end

    # A reader waits for its writer. Two writers wait for each other, which
    # groups them under a single owner, including transitive overlaps.
    dependencies = {}
    jobs.each do |id, job|
      deps = job[:after].dup
      bad = deps - (jobs.keys - [id])
      raise ArgumentError, "Invalid dependency for #{id}: #{bad.join(', ')}" unless bad.empty?
      jobs.each do |other, producer|
        next if other == id
        deps << other unless ((job[:reads] + job[:keys]) & producer[:keys]).empty?
      end
      dependencies[id] = deps.uniq
    end
    # Explicit prerequisites must still be possible inside a combined job.
    begin
      order = TSort.tsort(jobs.keys.method(:each), ->(id, &block) { jobs[id][:after].each(&block) })
    rescue TSort::Cyclic => e
      raise ArgumentError, "Circular after constraints: #{e.message}"
    end
    groups = TSort.strongly_connected_components(jobs.keys.method(:each),
                                                 ->(id, &block) { dependencies.fetch(id).each(&block) })
    waves = []
    completed = []
    until groups.empty?
      ready, groups = groups.partition do |group|
        group.all? { |id| (dependencies[id] - completed - group).empty? }
      end
      waves << ready.map do |group|
        ids = order & group
        members = jobs.values_at(*ids)
        { owner: (jobs.keys & group).first, tasks: ids, writes: members.flat_map { |m| m[:writes] }.uniq,
          rules: members.reduce({}) { |all, m| all.merge(m[:rules]) } }
      end
      completed.concat(ready.flatten)
    end
    waves
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    puts JSON.pretty_generate(AgentPlan.schedule(JSON.parse(ARGF.read)))
  rescue JSON::ParserError, ArgumentError, SystemCallError => e
    abort e.message
  end
end
