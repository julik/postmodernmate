require_relative 'helper'
require 'tempfile'

# Moved from the end of Support/shared/lib/codecompletion.rb, where upstream
# ran them on Ruby 1.8. The expected values are upstream’s.
STDIN.reopen(File::NULL) # TextmateCodeCompletion.go! reads the selection from it
ENV['TM_TAB_SIZE']     = '2' # what the columns in test_tabs assume
ENV['TM_BUNDLE_PATH']  = BundleSupportTest::BUNDLE
ENV['DIALOG']          = '/usr/bin/false'
ENV['TM_CURRENT_LINE'] = ''

LIBRARY = BundleSupportTest.lib('codecompletion.rb')
README  = BundleSupportTest.lib('README.txt')
require LIBRARY

# The tests always pick the first menu item.
class << TextMate::UI
  remove_method :menu
  def menu (_) = 0
end

# go! prints the snippet, return it instead.
class << TextmateCodeCompletion
  def print (text) = text
end

module CompletionEnvironment
  def setup
    ENV.delete_if { |name, _| name.start_with?('TM_COMPLETION') }
    super
  end

  def set_tm_vars (env)
    %w[ TM_COLUMN_NUMBER TM_CURRENT_LINE TM_INPUT_START_COLUMN TM_SELECTED_TEXT ].each { |name| ENV[name] = env[name] }
  end
end

