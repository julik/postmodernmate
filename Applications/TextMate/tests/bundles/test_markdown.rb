require_relative 'helper'
require 'tempfile'
require 'tmpdir'
require 'uri'

# Markdown bundle: list editing (Support/lib/markdown.rb), emphasis and
# heading commands, and the preview, run the way TextMate runs commands.
class TestMarkdown < Minitest::Test
  BUNDLE = File.join(BundlesTest::DIR, 'Markdown.tmbundle')
  THEMES = File.join(BundlesTest::DIR, 'Themes.tmbundle', 'Support', 'web-themes')

  # Returns [stdout, stderr, status].
  def run_item (name, stdin, env = {})
    code = OSX::PropertyList.load(File.binread(File.join(BUNDLE, 'Commands', name)))['command']
    env = {
      'TM_SUPPORT_PATH'   => BundleSupportTest::SUPPORT,
      'TM_BUNDLE_SUPPORT' => File.join(BUNDLE, 'Support'),
      'TM_BUNDLED_RUBY'   => RbConfig.ruby,
      'PATH'              => "#{BundleSupportTest::SUPPORT}/bin:#{ENV['PATH']}",
      'LANG'              => 'en_US.UTF-8',
      'TM_TAB_SIZE'       => '4',
    }.merge(env)
    Tempfile.create('tm_command') do |f|
      f.write(code)
      f.close
      File.chmod(0700, f.path)
      Open3.capture3(env, [ f.path, f.path ], stdin_data: stdin)
    end
  end

  def run_command (name, stdin, env = {})
    out, err, status = run_item(name, stdin, env)
    assert status.success?, "#{name} failed (#{status.exitstatus}): #{err}"
    assert_empty err, name
    out
  end

  def caret (line, index, start_line = 1)
    { 'TM_LINE_NUMBER' => line.to_s, 'TM_LINE_INDEX' => index.to_s, 'TM_INPUT_START_LINE' => start_line.to_s }
  end

  LIST = "* one\n* two\n    * sub a\n    * sub b\n* three\n"

  # =========
  # = Lists =
  # =========

  def test_new_item
    assert_equal "* one\n* $0\n* two\n    * sub a\n    * sub b\n* three\n", run_command('Add Numbered List Item.plist', LIST, caret(1, 5))
    assert_equal "* on\n* $0e\n* two\n    * sub a\n    * sub b\n* three\n", run_command('Add Numbered List Item.plist', LIST, caret(1, 4))
    assert_equal "* one\n* two\n    * sub a\n    * $0\n    * sub b\n* three\n", run_command('Add Numbered List Item.plist', LIST, caret(3, 11))
    # numbered, with snippet escaping of the rest of the list
    assert_equal "1. one \\$x\n2. two\n3. $0\n", run_command('Add Numbered List Item.plist', "1. one $x\n2. two\n", caret(2, 7))
    # input that starts further down in the document
    assert_equal "- a\n- $0\n- b\n", run_command('Add Numbered List Item.plist', "- a\n- b\n", caret(10, 3, 10))
  end

  def test_new_subitem
    assert_equal "* one\n    * $0\n* two\n    * sub a\n    * sub b\n* three\n", run_command('Add New Sublist.tmCommand', LIST, caret(1, 5))
    assert_equal "1. one\n\t1. $0\n", run_command('Add New Sublist.tmCommand', "1. one\n", caret(1, 6).merge('TM_SOFT_TABS' => 'NO'))
  end

  def test_change_style
    assert_equal "1. one\n2. two\n    * sub a\n    * sub b\n3. three\n", run_command('Change Style.tmCommand', LIST, caret(1, 0))
    assert_equal "* one\n* two\n    1. sub a\n    2. sub b\n* three\n", run_command('Change Style.tmCommand', LIST, caret(4, 0))
    assert_equal "* a\n* b\n", run_command('Change Style.tmCommand', "1. a\n2. b\n", caret(1, 0))
  end

  def test_reformat
    assert_equal "1. one\n2. two\n3. three\n", run_command('Reformat.tmCommand', "3. one\n1. two\n7. three\n")
    assert_equal "1. one\n   continued\n2. two\n    1. x\n    2. y\n", run_command('Reformat.tmCommand', "1. one\n   continued\n5. two\n    4. x\n    9. y\n")
  end

  def test_select_item
    assert_equal "* one\n*${1: two}\n* three\n", run_command('Select Current Item.tmCommand', "* one\n* two\n* three\n", caret(2, 0))
    assert_equal "*${1: o\\$ne}\n", run_command('Select Current Item.tmCommand', "* o$ne\n", caret(1, 0))
  end

  # ============
  # = Emphasis =
  # ============

  def test_bold
    assert_equal '**$1**', run_command('Bold.tmCommand', '')
    assert_equal '**wo\\$rd**', run_command('Bold.tmCommand', 'wo$rd')
    assert_equal '${1:**sel**}', run_command('Bold.tmCommand', 'sel', 'TM_SELECTED_TEXT' => 'sel')
    assert_equal '${1:bo\\}ld}', run_command('Bold.tmCommand', '**bo}ld**', 'TM_SELECTED_TEXT' => '**bo}ld**')
  end

  def test_italic
    assert_equal '*$1*', run_command('Italic.tmCommand', '')
    assert_equal '*word*', run_command('Italic.tmCommand', 'word')
    assert_equal '${1:x}', run_command('Italic.tmCommand', '*x*', 'TM_SELECTED_TEXT' => '*x*')
    assert_equal '${1:***x***}', run_command('Italic.tmCommand', '**x**', 'TM_SELECTED_TEXT' => '**x**')
    assert_equal '${1:**x**}', run_command('Italic.tmCommand', '***x***', 'TM_SELECTED_TEXT' => '***x***')
  end

  def test_raw
    assert_equal '\\`$1\\`', run_command('Raw.tmCommand', '')
    assert_equal '\\`x\\`', run_command('Raw.tmCommand', 'x')
    assert_equal '${1:x}', run_command('Raw.tmCommand', '`x`', 'TM_SELECTED_TEXT' => '`x`')
    assert_equal '${1:\\`a\\$b\\`}', run_command('Raw.tmCommand', 'a$b', 'TM_SELECTED_TEXT' => 'a$b')
  end

  # ============
  # = Headings =
  # ============

  def test_setext_headings
    assert_equal '=' * 11, run_command('Heading level 1 [setext] (=).plist', "Héllo wörld \n\n", 'TM_LINE_NUMBER' => '2')
    assert_equal '-' * 2, run_command('Heading level 2 [setext] (-).plist', "a\n日本\n\n", 'TM_LINE_NUMBER' => '3')

    out, _, status = run_item('Heading level 2 [setext] (-).plist', "- item\n\n", 'TM_LINE_NUMBER' => '2')
    assert_equal 204, status.exitstatus # insert as snippet
    assert_equal "-\t", out
  end

  def test_heading_level
    inc = ->(line) { run_command('Increase Heading Level.tmCommand', line, 'TM_CURRENT_LINE' => line) }
    dec = ->(line) { run_command('Decrease Heading Level.tmCommand', line, 'TM_CURRENT_LINE' => line) }
    assert_equal '## Héllo wörld', inc.('# Héllo wörld')
    assert_equal '### Title ###', inc.('##   Title  #')
    assert_equal '## no space', inc.('#no space')
    assert_equal '###### Five', inc.('##### Five')
    assert_equal '###### Six', inc.('###### Six') # already the deepest level
    assert_equal 'plain text', inc.('plain text')

    assert_equal '# Héllo wörld', dec.('## Héllo wörld')
    assert_equal '## Title ##', dec.('###   Title  #')
    assert_equal '##### Six', dec.('###### Six')
    assert_equal '# Top', dec.('# Top') # already the top level
    assert_equal 'plain text', dec.('plain text')
  end

  def test_add_and_remove_numbers
    doc = "# A\n## B\n## 1.2. C\n### D\n# E\ntext # not a heading\n"
    numbered = "# 1. A\n## 1.1. B\n## 1.2. C\n### 1.2.1. D\n# 2. E\ntext # not a heading\n"
    assert_equal numbered, run_command('Add Numbers.plist', doc)
    assert_equal "# A\n## B\n## C\n### D\n# E\ntext # not a heading\n", run_command('Remove Numbers.plist', numbered)
  end

  # ===================
  # = Reference links =
  # ===================

  def test_auto_complete_reference_links
    _, err, status = run_item('Auto Complete Reference Links.tmCommand', "no links here\n", 'TM_CURRENT_WORD' => 'x')
    assert_equal 206, status.exitstatus
    assert_equal 'No links found.', err

    Dir.mktmpdir do |dir|
      log = File.join(dir, 'dialog')
      dialog = File.join(dir, 'fake_dialog')
      File.write(dialog, "#!/bin/sh\necho \"$@\" >> '#{log}'\ncat >> '#{log}'\n")
      File.chmod(0755, dialog)
      run_command('Auto Complete Reference Links.tmCommand', "text [x][]\n\n[first]: http://a\n   [Sécond one]: http://b\n    [code]: no\n", 'TM_CURRENT_WORD' => 'fi', 'DIALOG' => dialog)
      # The popup runs in a forked process after the command returns
      50.times { break if File.exist?(log) && File.read(log).include?('</plist>'); sleep 0.1 }
      sent = File.read(log)
      assert_includes sent, 'popup --returnChoice --alreadyTyped fi'
      assert_includes sent, '<string>first</string>'
      assert_includes sent, '<string>Sécond one</string>'
      refute_includes sent, '<string>code</string>'
    end
  end

  # ====================
  # = HTML to Markdown =
  # ====================

  def test_insert_html_file_as_markdown
    skip 'python3 not available' unless system('python3', '-c', 'import sys; sys.exit(sys.version_info < (3, 9))', out: File::NULL, err: File::NULL)
    item = OSX::PropertyList.load(File.binread(File.join(BUNDLE, 'DragCommands', 'Insert HTML file as Markdown.plist')))
    Dir.mktmpdir do |dir|
      html = File.join(dir, 'page.html')
      File.binwrite(html, <<~HTML.b + "<p>caf\xE9</p>".b)
        <html><head><title>T</title></head><body>
        <h1>Title</h1>
        <p>Some <b>bold</b> &amp; <a href="http://example.com/">a link</a> ü — $HOME `tick` back\\slash</p>
        <ul><li>one</li><li>two</li></ul>
        </body></html>
      HTML
      env = { 'TM_BUNDLE_SUPPORT' => File.join(BUNDLE, 'Support'), 'TM_DROPPED_FILE' => html, 'PYTHONPATH' => nil }
      out, err, status = Open3.capture3(env, 'bash', '-c', item['command'])
      assert status.success?, err
      out.force_encoding('UTF-8')
      assert_includes out, "# Title\n"
      # escaped for insertion as a snippet
      assert_includes out, 'Some **bold** & [a link](http://example.com/) ü — \\$HOME \\`tick\\` back\\\\slash'
      assert_match(/^\s*\* one$/, out)
      assert_match(/^\s*\* two$/, out)
      assert_includes out, "caf�" # not UTF-8: replaced, not an error
    end
  end

  # ===========
  # = Preview =
  # ===========

  # ======================
  # = Convert to HTML etc. =
  # ======================

  def test_convert_document_to_html
    BundleSupportTest.skip_unless_cmark(self)
    doc = "# Grüße, *Welt* & \"co\"\n\nIt's -- done.\n\n## A/B_c-d\n\n| a |\n|---|\n| b |\n"
    out = run_command('Convert Document to HTML.plist', doc)
    assert_equal <<~HTML, out
      <h1 id="gre_welt_co">Grüße, <em>Welt</em> &amp; “co”</h1>
      <p>It’s – done.</p>
      <h2 id="a_b_c_d">A/B_c-d</h2>
      <table>
      <thead>
      <tr>
      <th>a</th>
      </tr>
      </thead>
      <tbody>
      <tr>
      <td>b</td>
      </tr>
      </tbody>
      </table>
    HTML

    # another processor, and a SmartyPants-like filter after it
    Dir.mktmpdir do |dir|
      fake = File.join(dir, 'fake_markdown')
      File.write(fake, "#!/bin/sh\nsed -e 's|# \\(.*\\)|<h1>\\1 y</h1>|'\n")
      File.chmod(0755, fake)
      out = run_command('Convert Document to HTML.plist', "# x\n", 'TM_MARKDOWN' => fake, 'TM_SMARTYPANTS' => 'tr x X')
      assert_equal %Q{<h1 id="x_y">X y</h1>\n}, out
    end
  end

  def test_syntax_cheat_sheet
    BundleSupportTest.skip_unless_cmark(self)
    code = OSX::PropertyList.load(File.binread(File.join(BUNDLE, 'Commands', 'Syntax Cheat Sheet.tmCommand')))['command']
    env = { 'TM_SUPPORT_PATH' => BundleSupportTest::SUPPORT, 'TM_BUNDLE_SUPPORT' => File.join(BUNDLE, 'Support'), 'TM_BUNDLED_RUBY' => RbConfig.ruby, 'TM_THEME_PATH' => THEMES }
    out, err, status = Open3.capture3(env, '/bin/bash', '-c', %Q{. "$TM_SUPPORT_PATH/lib/bash_init.sh"\n#{code}})
    assert status.success?, err
    assert_empty err
    assert_includes out, '<title>Markdown Cheat Sheet</title>'
    assert_includes out, '<h2>Phrase Emphasis</h2>'
    assert_includes out, '</html>'
  end

  def test_image_tag_drag
    item = OSX::PropertyList.load(File.binread(File.join(BUNDLE, 'DragCommands', 'Image Tag.plist')))
    env = { 'TM_SUPPORT_PATH' => BundleSupportTest::SUPPORT, 'TM_BUNDLED_RUBY' => RbConfig.ruby, 'TM_DROPPED_FILE' => '/site/img/été_photo-of my cat.2.png', 'TM_DROPPED_FILE_STRIP_ROOT' => '/site/' }
    out, err, status = Open3.capture3(env, 'bash', '-c', item['command'])
    assert status.success?, err
    assert_empty err
    assert_equal '![${1:Été Photo Of My Cat.2}](img/été_photo-of%20my%20cat.2.png)', out.force_encoding('UTF-8')
  end

  def preview (doc, env = {})
    run_command('Markdown preview.plist', doc, { 'TM_LINE_NUMBER' => '1' }.merge(env))
  end

  def test_preview_alerts
    BundleSupportTest.skip_unless_cmark(self)
    out = preview("> [!NOTE]\n> Some *text*\n\n> [!warning]\n>\n> - a\n\n> [!OTHER]\n> x\n\n```\n> [!TIP]\n```\n")
    assert_includes out, %Q{<blockquote class="alert alert-note">\n<p class="alert-title">Note</p>\n<p>Some <em>text</em></p>\n</blockquote>}
    assert_includes out, %Q{<blockquote class="alert alert-warning">\n<p class="alert-title">Warning</p>\n<ul>}
    assert_includes out, "<p>[!OTHER]\nx</p>"
    assert_includes out, '&gt; [!TIP]'

    # The element to scroll to can be the alert’s title
    out = preview("text\n\n> [!TIP]\n> x\n\nmore\n", 'TM_LINE_NUMBER' => '10')
    assert_includes out, '<p id="scroll_to_here" class="alert-title">Tip</p>'
  end

  def test_preview_scripts
    BundleSupportTest.skip_unless_cmark(self)
    scripts = ->(out) { out.scan(/<script src="([^"]+)"/).flatten.map { |url| File.basename(url) } }
    assert_equal %w[ preview.js ], scripts.(preview("# x\n\n```\ncode\n```\n"))
    assert_equal %w[ highlight.min.js preview.js ], scripts.(preview("```ruby\nputs\n```\n"))
    assert_equal %w[ pele.global.js preview.js ], scripts.(preview("```mermaid\ngraph TD; A-->B\n```\n"))

    # Nothing comes from the network, and every file is there
    out = preview("```mermaid\ngraph TD; A-->B\n```\n~~~sh\nls\n~~~\n")
    urls = out.scan(/<(?:script src|link rel="stylesheet" href)="([^"]+)"/).flatten
    assert_equal 4, urls.size
    urls.each { |url| assert_path_exists URI::RFC2396_PARSER.unescape(url.delete_prefix('file://')) }
  end

  def test_preview_escapes
    BundleSupportTest.skip_unless_cmark(self)
    Dir.mktmpdir do |dir|
      path = File.join(dir, "it's <b> #1?.md")
      File.write(path, '')
      out = preview("```js\n</code></pre><script>x</script>\n```\n", 'TM_FILEPATH' => path)
      assert_includes out, "/it&#39;s%20%3Cb%3E%20%231%3F.md'>"
      assert_includes out, '&lt;/code&gt;&lt;/pre&gt;&lt;script&gt;x&lt;/script&gt;'
    end
  end

  # Rendered by cmark-gfm (Bundle Support’s bin/markdown_to_html), or $TM_MARKDOWN.
  def test_preview
    BundleSupportTest.skip_unless_cmark(self)
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'my notes.md')
      doc = "# Title\n\nSome *text* ü\n\n" + (1..10).map { |i| "Paragraph #{i}\n\n" }.join + "- a\n- b\n\n| x |\n|---|\n| ~~y~~ |\n\n```sh\necho \"hi\"\n```\n"
      File.write(path, doc)
      env = { 'TM_FILEPATH' => path, 'TM_FILENAME' => 'my notes.md', 'TM_LINE_NUMBER' => '20', 'TM_THEME_PATH' => THEMES }
      out = run_command('Markdown preview.plist', doc, env)
      assert_includes out, '<title>Markdown Preview</title>'
      assert_includes out, "<base href='file://#{dir}/my%20notes.md'>"
      assert_includes out, '<h1>Title</h1>'
      assert_includes out, '<p>Some <em>text</em> ü</p>'
      assert_includes out, '<td><del>y</del></td>'
      assert_includes out, %Q{<pre><code class="language-sh">echo &quot;hi&quot;\n</code></pre>}
      # Paragraph 5 is on line 13, 7 lines above the caret: scrolled to the top of the window.
      assert_includes out, '<p id="scroll_to_here">Paragraph 5</p>'
      assert_equal 1, out.scan('scroll_to_here').size - 1
      refute_includes out, 'data-sourcepos'
      assert_includes out, '<script>window.location.hash = "scroll_to_here";</script>'

      # Near the top of the document: no anchor.
      out = run_command('Markdown preview.plist', doc, env.merge('TM_LINE_NUMBER' => '3'))
      assert_includes out, '<p>Paragraph 1</p>'
      assert_equal 1, out.scan('scroll_to_here').size
      refute_includes out, 'data-sourcepos'

      out = run_command('Markdown preview.plist', doc, env.merge('TM_REFRESH' => '1', 'TM_MARKDOWN' => 'tr a-z A-Z'))
      assert_includes out, 'PARAGRAPH 6'
      refute_includes out, 'window.location.hash'

      # Another processor’s HTML: the anchor is guessed from line numbers.
      fake = File.join(dir, 'fake_markdown')
      File.write(fake, "#!/bin/sh\nawk 'NF { print \"<p>\" $0 \"</p>\\n\" }'\n")
      File.chmod(0755, fake)
      out = run_command('Markdown preview.plist', doc, env.merge('TM_MARKDOWN' => fake))
      assert_includes out, '<p id="scroll_to_here" >Paragraph 5</p>'
    end
  end

  # ===========
  # = Grammar =
  # ===========

  # Returns the scopes at the first occurrence of each text, as parsed by the app’s parser (gtm).
  def scopes (doc, *texts)
    config = %w[ release debug ].map { |name| File.expand_path("~/build/textmate/#{name}") }
    gtm = [ ENV['TM_BUILD_DIR'], *config ].compact.map { |dir| File.join(dir, 'Applications/gtm/gtm') }.find { |path| File.executable?(path) }
    skip 'gtm is not built (run ‘ninja gtm’)' unless gtm

    grammars = Dir.glob(File.join(BundlesTest::DIR, '*.tmbundle/Syntaxes/*.{plist,tmLanguage}'))
    out, err, status = Open3.capture3(gtm, '-g', 'text.html.markdown', *grammars, stdin_data: doc)
    assert status.success?, err

    stack, plain, at = [], +'', []
    out.force_encoding('UTF-8').scan(/<(\/)?([^>]+)>|([^<]+)/) do |close, scope, text|
      if text
        text = text.gsub('&lt;', '<').gsub('&gt;', '>').gsub('&amp;', '&')
        plain << text
        text.each_char { at << stack.join(' ') }
      else
        close ? stack.pop : stack.push(scope)
      end
    end
    assert_equal doc, plain.delete_suffix("\n")
    res = texts.map { |text| at.fetch(plain.index(text)) }
    res.size == 1 ? res.first : res
  end

  def test_grammar_fenced_code
    doc = "Text\n```ruby\n# comment\nclass Foo; end\n```\n# After\n"
    comment, name, after = scopes(doc, 'comment', 'Foo', 'After')
    assert_match(/\Amarkup\.raw\.block\.fenced\.markdown source\.ruby\.embedded\.markdown comment\./, comment)
    assert_match(/entity\.name\.type\.class\.ruby\z/, name)
    assert_equal 'markup.heading.1.markdown entity.name.section.markdown', after

    # No language, or one we can’t highlight: one color
    [ "```\n# x\n```\nafter\n", "```c\n# x\n```\nafter\n", "~~~ whatever {a=b}\n# x\n~~~\nafter\n", "````ruby\n```\n# x\n````\nafter\n" ].each do |other|
      assert_equal [ 'markup.raw.block.fenced.markdown', 'meta.paragraph.markdown' ], scopes(other, '# x', 'after'), other
    end

    assert_equal 'meta.paragraph.markdown', scopes("```sh\n```\nafter\n", 'after') # empty
    assert_match(/\Amarkup\.quote.*comment\.line/, scopes("> ```sh\n> ls # x\n> ```\n", '# x'))
    assert_match(/\Ameta\.paragraph\.markdown markup\.raw\.inline/, scopes("```not a fence``` x\n", 'not'))
  end

  # Needs applyWhileToContent in the app’s parser
  def test_grammar_unclosed_code
    [ "```js\nfoo({ a: \"x\n```\n", "```ruby\nx = <<~A\n  \#{y\n```\n", "> ```sh\n> echo \"\n> ```\n", "~~~css\nxyz\n~~~\n" ].each do |code|
      assert_equal 'markup.heading.1.markdown entity.name.section.markdown', scopes("#{code}# After\n", 'After'), code
    end
  end

  def test_grammar_fenced_code_languages
    grammar = OSX::PropertyList.load(File.binread(File.join(BUNDLE, 'Syntaxes/Markdown.tmLanguage')))
    rules = grammar['repository']['block']['repository']['raw_fenced']['patterns']
    shipped = Dir.glob(File.join(BundlesTest::DIR, '*.tmbundle/Syntaxes/*.{plist,tmLanguage}')).to_h { |path| [ OSX::PropertyList.load(File.binread(path))['scopeName'], File.binread(path) ] }
    languages = rules.filter_map { |rule| [ rule['begin'][/\(\?i:([^)]+)\)/, 1], rule['patterns'][0]['patterns'][0]['include'] ] if rule['patterns'] }
    assert_operator languages.size, :>, 10
    languages.each do |names, scope|
      assert shipped.key?(scope), scope
      refute_includes shipped[scope], '$base', "#{scope} would include Markdown"
    end

    languages.each do |names, scope|
      name = names.split('|').last
      assert_operator scopes("```#{name}\nxyz\n```\n", 'xyz'), :start_with?, "markup.raw.block.fenced.markdown #{scope}.embedded.markdown"
    end
  end

  def test_grammar_table
    doc = "| Name | a\\|b |\n|:-----|---:|\n| `x` | **y** |\n\nafter\n"
    pipe, name, escaped, delimiter, code, bold, after = scopes(doc, '|', 'Name', '\\|', ':--', 'x', 'y', 'after')
    assert_equal 'markup.other.table.markdown punctuation.definition.table.markdown', pipe
    assert_equal 'markup.other.table.markdown', name
    assert_equal 'markup.other.table.markdown constant.character.escape.markdown', escaped
    assert_equal pipe, delimiter
    assert_includes code, 'markup.raw.inline'
    assert_includes bold, 'markup.bold'
    assert_equal 'meta.paragraph.markdown', after
    assert_includes scopes("a | b\n--- | ---\n1 | 2\n", '---'), 'punctuation.definition.table'
  end

  def test_grammar_lists
    box, done, text, paren = scopes("- [ ] todo\n- [x] done\n\n1) one\n", '[ ]', '[x]', 'todo', '1)')
    assert_equal 'markup.list.unnumbered.markdown constant.language.task.markdown', box
    assert_equal box, done
    assert_equal 'markup.list.unnumbered.markdown meta.paragraph.markdown', text
    assert_equal 'markup.list.numbered.markdown punctuation.definition.list.markdown', paren
    refute_includes scopes("- [x](http://a.b)\n", '[x'), 'task'
  end

  def test_grammar_inline
    struck, one, plain, home = scopes("~~two~~ ~one~ plain ~/bin ~/lib\n", 'two', 'one', 'plain', 'bin')
    assert_equal 'meta.paragraph.markdown markup.strikethrough.markdown', struck
    assert_equal struck, one
    assert_equal 'meta.paragraph.markdown', plain
    assert_equal plain, home

    assert_equal [ 'meta.paragraph.markdown' ] * 2, scopes("snake_case_name and a__b__c\n", 'case', 'b__')
    %w[ _x_ *x* a*x*b _x_y_ ].each { |text| assert_includes scopes("#{text}\n", 'x'), 'markup.italic', text }
    %w[ __x__ **x** a**x**b ].each { |text| assert_includes scopes("#{text}\n", 'x'), 'markup.bold', text }
    assert_equal 'meta.paragraph.markdown', scopes("#hashtag\n", 'hashtag')
  end

  def test_grammar_footnotes_and_alerts
    ref, note, more, after = scopes("text[^a]\n\n[^a]: The *note*\n\n    more\n\nafter\n", 'a]', 'note', 'more', 'after')
    assert_equal 'meta.paragraph.markdown meta.footnote.reference.markdown constant.other.reference.footnote.markdown', ref
    assert_match(/\Ameta\.footnote\.definition\.markdown .*markup\.italic/, note)
    assert_match(/\Ameta\.footnote\.definition\.markdown/, more)
    assert_equal 'meta.paragraph.markdown', after

    alert, body = scopes("> [!NOTE]\n> body\n", '[!NOTE]', 'body')
    assert_equal 'markup.quote.markdown keyword.other.alert.markdown', alert
    assert_equal 'markup.quote.markdown meta.paragraph.markdown', body
    refute_includes scopes("[!NOTE]\n", 'NOTE'), 'alert'
  end

  # Everything is shown in the font chosen in the app
  def test_no_bundle_sets_a_font
    items = Dir.glob(File.join(BundlesTest::DIR, '*.tmbundle/Preferences/*')).select { |path| File.read(path, encoding: 'UTF-8').match?(/<key>font(?:Name|Size)</) }
    assert_empty items
  end
end
