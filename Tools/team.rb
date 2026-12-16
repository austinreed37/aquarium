# One local board for every linked Aquarium checkout. No shell interpolation or network.
require 'erb'
require 'fileutils'
require 'open3'
require 'tempfile'
require 'time'
require_relative 'agent_plan'

class TeamBoard
  CLOSED = %w[done cancelled].freeze
  PHASES = (%w[active blocked review] + CLOSED).freeze
  PLAN = %w[reads writes generate rules].freeze

  def initialize(dir)
    @dir = dir
    @file = File.join(dir, 'state.json')
  end

  def self.atomic(path, text)
    Tempfile.create(['.next-', '.tmp'], File.dirname(path)) do |file|
      file.write(text)
      file.flush
      file.fsync
      File.rename(file.path, path)
    end
  end

  def tasks
    if !File.exist?(@file) && File.exist?(File.join(@dir, 'initialized'))
      raise ArgumentError, 'Missing state.json. Reconcile registered tasks before resuming.'
    end
    return [] unless File.exist?(@file)
    state = JSON.parse(File.read(@file))
    unless state.is_a?(Hash) && state['version'] == 1 && state['tasks'].is_a?(Array)
      raise ArgumentError, 'Invalid board format. Preserve state.json and reconcile before writing.'
    end
    rows = state['tasks']
    rows.each do |row|
      unless row.is_a?(Hash) && PHASES.include?(row['phase']) && row['revision'].is_a?(Integer) &&
             %w[id owner title root branch base updated].all? { |k| row[k].is_a?(String) && !row[k].empty? } &&
             row['writes'].is_a?(Array) && row['reads'].is_a?(Array) && row['rules'].is_a?(Hash)
        raise ArgumentError, 'Invalid task record'
      end
      Time.iso8601(row['updated'])
    end
    rows
  end

  def claim(context, attrs)
    change do |rows|
      fields!(attrs, %w[id owner title note] + PLAN)
      id = string!(attrs, 'id')
      raise ArgumentError, "Task #{id} already exists" if rows.any? { |t| t['id'] == id }
      row = {'id'=>id, 'owner'=>string!(attrs, 'owner'), 'title'=>string!(attrs, 'title'),
             'branch'=>context.fetch('branch'), 'root'=>context.fetch('root'), 'base'=>context.fetch('head'),
             'phase'=>'active', 'revision'=>1, 'note'=>attrs.key?('note') ? string!(attrs, 'note') : '', 'commit'=>''}
      scope!(row, attrs)
      check!(row, rows)
      row
    end
  end

  def update(context, attrs)
    change do |rows|
      fields!(attrs, %w[id owner revision phase note] + PLAN)
      row = rows.find { |t| t['id'] == attrs['id'] }
      raise ArgumentError, 'Missing or closed task' unless row && !CLOSED.include?(row['phase'])
      unless row['owner'] == attrs['owner'] && row['revision'] == attrs['revision'] &&
             row['root'] == context['root'] && row['branch'] == context['branch']
        raise ArgumentError, 'Owner, checkout or revision changed. Reread the board.'
      end
      raise ArgumentError, 'Unknown task phase' unless PHASES.include?(attrs['phase'])
      row['note'] = string!(attrs, 'note')
      row['phase'] = attrs['phase']
      row['revision'] += 1
      if CLOSED.include?(row['phase'])
        row['commit'] = context.fetch('head')
      else
        unless (attrs.keys & PLAN).empty?
          raise ArgumentError, 'Replace the entire scope with reads, writes, generate and rules' unless (PLAN - attrs.keys).empty?
          scope!(row, attrs)
        end
        check!(row, rows)
      end
      row
    end
  end

  # Use a stable lock inode, separate from files atomically replaced underneath it.
  def locked
    FileUtils.mkdir_p(@dir, mode: 0700)
    File.open(File.join(@dir, 'board.lock'), File::RDWR | File::CREAT, 0600) do |lock|
      raise 'Board lock unavailable' unless lock.flock(File::LOCK_EX)
      yield
    end
  end

  private

  def change
    locked do
      rows = tasks
      row = yield rows
      row['updated'] = Time.now.utc.iso8601
      rows.delete(row)
      rows.unshift(row)
      TeamBoard.atomic(@file, JSON.pretty_generate('version'=>1, 'tasks'=>rows) + "\n")
      marker = File.join(@dir, 'initialized')
      TeamBoard.atomic(marker, "1\n") unless File.exist?(marker)
      row
    end
  end

  def fields!(attrs, allowed)
    raise ArgumentError, 'Expected a JSON object' unless attrs.is_a?(Hash)
    extra = attrs.keys - allowed
    raise ArgumentError, "Unknown fields #{extra.join(', ')}" unless extra.empty?
  end

  def string!(attrs, key)
    v = attrs[key]
    raise ArgumentError, "Invalid #{key}" unless v.is_a?(String) && !v.strip.empty? && !v.match?(/[[:cntrl:]]/)
    v.strip
  end

  def scope!(row, attrs)
    plan = attrs.select { |k, _| PLAN.include?(k) }.merge('id'=>row['id'])
    job = AgentPlan.schedule([plan]).first.first
    inputs = plan.fetch('generate', []).flat_map { |name| AgentPlan.generator(name).first }
    row['reads'] = (plan.fetch('reads', []) + inputs).uniq
    row['writes'] = job[:writes]
    row['rules'] = job[:rules]
    (row['writes'] + row['reads']).each do |path|
      raise ArgumentError, 'Use project sources only' if path.match?(%r{\A(?:\.git|\.build)(?:/|$)}i)
    end
  end

  def keys(row, field)
    row.fetch(field).map { |path| AgentPlan.path_key(path) }
  end

  def check!(row, rows)
    writes = keys(row, 'writes')
    rows.each do |other|
      next if other['id'] == row['id'] || CLOSED.include?(other['phase'])
      owner = "#{other['id']} (#{other['owner']}, #{other['branch']})"
      existing = keys(other, 'writes')
      if other['root'] == row['root'] && !writes.empty? && !existing.empty?
        raise ArgumentError, "Checkout reserved by #{owner}"
      end
      overlap = (writes & (existing + keys(other, 'reads'))) | (keys(row, 'reads') & existing)
      raise ArgumentError, "#{overlap.join(', ')} reserved by #{owner}" unless overlap.empty?
      row['rules'].each do |key, value|
        next if !other['rules'].key?(key) || other['rules'][key] == value
        raise ArgumentError, "Resolve #{key} with #{owner}"
      end
    end
  end