class TestCodeCompletion < Minitest::Test
  include CompletionEnvironment

  def test_blank
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "test$0", TextmateCodeCompletion.new(['test']).to_snippet
  end
  def test_basic
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "basic$0", TextmateCodeCompletion.new(['basic'], %{basic}).to_snippet
  end

  def test_a
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "a", "TM_COLUMN_NUMBER" => "2", "TM_INPUT_START_COLUMN" => "1"})
    tcc = TextmateCodeCompletion.new(['aaa'], %{a})
    assert_equal "aaa$0", tcc.to_snippet  , $debug_codecompletion.inspect
    assert_equal 0, tcc.index             , $debug_codecompletion.inspect
    assert_equal 'aaa', tcc.choice        , $debug_codecompletion.inspect
  end

  def test_choices
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\t", "TM_COLUMN_NUMBER" => "3", "TM_BUNDLE_PATH" => "#{ENV['TM_BUNDLE_PATH']}../CSS.tmbundle", "TM_INPUT_START_COLUMN" => "1"})

    TextmateCodeCompletion.new([' ','  ','real1','   ','real2','    '],  "\t").to_snippet
    assert_equal '--', $debug_codecompletion['choices'][1], $debug_codecompletion.inspect
    assert_equal 3, $debug_codecompletion['choices'].length, $debug_codecompletion.inspect

    assert_equal "\t${0:}", TextmateCodeCompletion.new('',    "\t").to_snippet, $debug_codecompletion.inspect
    assert_equal "\t${0:}", TextmateCodeCompletion.new(nil,   "\t").to_snippet, $debug_codecompletion.inspect
    assert_equal "\t${0:}", TextmateCodeCompletion.new([nil], "\t").to_snippet, $debug_codecompletion.inspect
    assert_equal "\t${0:}", TextmateCodeCompletion.new([''],  "\t").to_snippet, $debug_codecompletion.inspect
  end

  def test_in_snippet
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => %{${1:snippet}}, "TM_COLUMN_NUMBER" => "12", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal '\${1:snippet${0:}}', TextmateCodeCompletion.new(['nomatch'], %{${1:snippet}}).to_snippet
  end
  def test_in_snippet_match
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => %{${1:snippet}}, "TM_COLUMN_NUMBER" => "12", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal '\${1:snippet$0}', TextmateCodeCompletion.new(['snippet'], %{${1:snippet}}).to_snippet
  end

  def test_choice_partial_selection
    set_tm_vars({"TM_SELECTED_TEXT" => "selection", "TM_CURRENT_LINE" => "choice_partialselection", "TM_COLUMN_NUMBER" => "24", "TM_INPUT_START_COLUMN" => "15"})
    assert_equal "choice_partial${0:selection}", TextmateCodeCompletion.new(['test'], %{selection}).to_snippet, $debug_codecompletion.inspect
  end
  def test_choice_partial_selection_match
    set_tm_vars({"TM_SELECTED_TEXT" => "selection", "TM_CURRENT_LINE" => "choice_partialselection", "TM_COLUMN_NUMBER" => "24", "TM_INPUT_START_COLUMN" => "15"})
    assert_equal "_match$0", TextmateCodeCompletion.new(['choice_partial_match'], %{selection}).to_snippet, $debug_codecompletion.inspect
  end

  def test_selection_no_line
    set_tm_vars({"TM_SELECTED_TEXT" => "basic_selection", "TM_CURRENT_LINE" => "basic_selection", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "test_selection$0", TextmateCodeCompletion.new(['test_selection'], %{basic_selection}).to_snippet, $debug_codecompletion.inspect
  end

  def test_snippetize
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "String", "TM_COLUMN_NUMBER" => "7", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "String.method(${1:})$0", TextmateCodeCompletion.new(['String.method()'], %{String}).to_snippet, $debug_codecompletion.inspect
  end

  def test_snippetize_methods
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "String", "TM_COLUMN_NUMBER" => "7", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{String.method(${1:"${2:one}"},${3:two})(${4:})$0}, TextmateCodeCompletion.new(['String.method("one",two)()'], %{String}).to_snippet, $debug_codecompletion.inspect
  end
  def test_snippetize_methods_with_stuff
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "change_column", "TM_COLUMN_NUMBER" => "14", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal 'change_column(${1:table_name},${2: column_name},${3: type},${4: options = {\}})$0', TextmateCodeCompletion.new([%{change_column(table_name, column_name, type, options = {})}],'').to_snippet, $debug_codecompletion.inspect
  end
  def test_snippetize_bracket_escaping
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "{before} {inside} {after}", "TM_COLUMN_NUMBER" => "14","TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{{before} {ins${0:}ide} {after}}, TextmateCodeCompletion.new(['test'], %{{before} {inside} {after}}).to_snippet, $debug_codecompletion.inspect
  end
  def test_snippetize_quotes
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "String", "TM_COLUMN_NUMBER" => "7", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{String="${1:some '${2:thing}'}"$0}, TextmateCodeCompletion.new([%{String="some 'thing'"}], %{String}).to_snippet, $debug_codecompletion.inspect
  end

  def test_spaces
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "  padding-top: 1px;", "TM_COLUMN_NUMBER" => "10", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "  padding_is_awesome$0-top: 1px;", TextmateCodeCompletion.new(['padding_is_awesome'], %{  padding-top: 1px;}).to_snippet, $debug_codecompletion.inspect
  end
  def test_tabs
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\t\t\t\tpadding-top: 1px;", "TM_COLUMN_NUMBER" => "16", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "\t\t\t\tpadding_is_awesome$0-top: 1px;", TextmateCodeCompletion.new(['padding_is_awesome'], "\t\t\t\tpadding-top: 1px;").to_snippet, $debug_codecompletion.inspect

    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\tpadding-top: 1px;", "TM_COLUMN_NUMBER" => "10", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "\tpadding_is_awesome$0-top: 1px;", TextmateCodeCompletion.new(['padding_is_awesome'], %{	padding-top: 1px;}).to_snippet, $debug_codecompletion.inspect

    # Make sure it's not also recalculating the tabs after the cursor position
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\t\t\t\tpadding\t\t\t\t-top: 1px;", "TM_COLUMN_NUMBER" => "16", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "\t\t\t\tpadding_is_awesome$0\t\t\t\t-top: 1px;", TextmateCodeCompletion.new(['padding_is_awesome'], "\t\t\t\tpadding\t\t\t\t-top: 1px;").to_snippet, $debug_codecompletion.inspect

    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\tpadding\t\t\t\t-top: 1px;", "TM_COLUMN_NUMBER" => "10", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "\tpadding_is_awesome$0\t\t\t\t-top: 1px;", TextmateCodeCompletion.new(['padding_is_awesome'], "\tpadding\t\t\t\t-top: 1px;").to_snippet, $debug_codecompletion.inspect
  end

  def test_extra_word_characters
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => ".", "TM_COLUMN_NUMBER" => "2", "TM_INPUT_START_COLUMN" => "1"})
    tcc = TextmateCodeCompletion.new(['.aaa'], %{.}, {:characters => /[-:#\.\w]$/})
    assert_equal ".aaa$0", tcc.to_snippet  , $debug_codecompletion.inspect
    assert_equal 0, tcc.index              , $debug_codecompletion.inspect
    assert_equal '.aaa', tcc.choice        , $debug_codecompletion.inspect
  end

  def test_sort
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal "basic$0", TextmateCodeCompletion.new(
      %w[basic2 basic3 basic basic1],
      %{basic},
      {:sort => true}
    ).to_snippet
  end

  def test_html
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<div><p><a><img ></a></p></div>", "TM_COLUMN_NUMBER" => "17", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<div><p><a><img one="${1:}"$0></a></p></div>}, TextmateCodeCompletion.new(
      ['<img one=""','<img two=""','<div three=""','<div four=""'],
      %{<div><p><a><img ></a></p></div>},
      {:scope => :html_attributes}
    ).to_snippet, $debug_codecompletion.inspect
  end
  def test_context_sensitive_filter
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => %{<div><p><a><img class="Value" t></a></p></div>}, "TM_COLUMN_NUMBER" => "32", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<div><p><a><img class="Value" talc="${1:}"$0></a></p></div>}, TextmateCodeCompletion.new(
      ['class=""','turtles=""','talc=""','id=""','zero=""','nada=""','<img one=""','<img two=""','<div three=""','<div four=""'],
      %{<div><p><a><img class="Value" t></a></p></div>},
      {:scope => :html_attributes}
    ).to_snippet, $debug_codecompletion.inspect
  end
  def test_html_with_other_attributes
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<div><p><a><img class=\"Value\" ></a></p></div>", "TM_COLUMN_NUMBER" => "31", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<div><p><a><img class="Value" class="${1:}"$0></a></p></div>}, TextmateCodeCompletion.new(
      ['<img id=""','<div id=""','<div class=""','<img class=""',],
      %{<div><p><a><img class="Value" ></a></p></div>},
      {:scope => :html_attributes}
    ).to_snippet, $debug_codecompletion.inspect
  end
  def test_html_with_embedded_source
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => %{<div><p><a><img class="<%= something %>" ></a></p></div>}, "TM_COLUMN_NUMBER" => "42", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<div><p><a><img class="<%= something %>" class="${1:}"$0></a></p></div>}, TextmateCodeCompletion.new(
      ['<img id=""','<div id=""','<div class=""','<img class=""',],
      %{<div><p><a><img class="<%= something %>" ></a></p></div>},
      {:scope => :html_attributes}
    ).to_snippet, $debug_codecompletion.inspect
  end

  def test_padding
    # Insert the padding character if it's not there already
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<img.>", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<img. test$0>}, TextmateCodeCompletion.new(['test'], %{<img.>}, :padding => ' ').to_snippet, $debug_codecompletion.inspect
  end
  def test_no_padding
    # Don't insert the padding text if it's already there
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<img >", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<img test$0>}, TextmateCodeCompletion.new(['test'], %{<img >}, :scope => :html_attributes).to_snippet, $debug_codecompletion.inspect
  end

  def test_nil_line_before
    # Do insert if there's no line_before text
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => ">", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{test$0>}, TextmateCodeCompletion.new(['test'], %{>}).to_snippet, $debug_codecompletion.inspect

    # Don't insert anything if there's no line_before text and :nil_context===false
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => ">", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{${0:}>}, TextmateCodeCompletion.new(['test'], %{>}, :scope => :html_attributes).to_snippet, $debug_codecompletion.inspect

    # Don't insert anything if the line_before text doesn't match the :context and :nil_context===false
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "  <>", "TM_COLUMN_NUMBER" => "3", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{  ${0:}<>}, TextmateCodeCompletion.new(['test'], %{  <>}, :scope => :html_attributes).to_snippet, $debug_codecompletion.inspect

    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<>", "TM_COLUMN_NUMBER" => "3", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<>${0:}}, TextmateCodeCompletion.new(['test'], %{<>}, :scope => :html_attributes).to_snippet, $debug_codecompletion.inspect
  end

  def test_caret_placement
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "\t\t</div>", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{test$0		</div>}, TextmateCodeCompletion.new(['test'], %{		</div>}).to_snippet, $debug_codecompletion.inspect
  end

  def test_html_with_no_attributes
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "<div>", "TM_COLUMN_NUMBER" => "5", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %{<div class="${1:}"$0>}, TextmateCodeCompletion.new(['<div class=""'], %{<div>}, :scope => :html_attributes).to_snippet, $debug_codecompletion.inspect
  end

  def test_go_basic
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    ENV['TM_COMPLETIONS'] = 'basic,basic1'

    text = TextmateCodeCompletion.go!
    assert_equal "basic$0", text
  end

  def test_go_vars
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    ENV['TM_COMPLETIONS'] = 'basicbasic1'
    ENV['TM_COMPLETION_split'] = ''

    text = TextmateCodeCompletion.go!
    assert_equal "basic$0", text
  end

  def test_shouldnt_have_to_escape_dollars
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "", "TM_COLUMN_NUMBER" => "1", "TM_INPUT_START_COLUMN" => "1"})
    assert_equal %q{\$\$(${1:'${2:selectors:mixed}'})\$\$$0}, TextmateCodeCompletion.new(["$$('selectors:mixed')$$"]).to_snippet
    assert_equal %q{\$apple\$$0}, TextmateCodeCompletion.new(["$apple$"]).to_snippet
  end

  def test_plist_split
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    ENV['TM_COMPLETIONS'] = %{{ suggestions =(
          { title = "basic"; },
          { title = "basic1"; },
          { title = "basic2"; }
        );}}
    ENV['TM_COMPLETION_split'] = 'plist'

    text = TextmateCodeCompletion.go!
    assert_equal "basic$0", text
  end

  def test_plist_snippet
    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "basic", "TM_COLUMN_NUMBER" => "6", "TM_INPUT_START_COLUMN" => "1"})
    ENV['TM_COMPLETIONS'] = %{{ suggestions =( { title = "basic 'All this text should be removed'"; snippet = "basic"; } );}}
    ENV['TM_COMPLETION_split'] = 'plist'

    TextmateCodeCompletion.go!
    # assert_equal "basic$0", text
    # Haven't implemented the code to make this pass yet :-!
  end
