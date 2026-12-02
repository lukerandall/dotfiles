# frozen_string_literal: true

require 'minitest/autorun'
require 'fileutils'
require 'open3'
require 'tmpdir'

# Runs bin/remote-heavy with stub ssh, rsync and deadband commands that record their calls.
class RemoteHeavyTest < Minitest::Test
  SCRIPT = File.expand_path('../bin/remote-heavy', __dir__)

  def setup
    @dir = Dir.mktmpdir('remote-heavy')
    @log = File.join(@dir, 'calls.log')
    @stubs = File.join(@dir, 'stubs')
    FileUtils.mkdir_p(@stubs)
    stub('ssh', <<~SH)
      [ -n "${STUB_SSH_DOWN:-}" ] && exit 255
      if [ "${@: -1}" = -s ]; then echo "ssh-script: $(cat)" >> "$LOG"; exit "${STUB_EXIT:-0}"; fi
      echo "ssh: ${@: -1}" >> "$LOG"
    SH
    stub('rsync', 'echo "rsync: ${@: -2:1} ${@: -1}" >> "$LOG"')
    stub('deadband', 'echo "deadband: $*" >> "$LOG"')
    @checkout = File.join(@dir, 'ws-one', 'dispatch')
    FileUtils.mkdir_p(File.join(@checkout, 'crates', 'model'))
    system('git', 'init', '-q', @checkout, exception: true)
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def stub(name, body)
    path = File.join(@stubs, name)
    File.write(path, "#!/bin/bash\n#{body}\n")
    File.chmod(0o755, path)
  end

  def run_script(*args, env: {}, cwd: @checkout)
    env = { 'PATH' => "#{@stubs}:#{ENV.fetch('PATH')}", 'LOG' => @log, 'HEAVY_WHO' => nil,
            'REMOTE_HEAVY_LOCAL' => nil, 'REMOTE_HEAVY_HOST' => 'm1' }.merge(env)
    _out, err, status = Open3.capture3(env, SCRIPT, *args, chdir: cwd)
    [err, status.exitstatus]
  end

  def calls = File.exist?(@log) ? File.read(@log) : ''

  def test_a_cargo_test_job_runs_on_the_m1_in_a_copy_named_after_the_parent_and_checkout
    _err, status = run_script('--', 'cargo', 'nextest', 'run')
    assert_equal 0, status
    assert_includes calls, 'ssh: mkdir -p remote-builds.noindex/ws-one-dispatch'
    assert_match %r{rsync: \S+/ws-one/dispatch/ m1:remote-builds.noindex/ws-one-dispatch/}, calls
    assert_match(/deadband run --label ws-one-dispatch -- cargo nextest run/, calls)
    refute_match(/^deadband:/, calls)
  end

  def test_the_job_runs_in_the_same_subdirectory_on_the_m1
    run_script('--', 'cargo', 'clippy', cwd: File.join(@checkout, 'crates', 'model'))
    assert_includes calls, 'cd ~/remote-builds.noindex/ws-one-dispatch/crates/model &&'
  end

  def test_a_toolchain_argument_does_not_hide_the_subcommand
    run_script('--', 'cargo', '+nightly', 'check')
    assert_match(/-- cargo \+nightly check/, calls)
  end

  def test_the_exit_status_of_the_remote_job_is_returned
    _err, status = run_script('--', 'cargo', 'test', env: { 'STUB_EXIT' => '101' })
    assert_equal 101, status
  end

  def test_cargo_build_runs_here_through_deadband
    run_script('--', 'cargo', 'build')
    assert_includes calls, 'deadband: run --label ws-one-dispatch -- cargo build'
    refute_match(/^ssh/, calls)
  end

  def test_other_commands_run_here_through_deadband
    run_script('--', 'pnpm', 'test')
    assert_includes calls, 'deadband: run --label ws-one-dispatch -- pnpm test'
  end

  def test_local_runs_a_test_job_here
    run_script('--local', '--', 'cargo', 'test')
    assert_includes calls, 'deadband: run --label ws-one-dispatch -- cargo test'
    refute_match(/^ssh/, calls)
  end

  def test_the_environment_variable_runs_a_test_job_here
    run_script('--', 'cargo', 'test', env: { 'REMOTE_HEAVY_LOCAL' => '1' })
    assert_includes calls, 'deadband: run --label ws-one-dispatch -- cargo test'
  end

  def test_an_unreachable_m1_runs_the_job_here_and_says_so
    err, = run_script('--', 'cargo', 'test', env: { 'STUB_SSH_DOWN' => '1' })
    assert_includes err, 'the M1 (m1) did not answer; running here'
    assert_includes calls, 'deadband: run --label ws-one-dispatch -- cargo test'
  end

  def test_heavy_who_labels_the_job
    run_script('--', 'cargo', 'test', env: { 'HEAVY_WHO' => 'my-task' })
    assert_match(/deadband run --label my-task -- cargo test/, calls)
  end
end