end

class AquariumTeam
  def initialize
    @root = git(Dir.pwd, 'rev-parse', '--show-toplevel')
    common = git(@root, 'rev-parse', '--path-format=absolute', '--git-common-dir')
    @main = File.dirname(common)
    raise 'Expected an Aquarium checkout' unless File.basename(common) == '.git'
    @dir = File.join(@main, '.build', 'team')
    @board = TeamBoard.new(@dir)
    @page = File.join(@dir, 'Board.html')
  end

  def run(action)
    case action
    when 'status' then report(snapshot)
    when 'json' then puts JSON.pretty_generate(snapshot)
    when 'refresh' then publish
    when 'claim', 'update'
      attrs = JSON.parse($stdin.read)
      info = context
      raise 'Use a named branch to claim work' if info['branch'] == 'HEAD'
      result = @board.public_send(action, info, attrs)
      puts "#{result['id']} #{result['phase']} revision #{result['revision']}"
      begin
        publish
      rescue StandardError => error
        warn "Task saved. Board refresh failed: #{error.message}"
      end
    else
      raise ArgumentError, 'Expected status, json, claim, update or refresh'
    end
  end

  private

  def git(root, *args)
    text, _, status = Open3.capture3('git', '--no-optional-locks', '-C', root, *args)
    raise "Cannot read #{args.first} in #{root}" unless status.success?
    text.chomp
  end

  def context
    {'root'=>@root, 'branch'=>git(@root, 'rev-parse', '--abbrev-ref', 'HEAD'),
     'head'=>git(@root, 'rev-parse', 'HEAD')}
  end

  def worktrees
    git(@main, 'worktree', 'list', '--porcelain', '-z').split("\0\0").map do |record|
      path = record.split("\0").first.delete_prefix('worktree ')
      raise 'Missing checkout' unless File.exist?(File.join(path, '.git'))
      branch = git(path, 'rev-parse', '--abbrev-ref', 'HEAD')
      head = git(path, 'rev-parse', 'HEAD')
      ahead, behind = git(path, 'rev-list', '--left-right', '--count', "#{head}...refs/heads/main").split.map(&:to_i)
      changes = git(path, 'status', '--porcelain', '-uall', '--no-renames').lines.map(&:chomp)
      {'path'=>path, 'branch'=>branch, 'head'=>head, 'ahead'=>ahead, 'behind'=>behind,
       'dirty'=>changes.size, 'changes'=>changes}
    rescue RuntimeError
      raise if path == @main
      name = record.split("\0").find { |item| item.start_with?('branch ') }
      {'path'=>path, 'branch'=>(name || 'HEAD').delete_prefix('branch refs/heads/'), 'unavailable'=>true}
    end
  end

  def snapshot
    memory = git(@main, 'show', 'refs/heads/main:Design/Agents/Memory.md')
    now = Time.now.utc
    rows = @board.tasks
    rows.each do |t|
      t['stale'] = !TeamBoard::CLOSED.include?(t['phase']) && now - Time.iso8601(t['updated']) > 7200
    end
    {'updated'=>now.iso8601, 'memory'=>memory, 'worktrees'=>worktrees, 'tasks'=>rows}
  end

  def h(value)
    ERB::Util.html_escape(value.to_s)
  end

  def publish
    # Serialize rendering too. A slow writer must never overwrite a newer board.
    @board.locked do
      data = snapshot
      template = File.read(File.expand_path('../Design/Agents/Board.html.erb', __dir__))
      TeamBoard.atomic(@page, ERB.new(template).result(binding))
    end
    puts @page
  end

  def report(data)
    puts "Aquarium team • #{data['updated']} • current checkout #{@root}"
    active, history = data['tasks'].partition { |t| !TeamBoard::CLOSED.include?(t['phase']) }
    puts "\nAssignments"
    puts 'No active claims. Check worktrees and verify availability.' if active.empty?
    active.each do |t|
      puts "#{t['stale'] ? 'STALE ' : ''}#{t['phase']} #{t['id']} v#{t['revision']} • #{t['owner']} • #{t['title']}"
      puts "  #{t['branch']} @ #{t['base'][0,10]} • #{t['root']} • updated #{t['updated']}"
      puts "  #{t['note']}" unless t['note'].empty?
      puts "  Writes #{t['writes'].join(', ')}" unless t['writes'].empty?
      puts "  Stable inputs #{t['reads'].join(', ')}" unless t['reads'].empty?
      puts "  Rules #{t['rules'].to_json}" unless t['rules'].empty?
    end
    puts "\nWorktrees compared with main"
    data['worktrees'].each do |wt|
      if wt['unavailable']
        puts "UNAVAILABLE • #{wt['branch']} • #{wt['path']} • verify before reuse"
        next
      end
      unclaimed = wt['dirty'] > 0 && active.none? { |t| t['root'] == wt['path'] && !t['writes'].empty? }
      puts "#{wt['branch']} @ #{wt['head'][0,10]} • #{wt['ahead']} ahead, #{wt['behind']} behind • #{wt['dirty']} changed • #{wt['path']}#{' • NO WRITER CLAIMED' if unclaimed}"
      puts wt['changes'].first(12).map { |line| "  #{line}" }
      puts '  More changes in git status -uall' if wt['dirty'] > 12
    end
    puts "\nRecent handoffs"
    history.first(8).each do |t|
      puts "#{t['phase']} #{t['id']} • #{t['owner']} • #{t['branch']} @ #{t['commit'][0,10]} • #{t['updated']} • #{t['title']}"
      puts "  #{t['note']}"
    end
    puts "\nProject memory from main", data['memory']
  end
end

if $PROGRAM_NAME == __FILE__
  begin
    AquariumTeam.new.run(ARGV.fetch(0, 'status'))
  rescue StandardError => error
    warn "Team board: #{error.message}"
    exit 1
  end
end
