require_relative 'helper'
require 'fileutils'
require 'open3'
require 'tmpdir'

# bin/bundles, run in a small repository of its own
class TestBundlesScript < Minitest::Test
  ROOT = File.expand_path('../../../..', __dir__)
  DIR  = 'Applications/TextMate/support/Bundles'

  def setup
    @tmp    = File.realpath(Dir.mktmpdir)
    @repo   = File.join(@tmp, 'repo')
    @links  = File.join(@tmp, 'links')
    @app    = File.join(@tmp, 'Some.app')
    @remote = File.join(@tmp, 'remote.git')
    write "#{@repo}/#{DIR}/Foo.tmbundle/info.plist", plist('Foo')
    write "#{@repo}/#{DIR}/Foo.tmbundle/Commands/One.tmCommand", plist('One')
    write "#{@repo}/#{DIR}/Tools.tmbundle/info.plist", plist('Tools')
    write "#{@repo}/#{DIR}/Tools.tmbundle/Support/bin/script", 'script'
    write "#{@repo}/Applications/TextMate/default.rave", %{\tfiles @helper "SharedSupport/Bundles/Tools.tmbundle/Support/bin"\n}
    write "#{@repo}/Applications/TextMate/tests/bundles/test_foo.rb", foo_test('assert true')
    write "#{@app}/Contents/SharedSupport/Bundles/Tools.tmbundle/Support/bin/helper", 'helper'
    %w[ bundles run_ruby_tests ].each { |name| write "#{@repo}/bin/#{name}", File.read(File.join(ROOT, 'bin', name)) }

    git @tmp, 'init', '-q', '--bare', '-b', 'master', @remote
    git @repo, 'init', '-q', '-b', 'master'
    git @repo, 'config', 'user.name', 'Test'
    git @repo, 'config', 'user.email', 'test@example.com'
    git @repo, 'remote', 'add', 'origin', @remote
    git @repo, 'add', '.'
    git @repo, 'commit', '-qm', 'First'
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def write(path, content)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
  end

  def plist(name)
    %{<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>name</key><string>#{name}</string></dict></plist>\n}
  end

  def foo_test(body)
    "class TestFoo < Minitest::Test\n  def test_foo = #{body}\nend\n"
  end

  def git(dir, *args)
    output, status = Open3.capture2e({ 'GIT_CONFIG_GLOBAL' => '/dev/null' }, 'git', '-C', dir, *args)
    assert status.success?, output
    output
  end

  def bundles(*args, ok: true)
    env = { 'TM_BUNDLE_LINKS' => @links, 'TM_APP' => @app, 'GIT_CONFIG_GLOBAL' => '/dev/null' }
    output, status = Open3.capture2e(env, RbConfig.ruby, File.join(@repo, 'bin/bundles'), *args)
    assert_equal ok, status.success?, output
    output
  end

  def test_edit_and_done
    2.times { bundles('edit', '--no-open', 'foo') }
    assert_equal "#{@repo}/#{DIR}/Foo.tmbundle", File.readlink("#{@links}/Foo.tmbundle")
    assert_match(/from the checkout:\n  Foo\n/, bundles)

    bundles('done', 'Foo')
    assert_empty Dir.children(@links)
    assert_path_exists "#{@repo}/#{DIR}/Foo.tmbundle/info.plist"
  end

  def test_bundle_with_tools_from_the_app
    2.times { bundles('edit', '--no-open', 'Tools') }
    assert_equal 'helper', File.read("#{@links}/Tools.tmbundle/Support/bin/helper")
    assert_equal 'script', File.read("#{@links}/Tools.tmbundle/Support/bin/script")
    refute_path_exists "#{@repo}/#{DIR}/Tools.tmbundle/Support/bin/helper"

    bundles('done', '--all')
    assert_empty Dir.children(@links)
    assert_equal 'script', File.read("#{@repo}/#{DIR}/Tools.tmbundle/Support/bin/script")
  end

  def test_keeps_customized_bundle
    write "#{@links}/Foo.tmbundle/info.plist", 'mine'
    assert_match(/your own changes/, bundles('edit', '--no-open', 'Foo', ok: false))
    bundles('done', 'Foo')
    assert_equal 'mine', File.read("#{@links}/Foo.tmbundle/info.plist")
  end

  def test_push_only_commits_the_bundle
    write "#{@repo}/#{DIR}/Foo.tmbundle/Commands/Two ¦ é.tmCommand", plist('Two')
    File.unlink("#{@repo}/#{DIR}/Foo.tmbundle/Commands/One.tmCommand")
    write "#{@repo}/#{DIR}/Tools.tmbundle/info.plist", plist('Changed')
    git @repo, 'add', "#{DIR}/Tools.tmbundle"

    assert_match(/Foo: 1 tests passed.*Pushed to master/m, bundles('push', 'Foo', 'Replace One'))
    assert_equal "Foo: Replace One\n", git(@remote, 'log', '-1', '--format=%s', 'master')
    assert_equal "M  #{DIR}/Tools.tmbundle/info.plist\n", git(@repo, 'status', '--porcelain')
    assert_match(/nothing has changed/, bundles('push', 'Foo', 'Again', ok: false))
  end

  def test_push_stops_when_something_is_wrong
    head = git(@repo, 'rev-parse', 'HEAD')
    write "#{@repo}/#{DIR}/Foo.tmbundle/Commands/One.tmCommand", '<plist><dict>'
    assert_match(/One\.tmCommand.*nothing was committed/m, bundles('push', 'Foo', 'Break it', ok: false))

    write "#{@repo}/#{DIR}/Foo.tmbundle/Commands/One.tmCommand", plist('Fine')
    write "#{@repo}/Applications/TextMate/tests/bundles/test_foo.rb", foo_test('flunk("oops")')
    assert_match(/oops.*nothing was committed/m, bundles('push', 'Foo', 'Fail', ok: false))
    assert_match(/say what you changed/, bundles('push', 'Foo', ok: false))
    assert_equal head, git(@repo, 'rev-parse', 'HEAD')

    bundles('push', '--no-test', 'Foo', 'Anyway')
    refute_equal head, git(@repo, 'rev-parse', 'HEAD')
  end
end
