require_relative 'helper'
require 'tmpdir'

# TextMate may be installed, and running, next to this app. Bundle commands
# must reach the app that started them, never the other one.
class TestOwnApp < Minitest::Test
  IDENTIFIER = 'com.example.ThisApp'

  def setup
    @dir = Dir.mktmpdir
    @bin = File.join(@dir, 'bin')
    Dir.mkdir(@bin)
    # A ‘mate’ in PATH is TextMate’s, TM_MATE is ours
    log_calls_to 'mate'
    log_calls_to 'open'
    log_calls_to 'osascript', 'cat >>"$0.log"; echo'
    @tm_mate = log_calls_to('pmate')
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  def log_calls_to (name, extra = '')
    path = File.join(@bin, name)
    File.write(path, %Q{#!/bin/sh\nfor arg; do printf '%s\\n' "$arg"; done >>"$0.log"\n#{extra}\n})
    File.chmod(0755, path)
    path
  end

  def log (name)
    path = File.join(@bin, "#{name}.log")
    File.exist?(path) ? File.read(path, encoding: 'UTF-8') : ''
  end

  def env (bundle)
    {
      'HOME'              => @dir,
      'TMPDIR'            => @dir,
      'BASH_ENV'          => BundleSupportTest.lib('bash_init.sh'),
      'LC_CTYPE'          => 'en_US.UTF-8',
      'PATH'              => "#{@bin}:/usr/bin:/bin:#{BundleSupportTest::SUPPORT}/bin",
      'RUBYLIB'           => BundleSupportTest.lib(''),
      'TM_APP_IDENTIFIER' => IDENTIFIER,
      'TM_BUNDLED_RUBY'   => RbConfig.ruby,
      'TM_BUNDLE_SUPPORT' => File.join(BundlesTest::DIR, bundle, 'Support'),
      'TM_MATE'           => @tm_mate,
      'TM_SUPPORT_PATH'   => BundleSupportTest::SUPPORT,
    }
  end

  def run_with_env (*command, bundle: 'Bundle Support.tmbundle', stdin: '', env: {})
    Open3.capture3(env(bundle).merge(env), *command, stdin_data: stdin, chdir: @dir, unsetenv_others: true)
  end

  def run_command (bundle, file, **options)
    code   = OSX::PropertyList.load(File.binread(File.join(BundlesTest::DIR, bundle, 'Commands', file)))['command']
    script = File.join(@dir, 'command')
    File.write(script, code)
    File.chmod(0755, script)
    run_with_env(script, bundle: bundle, **options)
  end

  def ruby (code)
    out, err, status = run_with_env(File.join(BundleSupportTest::SUPPORT, 'bin/tmruby'), '-e', code)
    assert status.success?, err
    out
  end

  def test_mate_in_a_command_is_this_app
    _, err, status = run_with_env('/bin/bash', '-c', 'mate "a file"')
    assert status.success?, err
    assert_equal "a file\n", log('pmate')
    assert_empty log('mate')
  end

  # The same for commands in other languages, which get PATH from the bundle’s settings
  def test_path_setting_puts_our_mate_first
    settings = OSX::PropertyList.load(File.binread(File.join(BundleSupportTest::BUNDLE, 'Preferences/Shared Support Path.tmPreferences')))['settings']
    path = settings['shellVariables'].find { |variable| variable['name'] == 'PATH' }['value']
    path = path.gsub('$PATH', "#{@bin}:/usr/bin:/bin").gsub('$TM_SUPPORT_PATH', BundleSupportTest::SUPPORT)
    _, err, status = run_with_env('/usr/bin/env', 'mate', 'a file', env: { 'PATH' => path })
    assert status.success?, err
    assert_equal "a file\n", log('pmate')
    assert_empty log('mate')
  end

  def test_go_to_without_file_uses_our_url_scheme
    ruby %q{require 'textmate'; ENV.delete('TM_FILEPATH'); TextMate.go_to(line: 3, column: 7)}
    assert_equal "pmate://open?line=3&column=7\n", log('open')
  end

  def test_request_color_asks_this_app
    ruby %q{require 'ui'; TextMate::UI.request_color('#336699')}
    assert_includes log('osascript'), %Q{tell application id "#{IDENTIFIER}" to choose color default color}
  end

  def test_apache_open_include
    include_path = File.join(@dir, "it's a $file.conf")
    File.write(include_path, '')
    _, err, = run_command('Apache.tmbundle', 'Open Include.tmCommand', stdin: "Include #{include_path}\n")
    assert_equal "#{include_path}\n", log('pmate'), err
    assert_empty log('open')
  end

  def test_diff_commands_ask_this_app
    [ 'Active File With Arbitrary File….tmCommand', 'Apply Patch.tmCommand' ].each do |file|
      File.delete(File.join(@bin, 'osascript.log')) if File.exist?(File.join(@bin, 'osascript.log'))
      run_command('Diff.tmbundle', file)
      assert_includes log('osascript'), %Q{tell application id "#{IDENTIFIER}"\n}, file
    end
  end

  def test_git_link_to_mate
    out = ruby %q{
      $: << ENV['TM_SUPPORT_PATH'].sub(/Bundle Support.tmbundle.*/, 'Git.tmbundle/Support')
      require 'escape'
      require 'cgi/escape'
      require 'tmvc/tmvc.rb' rescue nil
      Dir[$:.last + '/tmvc/lib/**/*.rb'].sort.each { |f| begin; require f; rescue LoadError, NameError; end }
      include HtmlHelpers
      print CGI.unescapeHTML(link_to_mate('file', '/tmp/a'))
    }
    assert_includes out, %q{exec('"$TM_MATE"', [}
  end
end
