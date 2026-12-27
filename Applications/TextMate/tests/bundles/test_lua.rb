require_relative 'helper'
require 'tmpdir'

class TestLuaBundle < Minitest::Test
  include BundlesTest::RunCommand
  BUNDLE = File.join(BundlesTest::DIR, 'Lua.tmbundle')

  # Lua itself is not needed: the stubs answer like Lua 5.4
  def test_check_syntax
    assert_equal "Syntax OK\n", output_of('Check Syntax', stdin: "print(1)\n", stubs: { 'luac' => 'cat > /dev/null' })

    error = 'luac: stdin:3: syntax error near <eof>'
    out, _, _, log = run_command('Check Syntax', stdin: "x\n", stubs: { 'luac' => "cat >/dev/null; echo '#{error}' >&2; exit 1", 'open' => 'echo "$@" >> "$STUB_LOG"' })
    assert_includes out, error
    assert_match(/line=3\b/, log)
  end

  def test_run
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'a b.lua')
      File.write(path, "print('hi')\n")
      lua = File.join(dir, 'my lua')
      File.write(lua, "#!/bin/bash\nif [[ $1 == -v ]]; then echo 'Lua 5.4.6  Copyright'; else echo \"ran ${1##*/}\"; fi\n", perm: 0755)
      out, err, = run_command('Run Script', env: { 'TM_LUA' => lua, 'TM_FILEPATH' => path, 'TM_DISPLAYNAME' => 'a b.lua' })
      refute_match(/\.rb:\d+/, err)
      assert_includes out, 'Lua 5.4'
      assert_includes out, 'ran'
      assert_includes out, 'exited with code #0'
    end
  end

  def test_run_in_terminal
    Dir.mktmpdir do |dir|
      path = File.join(dir, "it's.lua")
      name = 'Run Script (Terminal)'
      stub = { 'osascript' => 'cat >/dev/null; printf "%s" "$2" > "$STUB_LOG"', 'ps' => 'true' }

      _, err, _, log = run_command(name, stdin: "print(1)\n", env: { 'TM_FILEPATH' => path, 'TM_DIRECTORY' => dir, 'TM_LUA' => '/usr/bin/true' }, stubs: stub)
      assert_empty err
      assert_equal "print(1)\n", File.read(path)
      assert_equal "clear; cd '#{dir}'; '/usr/bin/true' '#{path.gsub("'") { "'\\''" }}'", log

      _, err, _, log = run_command(name, stdin: "print(1)\n", stubs: stub)
      assert_empty err
      assert_match(/; 'lua' '(.*luaInTerm.*)'; rm -f '\1'\z/, log)
    end
  end
end
