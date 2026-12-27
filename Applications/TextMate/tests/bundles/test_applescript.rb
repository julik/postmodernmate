require_relative 'helper'
require 'tmpdir'

class TestAppleScriptBundle < Minitest::Test
  include BundlesTest::RunCommand
  BUNDLE = File.join(BundlesTest::DIR, 'AppleScript.tmbundle')

  def run_script (command, source)
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'été.applescript')
      File.write(path, source)
      out, err, = run_command(command, stdin: source, env: { 'TM_FILEPATH' => path, 'TM_FILENAME' => 'été.applescript', 'TM_DISPLAYNAME' => 'été.applescript' })
      refute_match(/\.rb:\d+/, err)
      out
    end
  end

  def test_run
    out = run_script('Run', "return \"é\" & (6 * 7)\n")
    assert_includes out, 'é'
    assert_includes out, '42'
    assert_includes out, 'exited with code #0'
  end

  # The position is in characters, not bytes
  def test_run_reports_error
    out = run_script('Run', "set a to \"ééé\"\nset b to nope\n")
    assert_match(/<strong>Execution Error<\/strong>/, out)
    assert_includes out, 'line=2&amp;column=10'
    assert_match(/<pre>set b to nope\n {9}↑<\/pre>/, out)
  end

  def test_compile
    assert_includes run_script('Compile', "return 1\n"), 'exited with code #0'
  end

  def test_compile_reports_error
    out = run_script('Compile', "set a to 1\ntell\n")
    assert_match(/line=2/, out)
    assert_includes out, 'Error -27'
  end

  def test_copy_url_encoded_script
    out, err, _, log = run_command('Copy URL Encoded Script', stdin: %Q{display dialog "é & +"\n}, stubs: { 'pbcopy' => 'cat > "$STUB_LOG"' })
    assert_empty err
    assert_includes out, 'copied'
    assert_equal 'applescript://com.apple.scripteditor?action=new&script=display%20dialog%20%22%C3%A9%20%26%20%2B%22%0A', log
  end

  def test_end_block
    assert_equal "end tell\n", output_of('End Block', env: { 'TM_SCOPE' => 'source.applescript meta.block.tell.applescript' })
    assert_equal "end\n", output_of('End Block', env: { 'TM_SCOPE' => 'source.applescript meta.function.positional.applescript' })
  end

  def test_toggle_osascript
    name = 'Toggle AppleScript:osascript'
    shell = output_of(name, stdin: "tell app \"Finder\"\n\tbeep\nend tell\nsay \"it's\"\n")
    assert_equal %q{osascript -e 'tell app "Finder"' -e 'beep' -e 'end tell' -e 'say "it'\''s"'}, shell

    out, _, status, = run_command(name, stdin: shell, stubs: { 'osascript' => 'true' })
    assert_equal 204, status.exitstatus
    assert_equal "${0:tell app \"Finder\"\nbeep\nend tell\nsay \"it's\"}", out
  end

  def test_toggle_unicode
    name = 'Toggle string:Unicode text'
    data = output_of(name, stdin: '"é😀"')
    assert_equal '«data utf8C3A9F09F9880» as Unicode text', data
    assert_equal '"é😀"', output_of(name, stdin: data)
    assert_equal '"é😀"', output_of(name, stdin: '«data utxt00E9D83DDE00»')
    assert_equal 'other', output_of(name, stdin: 'other')
  end

  # What the user wrote is an argument, never part of the script
  def test_script_editor_commands
    [ [ 'Compile in Script Editor', %Q{say "hi \\\\ é"} ], [ 'Documentation for Application', '"Finder"' ] ].each do |name, input|
      _, err, status, log = run_command(name, stdin: input, stubs: { 'osascript' => 'printf "%s\n" "$2" > "$STUB_LOG"; cat >> "$STUB_LOG"' })
      assert_empty err
      assert_predicate status, :success?
      arg, script = log.split("\n", 2)
      assert_equal name.start_with?('Doc') ? 'Finder' : input, arg
      assert_includes script, 'on run argv'
      Dir.mktmpdir do |dir|
        _, err, status = Open3.capture3('/usr/bin/osacompile', '-o', File.join(dir, 'a.scpt'), '-', stdin_data: script)
        assert_predicate status, :success?, err
      end
    end
  end

  def test_templates
    Dir.glob(File.join(BUNDLE, 'Templates', '*')).each do |dir|
      Dir.mktmpdir do |tmp|
        code = OSX::PropertyList.load(File.binread(File.join(dir, 'info.plist')))['command']
        file = File.join(tmp, 'new.applescript')
        env  = { 'TM_NEW_FILE' => file, 'TM_FULLNAME' => 'Zoë', 'TM_BUNDLED_RUBY' => RbConfig.ruby }
        _, err, status = Open3.capture3(ENV.to_h.merge(env), '/bin/bash', '-c', code, chdir: dir)
        assert_empty err
        assert_predicate status, :success?
        refute_empty File.read(file)
        refute_match(/\$\{TM_/, File.read(file))
      end
    end
  end
end
