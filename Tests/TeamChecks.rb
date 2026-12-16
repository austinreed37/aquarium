require 'minitest/autorun'
require 'tmpdir'
require 'json'
require_relative '../Tools/team'

class TeamChecks < Minitest::Test
  MAIN = {'root'=>'/example/main', 'branch'=>'main', 'head'=>'a' * 40}.freeze
  ART = MAIN.merge('root'=>'/example/art', 'branch'=>'codex/visuals').freeze

  def with_board
    Dir.mktmpdir('aquarium-team') do |dir|
      yield TeamBoard.new(dir), TeamBoard.new(dir), dir
    end
  end

  def job(id, options)
    {'id'=>id, 'title'=>"Work on #{id}", 'owner'=>"agent-#{id}"}.merge(options)
  end

  def test_simultaneous_claims_have_one_winner
    [
      [{'writes'=>['Shared/Tank.swift']}, {'writes'=>['shared/tank.swift']}],
      [{'generate'=>['coastal']}, {'writes'=>['Art/prop-tub.png']}]
    ].each do |first, second|
      with_board do |a, b, dir|
        ready, start = Queue.new, Queue.new
        contenders = [[a, MAIN, job('one', first)], [b, ART, job('two', second)]]
        threads = contenders.map do |board, context, task|
          Thread.new do
            ready << true
            start.pop
            board.claim(context, task).fetch('id')
          rescue ArgumentError
            nil
          end
        end
        2.times { ready.pop }
        2.times { start << true }
        winners = threads.map(&:value).compact
        assert_equal 1, winners.size
        assert_equal winners, TeamBoard.new(dir).tasks.map { |task| task.fetch('id') }
      end
    end
  end

  def test_cross_checkout_rules_inputs_and_writer_ownership
    with_board do |a, b|
      a.claim(MAIN, job('level', 'writes'=>['Shared/Habitat.swift'], 'reads'=>['Shared/Tank.swift'],
                        'rules'=>{'join.minimum'=>'2'}))
      art = job('art', 'writes'=>['Art/prop-duck.png'], 'reads'=>['Shared/Tank.swift'])
      assert_raises(ArgumentError) { b.claim(MAIN, art) }
      assert_raises(ArgumentError) { b.claim(ART, art.merge('rules'=>{'join.minimum'=>'1'})) }
      assert_raises(ArgumentError) { b.claim(ART, art.merge('writes'=>['Shared/Tank.swift'])) }
      assert_raises(ArgumentError) { b.claim(ART, art.merge('reads'=>['Shared/Habitat.swift'])) }
      b.claim(ART, art.merge('rules'=>{'join.minimum'=>'2'}))
      assert_equal %w[art level], a.tasks.map { |row| row.fetch('id') }.sort
    end
  end

  def test_handoff_requires_current_owner_checkout_and_revision
    with_board do |a, b|
      task = job('motion', 'writes'=>['App/TankMotion.swift'])
      initial = a.claim(MAIN, task)
      assert_equal 'active', initial['phase']
      assert_equal 1, initial['revision']
      change = {'id'=>'motion', 'owner'=>'agent-motion', 'revision'=>1,
                'phase'=>'blocked', 'note'=>'Waiting for a decision'}
      assert_raises(ArgumentError) { b.update(MAIN, change.merge('owner'=>'another')) }
      assert_raises(ArgumentError) { b.update(ART, change) }
      assert_raises(ArgumentError) { b.update(MAIN.merge('branch'=>'codex/other'), change) }
      assert_equal 2, a.update(MAIN, change)['revision']
      assert_equal 'blocked', b.tasks.first['phase']
      next_job = job('walk', 'writes'=>task['writes'])
      assert_raises(ArgumentError) { b.claim(ART, next_job) }
      assert_raises(ArgumentError) { a.update(MAIN, change.merge('phase'=>'cancelled')) }
      a.update(MAIN, change.merge('revision'=>2, 'phase'=>'cancelled', 'note'=>'Scope deferred'))
      assert_equal 'active', b.claim(ART, next_job)['phase']
    end
  end

  def test_scope_replacement_is_atomic
    with_board do |a, b|
      keep = 'Tools/coastal.rb'
      a.claim(MAIN, job('coast', 'writes'=>[keep], 'generate'=>['coastal']))
      change = {'id'=>'coast', 'owner'=>'agent-coast', 'revision'=>1, 'phase'=>'active',
                'note'=>'Switch to duck art', 'rules'=>{'scale'=>'small'}}
      tub = job('tub', 'writes'=>['Art/prop-tub.png'])
      assert_raises(ArgumentError) { a.update(MAIN, change) }
      assert_raises(ArgumentError) { b.claim(ART, tub) }
      replacement = change.merge('writes'=>[keep, 'Art/prop-duck.png'], 'reads'=>[], 'generate'=>[])
      assert_equal 2, a.update(MAIN, replacement)['revision']
      assert_raises(ArgumentError) { b.claim(ART, job('script', 'writes'=>[keep])) }
      assert_raises(ArgumentError) { b.claim(ART, job('duck', 'writes'=>['Art/prop-duck.png'])) }
      assert_equal 'active', b.claim(ART, tub)['phase']
    end
  end

  def test_damaged_board_blocks_writes_without_losing_data
    with_board do |a, _, dir|
      file = File.join(dir, 'state.json')
      File.write(file, '{"tasks":[')
      assert_raises(ArgumentError, JSON::ParserError) do
        a.claim(MAIN, job('level', 'writes'=>['Shared/Habitat.swift']))
      end
      assert_equal '{"tasks":[', File.read(file)
    end
  end
end