end
class TestCompletionsPlist < Minitest::Test
  include CompletionEnvironment


  def test_plist_file
    completions = Tempfile.create('completions') do |io|
      io.write "{settings={ completions = ( 'fibbity', 'flabbity', 'floo' ); };}"
      io.close
      TextmateCompletionsPlist.new(io.path)
    end
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length > 0
  end

  def test_plist_string_format1
    completions = TextmateCompletionsPlist.new("{ completions = ( 'fibbity', 'flabbity', 'floo' ); }")
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end

  def test_plist_string_format1_dialog2
    completions = TextmateCompletionsPlist.new %q`
    {
        completions =     (
                    {
                display    = moo;
                image      = Drag;
                insert     = "(${1:one}, ${2:one}, ${3:three}${4:, ${5:five}, ${6:six}})";
                "tool_tip" = "(one, two, four[, five])\n This method does something or other maybe.\n Insert longer description of it here.";
            },
                    {
                display    = foo;
                image      = Macro;
                insert     = "(${1:one}, \"${2:one}\", ${3:three}${4:, ${5:five}, ${6:six}})";
                "tool_tip" = "(one, two)\n This method does something or other maybe.\n Insert longer description of it here.";
            },
                    {
                display    = bar;
                image      = Command;
                insert     = "(${1:one}, ${2:one}, \"${3:three}\"${4:, \"${5:five}\", ${6:six}})";
                "tool_tip" = "(one, two[, three])\n This method does something or other maybe.\n Insert longer description of it here.";
            }
        );
        images         = {
            Command    = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Commands.png";
            Drag       = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Drag Commands.png";
            Language   = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Languages.png";
            Macro      = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Macros.png";
            Preference = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Preferences.png";
            Snippet    = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Snippets.png";
            Template   = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Template Files.png";
            Templates  = "/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Templates.png";
        };
    }
    `
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert_kind_of Hash, completions.to_hash
    assert_equal [
        {'image' => 'Drag',    'display' => 'moo', 'insert' => '(${1:one}, ${2:one}, ${3:three}${4:, ${5:five}, ${6:six}})',     'tool_tip' => "(one, two, four[, five])\n This method does something or other maybe.\n Insert longer description of it here."},
        {'image' => 'Macro',   'display' => 'foo', 'insert' => '(${1:one}, "${2:one}", ${3:three}${4:, ${5:five}, ${6:six}})',   'tool_tip' => "(one, two)\n This method does something or other maybe.\n Insert longer description of it here."},
        {'image' => 'Command', 'display' => 'bar', 'insert' => '(${1:one}, ${2:one}, "${3:three}"${4:, "${5:five}", ${6:six}})', 'tool_tip' => "(one, two[, three])\n This method does something or other maybe.\n Insert longer description of it here."},
    ], completions.to_hash['completions']
    assert completions.to_ary.length == 3, completions.choices
  end
  def test_plist_string_format1_dialog2_xml

    completions = TextmateCompletionsPlist.new %q{
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>completions</key>
  <array>
    <dict>
      <key>display</key>
      <string>moo</string>
      <key>image</key>
      <string>Drag</string>
      <key>insert</key>
      <string>(${1:one}, ${2:one}, ${3:three}${4:, ${5:five}, ${6:six}})</string>
      <key>tool_tip</key>
      <string>(one, two, four[, five])
 This method does something or other maybe.
 Insert longer description of it here.</string>
    </dict>
    <dict>
      <key>display</key>
      <string>foo</string>
      <key>image</key>
      <string>Macro</string>
      <key>insert</key>
      <string>(${1:one}, "${2:one}", ${3:three}${4:, ${5:five}, ${6:six}})</string>
      <key>tool_tip</key>
      <string>(one, two)
 This method does something or other maybe.
 Insert longer description of it here.</string>
    </dict>
    <dict>
      <key>display</key>
      <string>bar</string>
      <key>image</key>
      <string>Command</string>
      <key>insert</key>
      <string>(${1:one}, ${2:one}, "${3:three}"${4:, "${5:five}", ${6:six}})</string>
      <key>tool_tip</key>
      <string>(one, two[, three])
 This method does something or other maybe.
 Insert longer description of it here.</string>
    </dict>
  </array>
  <key>images</key>
  <dict>
    <key>Command</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Commands.png</string>
    <key>Drag</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Drag Commands.png</string>
    <key>Language</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Languages.png</string>
    <key>Macro</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Macros.png</string>
    <key>Preference</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Preferences.png</string>
    <key>Snippet</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Snippets.png</string>
    <key>Template</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Template Files.png</string>
    <key>Templates</key>
    <string>/Applications/TextMate.app/Contents/Resources/Bundle Item Icons/Templates.png</string>
  </dict>
</dict>
</plist>
    }
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end

  def test_plist_string_format1_dialog2_only_completions
    plist = <<-PLIST
{	completions = (
		{	display = 'moo';
			image = 'Drag';
			insert = '(${1:one}, ${2:one}, ${3:three}${4:, ${5:five}, ${6:six}})';
			tool_tip = '(one, two, four[, five])\n This method does something or other maybe.\n Insert longer description of it here.';
		},
		{	display = 'foo';
			image = 'Macro';
			insert = '(${1:one}, "${2:one}", ${3:three}${4:, ${5:five}, ${6:six}})';
			tool_tip = '(one, two)\n This method does something or other maybe.\n Insert longer description of it here.';
		},
		{	display = 'bar';
			image = 'Command';
			insert = '(${1:one}, ${2:one}, "${3:three}"${4:, "${5:five}", ${6:six}})';
			tool_tip = '(one, two[, three])\n This method does something or other maybe.\n Insert longer description of it here.';
		},
	);
}
    PLIST
    completions = TextmateCompletionsPlist.new plist

    assert_equal OSX::PropertyList.load(plist), completions.parsed

    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end
  def test_plist_string_format1_dialog2_only_completions_xml
    plist = <<-'XML'
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    	<key>completions</key>
    	<array>
    		<dict>
    			<key>display</key>
    			<string>moo</string>
    			<key>image</key>
    			<string>Drag</string>
    			<key>insert</key>
    			<string>(${1:one}, ${2:one}, ${3:three}${4:, ${5:five}, ${6:six}})</string>
    			<key>tool_tip</key>
    			<string>(one, two, four[, five])
     This method does something or other maybe.
     Insert longer description of it here.</string>
    		</dict>
    		<dict>
    			<key>display</key>
    			<string>foo</string>
    			<key>image</key>
    			<string>Macro</string>
    			<key>insert</key>
    			<string>(${1:one}, &quot;${2:one}&quot;, ${3:three}${4:, ${5:five}, ${6:six}})</string>
    			<key>tool_tip</key>
    			<string>(one, two)
     This method does something or other maybe.
     Insert longer description of it here.</string>
    		</dict>
    		<dict>
    			<key>display</key>
    			<string>bar</string>
    			<key>image</key>
    			<string>Command</string>
    			<key>insert</key>
    			<string>(${1:one}, ${2:one}, &quot;${3:three}&quot;${4:, &quot;${5:five}&quot;, ${6:six}})</string>
    			<key>tool_tip</key>
    			<string>(one, two[, three])
     This method does something or other maybe.
     Insert longer description of it here.</string>
    		</dict>
    	</array>
    </dict>
    </plist>
    XML
    completions = TextmateCompletionsPlist.new plist

    assert_equal OSX::PropertyList.load(plist), completions.parsed
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end

  def test_plist_string_format2
    completions = TextmateCompletionsPlist.new %{{ suggestions =( { title = "basic"; }, { title = "basic1"; }, { title = "basic2"; } );}}
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end

  def test_plist_both_formats
    completions = TextmateCompletionsPlist.new %{{
      completions = ( 'fibbity', 'flabbity', 'floo' );
      suggestions = ( { title = "basic"; }, { title = "basic1"; }, { title = "basic2"; } );
    }}
    assert ['basic', 'basic1', 'basic2'] == completions.to_ary
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3, completions.choices
  end
