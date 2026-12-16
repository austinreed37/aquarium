require 'minitest/autorun'
require 'tmpdir'
require 'fileutils'
require 'rbconfig'
require_relative '../Tools/agent_plan'

class AgentPlanChecks < Minitest::Test
  ROOT = File.expand_path('..', __dir__)

  def test_hallway
    rows = JSON.parse(File.read(File.join(ROOT, 'Design/Agents/hallway.json')))
    plan = AgentPlan.schedule(rows)
    assert_equal [%w[duck straight], %w[editor geometry-tests motion], %w[review]],
                 plan.map { |wave| wave.map { |job| job[:owner] }.sort }
    assert_equal %w[straight bend], plan.first.find { |job| job[:owner] == 'straight' }[:tasks]
    assert_empty plan.last.first[:writes]
  end

  def test_same_rule_different_files
    error = assert_raises(ArgumentError) do
      AgentPlan.schedule([
        {'id'=>'ui', 'writes'=>['App/ExpansionTools.swift'], 'rules'=>{'attachment.minimum'=>'1'}},
        {'id'=>'model', 'writes'=>['Shared/Habitat.swift'], 'rules'=>{'attachment.minimum'=>'2'}}
      ])
    end
    assert_match(/attachment.minimum.*ui.*model/, error.message)
  end

  def test_transitive_collision_and_case_alias
    plan = AgentPlan.schedule([
      {'id'=>'a', 'writes'=>['Shared/Tank.swift'], 'after'=>['c']},
      {'id'=>'b', 'writes'=>['shared/tank.swift', 'App/Aquarium.swift']},
      {'id'=>'c', 'writes'=>['App/Aquarium.swift']}
    ])
    assert_equal 1, plan.flatten.size
    assert_equal 'a', plan.first.first[:owner]
    tasks = plan.first.first[:tasks]
    assert_operator tasks.index('c'), :<, tasks.index('a')
  end

  def test_mutual_consumers_have_one_writer
    plan = AgentPlan.schedule([
      {'id'=>'a', 'writes'=>['A'], 'reads'=>['B']},
      {'id'=>'b', 'writes'=>['B'], 'reads'=>['A']}
    ])
    assert_equal [%w[a b]], plan.flatten.map { |job| job[:tasks] }
  end

  def test_unsafe_plans
    [
      [{'id'=>'x', 'after'=>['unknown']}],
      [{'id'=>'x', 'after'=>['y']}, {'id'=>'y', 'after'=>['x']}],
      [{'id'=>'x'}, {'id'=>'x'}],
      [{'id'=>'x', 'write'=>['Shared/Tank.swift']}],
      [{'id'=>'x', 'writes'=>['Shared/*.swift']}],
      [{'id'=>'x', 'writes'=>['App/../Shared/Tank.swift']}],
      [{'id'=>'x', 'generate'=>['unknown']}]
    ].each { |plan| assert_raises(ArgumentError) { AgentPlan.schedule(plan) } }
  end

  def test_generated_outputs_are_reserved
    plan = AgentPlan.schedule([
      {'id'=>'hair', 'writes'=>['Design/Art/Layers/bob.svg']},
      {'id'=>'compiler', 'generate'=>['compile_wardrobe']},
      {'id'=>'preview', 'reads'=>['Shared/WardrobePixels.swift']}
    ])
    assert_equal [%w[hair], %w[compiler], %w[preview]], plan.map { |wave| wave.map { |job| job[:owner] } }
    plan = AgentPlan.schedule([
      {'id'=>'sheets', 'generate'=>['objects']},
      {'id'=>'lamp', 'writes'=>['Art/prop-lamp.png']}
    ])
    assert_equal [%w[sheets lamp]], plan.flatten.map { |job| job[:tasks] }
  end

  # Only run copies. The scripts write relative to their own parent folder.
  def test_output_lists_match_real_generators
    %w[compile_wardrobe objects furniture coastal].each do |name|
      inputs, outputs = AgentPlan.generator(name)
      Dir.mktmpdir do |dir|
        (inputs + outputs).each { |file| FileUtils.mkdir_p(File.dirname(File.join(dir, file))) }
        inputs.each { |file| FileUtils.cp(File.join(ROOT, file), File.join(dir, file)) }
        assert system(RbConfig.ruby, "Tools/#{name}.rb", chdir: dir)
        files = Dir.glob('**/*', base: dir).select { |file| File.file?(File.join(dir, file)) }
        assert_equal outputs.sort, (files - inputs).sort, name
      end
    end
  end
end
