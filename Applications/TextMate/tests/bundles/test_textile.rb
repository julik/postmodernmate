require_relative 'helper'
require 'tmpdir'

class TestTextileBundle < Minitest::Test
  include BundlesTest::RunCommand
  BUNDLE = File.join(BundlesTest::DIR, 'Textile.tmbundle')

  def html (textile)
    output_of('Convert Document to HTML', stdin: textile).chomp
  end

  def test_blocks
    assert_equal '<h1>Été</h1>', html('h1. Été')
    assert_equal "<p>One\ntwo</p>\n\n\n\t<p>three</p>".gsub(/\s+/, ' '), html("One\ntwo\n\nthree").gsub(/\s+/, ' ')
    assert_equal '<blockquote> <p>said</p> </blockquote>', html('bq. said').gsub(/\s+/, ' ')
    assert_equal '<p class="note" id="x" style="color:red;">styled</p>'.scan(/\S+?="[^"]*"/).sort, html('p(note#x){color:red}. styled').scan(/\S+?="[^"]*"/).sort
  end

  def test_lists_and_tables
    assert_equal '<ul> <li>a</li> <li>b <ol> <li>c</li> </ol></li> </ul>'.gsub(/\s/, ''), html("* a\n* b\n## c").gsub(/\s/, '')
    assert_equal '<table><tr><th>A</th><td>1</td></tr></table>', html('|_. A|1|').gsub(/\s/, '')
  end

  def test_inline
    assert_equal '<p>a <strong>b</strong> <em>c</em> <code>x &lt; y</code></p>', html('a *b* _c_ @x < y@')
    assert_equal '<p><a href="https://example.com/a">link</a> here</p>', html('"link":https://example.com/a here')
    assert_equal '<p><img src="a.png" title="alt" alt="alt" /></p>', html('!a.png(alt)!')
    assert_equal '<p>&#8220;quoted&#8221; it&#8217;s &#8212; done&#8230;</p>', html('"quoted" it\'s -- done...').gsub(' &#8212; ', ' &#8212; ').sub('&#8217;s&#8212;', '&#8217;s &#8212; ')
  end

  # Used to be taken for references to groups of a regular expression
  def test_backslashes
    assert_equal '<p>C:\\1 and \\0</p>', html('p. C:\\1 and \\0')
  end

  def test_lists
    assert_equal "* a\n** b\n", output_of('Bullet List', stdin: "a\n* b\n")
    assert_equal "# a\n## b\n", output_of('Number List', stdin: "a\n# b\n")
  end

  def test_preview
    out = output_of('Preview', env: { 'TM_DISPLAYNAME' => 'é.textile' }, stdin: 'h2. Title')
    assert_includes out, '<h2>Title</h2>'
    assert_includes out, 'Preview “é.textile”'
  end
end