end

class TestCompletionsText < Minitest::Test
  include CompletionEnvironment

  def test_txt
    completions = TextmateCompletionsText.new(README)
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length > 0
  end
  def test_txt_completions
    completion = TextmateCodeCompletion.new(TextmateCompletionsText.new(README),'').to_snippet
    refute_nil completion
  end
  def test_txt_completions_dict
    completions = TextmateCompletionsText.new(File.foreach('/usr/share/dict/web2').grep(/^fr/).join).to_ary
    completion = TextmateCodeCompletion.new(completions,'fra').to_snippet
    refute_nil completion
  end
  def test_strings
    them = %{one\ntwo\nthree}

    completions = TextmateCompletionsText.new(them)
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3

    them = %{one,two,three}

    completions = TextmateCompletionsText.new(them, :split => ',')
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 3

    them = %{one,two,three}

    completions = TextmateCompletionsText.new(them, :split => ',', :filter => /three/)
    refute_nil completions
    assert_kind_of Array, completions.to_ary
    assert completions.to_ary.length == 2
  end
end

class TestCompletionsParser < Minitest::Test
  include CompletionEnvironment

  def test_parser_dir
    fred = TextmateCompletionsParser.new(File.dirname(__FILE__), :select => /^[ \t]*(?:class|def)\s*(.*?)\s*(<.*?)?\s*(#.*)?$/).to_ary
    assert_nil fred
  end
  def test_parser_symbol
    fred = TextmateCompletionsParser.new(LIBRARY, :scope => :ruby).to_ary
    assert_kind_of Array, fred.to_ary
    assert fred.to_ary.length > 0, fred.inspect

    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "a", "TM_COLUMN_NUMBER" => "2", "TM_INPUT_START_COLUMN" => "1"})
    refute_nil TextmateCodeCompletion.new(fred).to_snippet
  end
  def test_parser_array
    fred = TextmateCompletionsParser.new(LIBRARY,
      :split => "\n",
      :select => [%r/^[ \t]*(?:class)\s*(.*?)\s*(<.*?)?\s*(#.*)?$/,
                  %r/^[ \t]*(?:def)\s*(.*?(\([^\)]*\))?)\s*(<.*?)?\s*(#.*)?$/,
                  %r/^[ \t]*(?:attr_.*?)\s*(.*?(\([^\)]*\))?)\s*(<.*?)?\s*(#.*)?$/],
      :filter => /_string/).to_ary
    assert_kind_of Array, fred.to_ary, $debug_codecompletion.inspect
    assert fred.to_ary.length > 0, $debug_codecompletion.inspect

    set_tm_vars({"TM_SELECTED_TEXT" => nil, "TM_CURRENT_LINE" => "a", "TM_COLUMN_NUMBER" => "2", "TM_INPUT_START_COLUMN" => "1"})
    refute_nil TextmateCodeCompletion.new(fred).to_snippet
  end

  def test_parser_array_with_empty_rows
    fred = TextmateCompletionsParser.new(LIBRARY, :scope => :ruby).to_ary
    assert fred.to_ary.grep(/^$/).length == 0, fred.to_ary.grep(/^$/).inspect
  end
end

class TestRuby18Leftovers < Minitest::Test
  include CompletionEnvironment

  # Array#to_s joined the elements in Ruby 1.8, now it is #inspect: the
  # alternatives became one big character class.
  def test_multiple_selects_are_alternatives
    css = "#header { }\n.sidebar { }\nbody { }\n"
    assert_equal %w[ #header .sidebar ], TextmateCompletionsParser.new(css, debug: true, select: [ /^(#\w+).*/, /^(\.\w+).*/ ]).to_ary
  end

  def test_partial_word_is_replaced
    set_tm_vars('TM_CURRENT_LINE' => 'foo.app', 'TM_COLUMN_NUMBER' => '8', 'TM_INPUT_START_COLUMN' => '1')
    assert_equal 'foo.append$0', TextmateCodeCompletion.new([ 'prepend', 'append' ], '').to_snippet
  end

  def test_choices_are_not_modified
    choices = [ 'method("one")'.freeze ].freeze
    set_tm_vars('TM_CURRENT_LINE' => 'me', 'TM_COLUMN_NUMBER' => '3', 'TM_INPUT_START_COLUMN' => '1')
    assert_equal 'method(${1:"${2:one}"})$0', TextmateCodeCompletion.new(choices, '').to_snippet
    assert_equal [ 'method("one")' ], choices
  end

  def test_without_select_every_row_is_kept
    assert_equal %w[ one two ], TextmateCompletionsParser.new("one\ntwo", debug: true).to_ary
  end
end
