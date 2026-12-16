require 'minitest/autorun'
require 'fileutils'
require 'open3'
require 'rbconfig'
require 'tmpdir'

class CheckpointChecks < Minitest::Test
  TOOL = File.expand_path('../Tools/checkpoints.rb', __dir__)
  REFS = 'refs/aquarium/checkpoints'
  MAIN = "#{REFS}/main"

  def command(*args)
    env = {'PATH'=>ENV.fetch('PATH'), 'HOME'=>Dir.pwd, 'GIT_CONFIG_NOSYSTEM'=>'1'}
    out, err, status = Open3.capture3(env, *args, unsetenv_others: true, binmode: true)
    assert status.success?, "#{args.join(' ')} failed: #{err} #{out}"
    out
  end

  def git(*args)
    command('git', *args)
  end

  def in_repository
    Dir.mktmpdir('checkpoint') do |dir|
      Dir.chdir(dir) do
        git('init', '-q', '-b', 'main')
        git('config', 'user.name', 'Test')
        git('config', 'user.email', 'test@example.invalid')
        File.write('.gitignore', ".env\n")
        File.write('Tank.swift', 'original')
        File.write('old art.png', 'old')
        git('add', '.')
        git('commit', '-qm', 'baseline')
        yield
      end
    end
  end

  def save
    head = git('rev-parse', 'HEAD')
    branch = git('symbolic-ref', 'HEAD')
    index = File.binread('.git/index')
    command(RbConfig.ruby, TOOL, 'save')
    assert_equal index, File.binread('.git/index')
    assert_equal head, git('rev-parse', 'HEAD')
    assert_equal branch, git('symbolic-ref', 'HEAD')
  end

  def test_recovery_preserves_staging_and_excludes_new_files
    in_repository do
      File.write('.env', 'ignored')
      File.write('notes', 'private')
      File.write('new.swift', 'new')
      File.write('Tank.swift', 'staged')
      git('add', 'Tank.swift', 'new.swift')
      File.delete('old art.png')
      bytes = "unsaved\x00\xff\n".b
      File.binwrite('Tank.swift', bytes)
      save
      assert_equal %w[.gitignore Tank.swift], git('ls-tree', '-r', '--name-only', MAIN).lines.map(&:chomp)
      assert_equal bytes, git('show', "#{MAIN}:Tank.swift")
      assert_equal bytes, File.binread('Tank.swift')
      assert_equal 'staged', git('show', ':Tank.swift')
      refute File.exist?('old art.png')
    end
  end

  def test_clean_unchanged_history_and_branch_isolation
    in_repository do
      save
      assert_empty git('for-each-ref', REFS)
      File.write('Tank.swift', 'first')
      save
      first = git('rev-parse', MAIN)
      save
      assert_equal first, git('rev-parse', MAIN)
      File.write('Tank.swift', 'second')
      save
      assert_equal first, git('rev-parse', "#{MAIN}^1")
      git('checkout', '-qb', 'codex/gameplay')
      File.write('Tank.swift', 'gameplay')
      save
      assert_equal 'second', git('show', "#{MAIN}:Tank.swift")
      assert_equal 'gameplay', git('show', "#{REFS}/codex/gameplay:Tank.swift")
    end
  end

  def test_busy_checkout_is_untouched
    in_repository do
      File.write('Tank.swift', 'in progress')
      %w[.git/index.lock .git/MERGE_HEAD].each do |marker|
        contents = git('rev-parse', 'HEAD')
        File.write(marker, contents)
        save
        assert_empty git('for-each-ref', REFS)
        assert_equal contents, File.read(marker)
        File.delete(marker)
      end
    end
  end

  def test_post_commit_keeps_each_milestone
    in_repository do
      hook = '.git/hooks/post-commit'
      FileUtils.mkdir_p(File.dirname(hook))
      FileUtils.cp(File.join(File.dirname(TOOL), 'checkpoint-post-commit'), hook)
      File.chmod(0755, hook)
      commits = %w[first second].map do |version|
        File.write('Tank.swift', version)
        git('commit', '-qam', version)
        git('rev-parse', 'HEAD').chomp
      end
      commits.each do |oid|
        assert_equal oid, git('rev-parse', '--verify', "refs/aquarium/milestones/#{oid}").chomp
      end
    end
  end

  def test_watch_saves_immediately_and_exits_on_eof
    in_repository do
      File.write('Tank.swift', 'session edit')
      command(RbConfig.ruby, TOOL, 'watch')
      assert_equal 'session edit', git('show', "#{MAIN}:Tank.swift")
    end
  end
end
