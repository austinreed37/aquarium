# Local recovery only. A snapshot never moves a branch or replaces the real index.
require 'open3'
require 'tmpdir'

module Checkpoints
  module_function

  def git(root, *arguments, index: nil, input: '')
    env = %w[GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY].to_h { |key| [key, nil] }
    env.merge!('GIT_INDEX_FILE' => index, 'GIT_OPTIONAL_LOCKS' => '0', 'GIT_TERMINAL_PROMPT' => '0')
    out, _error, status = Open3.capture3(env, '/usr/bin/git', '-C', root,
      '-c', 'core.hooksPath=/dev/null', '-c', 'core.fsmonitor=false',
      *arguments, stdin_data: input)
    raise "git #{arguments.first} failed" unless status.success?
    out.chomp
  end

  def busy?(dir)
    %w[index.lock HEAD.lock MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD REBASE_HEAD
       rebase-merge rebase-apply sequencer BISECT_START].any? { |p| File.exist?(File.join(dir, p)) }
  end

  def save(root)
    root = git(root, 'rev-parse', '--show-toplevel')
    dir = git(root, 'rev-parse', '--absolute-git-dir')
    return if busy?(dir)
    branch = git(root, 'rev-parse', '--symbolic-full-name', 'HEAD')
    return unless branch.start_with?('refs/heads/')
    return if git(root, 'config', '--type=bool', '--default=false', '--get', 'core.sparseCheckout') == 'true'
    return if git(root, 'status', '--porcelain', '--untracked-files=no').empty?
    return unless git(root, 'ls-files', '-u').empty?
    head = git(root, 'rev-parse', '--verify', 'HEAD')
    ref = branch.sub('refs/heads/', 'refs/aquarium/checkpoints/')
    previous = git(root, 'for-each-ref', '--format=%(refname) %(objectname)', ref)
               .lines.map(&:split).to_h[ref]
    # Start at HEAD so even staged new files stay out. Read current working bytes.
    tree = Dir.mktmpdir('aquarium-index') do |temp|
      index = File.join(temp, 'index')
      git(root, 'read-tree', head, index: index)
      git(root, 'add', '-u', '--', '.', index: index)
      git(root, 'write-tree', index: index)
    end
    return if tree == git(root, 'rev-parse', "#{head}^{tree}")
    return if previous && tree == git(root, 'rev-parse', "#{previous}^{tree}")
    return if busy?(dir) || git(root, 'rev-parse', 'HEAD') != head ||
              git(root, 'rev-parse', '--symbolic-full-name', 'HEAD') != branch
    message = "Recovery for #{branch.delete_prefix('refs/heads/')} at #{head}"
    snapshot = git(root, 'commit-tree', tree, '-p', previous || head, '-m', message)
    # Compare and swap both the source branch and the recovery ref in one transaction.
    git(root, 'update-ref', '--stdin', input:
      "verify #{branch} #{head}\nupdate #{ref} #{snapshot} #{previous || '0' * head.size}\n")
    puts "#{ref} #{snapshot}"
  end

  def sweep(root)
    root = File.realpath(root)
    common = File.join(root, '.git')
    raise 'Expected the primary Aquarium checkout' unless File.directory?(common)
    records = git(root, 'worktree', 'list', '--porcelain', '-z').split("\0\0")
    failed = false
    records.each do |record|
      path = record.split("\0").first.delete_prefix('worktree ')
      next unless File.directory?(path)
      next unless File.realpath(git(path, 'rev-parse', '--path-format=absolute', '--git-common-dir')) == common
      save(path)
    rescue StandardError => error
      warn "#{Time.now}: #{File.basename(File.dirname(path))}: #{error.message}"
      failed = true
    end
    raise 'Some worktrees could not be checkpointed' if failed
  end

  # Owned by the coordinator's terminal, with no persistent background service.
  def watch(root)
    capture = File.directory?(File.join(root, '.git')) ? :sweep : :save
    public_send(capture, root)
    puts 'Checkpointing every five minutes. Press Return for a final snapshot and exit.'
    until IO.select([$stdin], nil, nil, 300)
      begin
        public_send(capture, root)
      rescue StandardError => error
        warn "#{Time.now}: #{error.message}. Retrying in five minutes."
      end
    end
    public_send(capture, root)
  end
end

if $PROGRAM_NAME == __FILE__
  case ARGV
  when ['save']
    Checkpoints.save(Dir.pwd)
  when ['sweep']
    Checkpoints.sweep(Dir.pwd)
  when ['watch']
    Checkpoints.watch(Dir.pwd)
  else
    abort 'From a checkout root: ruby Tools/checkpoints.rb save | watch | sweep (primary only)'
  end
end
