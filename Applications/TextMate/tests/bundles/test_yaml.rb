require_relative 'helper'
require 'tmpdir'

class TestYAMLBundle < Minitest::Test
  include BundlesTest::RunCommand
  BUNDLE = File.join(BundlesTest::DIR, 'YAML.tmbundle')

  def add_item (line)
    output_of('Add list item', stdin: line, env: { 'TM_CURRENT_LINE' => line })
  end

  def test_add_list_item
    assert_equal "  key:\n  \t- ", add_item('  key:')
    assert_equal "  - one\n  - ", add_item('  - one')
    assert_equal "    text\n  - ", add_item('    text')
    assert_equal "- \\$HOME \\`x\\`\n- ", add_item('- $HOME `x`')
  end

  def test_convert_to_ruby
    out = output_of('Convert to Ruby', stdin: "a: 1\nb: &x\n- é\n- :sym\nc: *x\n---\n- 2026-12-27\n")
    assert_equal "#!/usr/bin/env ruby", out.lines.first.chomp
    assert_match(/documents =\s/, out)
    assert_includes out, '"é"'
    assert_includes out, ':sym'
    assert_includes out, 'Date'
  end

  def test_convert_does_not_create_arbitrary_objects
    _, err, status, = run_command('Convert to Ruby', stdin: "--- !ruby/object:Object {}\n")
    refute_predicate status, :success?
    assert_includes err, 'DisallowedClass'
  end

  def test_sort_keys
    name = 'Sort Keys Alphabetically'
    assert_equal "a: 1\nb:\n  y: 1\n  x: 2\nc: 3\n", output_of(name, stdin: "c: 3\nb:\n  y: 1\n  x: 2\na: 1\n")
    assert_equal "  a: 1\n  b: 2", output_of(name, stdin: "  b: 2\n  a: 1")
  end

  def test_cheat_sheet
    BundleSupportTest.skip_unless_cmark(self)
    out = output_of('Syntax Cheat Sheet')
    assert_includes out, 'Collection indicators'
    assert_includes out, '<pre>'
  end
end
