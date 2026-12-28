#include "support.h"
#include <test/bundle_index.h>

static std::string fence_grammar (std::string const& extra)
{
	return
		"{ scopeName = 'doc';"
		"  patterns = ("
		"    { name = 'fence'; begin = '^```$'; end = '^```$';"
		"      patterns = ( { begin = '\\G'; while = '^(?!```$)'; contentName = 'code'; " + extra + " patterns = ( { include = 'lang'; } ); } );"
		"    },"
		"    { name = 'hn'; match = '^#.*'; },"
		"  );"
		"}";
}

static void apply_while_to_content ()
{
	test::bundle_index_t bundleIndex;
	bundleIndex.add(bundles::kItemTypeGrammar, "{ scopeName = 'lang'; patterns = ( { name = 'str'; contentName = 'in'; begin = '\"'; end = '\"'; patterns = ( { name = 'par'; begin = '\\('; end = '\\)'; } ); } ); }");
	auto item  = bundleIndex.add(bundles::kItemTypeGrammar, fence_grammar("applyWhileToContent = 1;"));
	auto plain = bundleIndex.add(bundles::kItemTypeGrammar, fence_grammar(""));
	OAK_ASSERT(bundleIndex.commit());

	auto grammar = parse::parse_grammar(item);
	OAK_ASSERT_EQ(markup(grammar, "```\nx \"y\n\"\n```\n# h\n"),    "«doc»«fence»```«code»\nx «str»\"«in»y\n«/in»\"«/str»\n«/code»```«/fence»\n«hn»# h«/hn»\n«/doc»");
	OAK_ASSERT_EQ(markup(grammar, "```\nx \"y (z\n```\n# h\n"),     "«doc»«fence»```«code»\nx «str»\"«in»y «par»(z\n«/par»«/in»«/str»«/code»```«/fence»\n«hn»# h«/hn»\n«/doc»");

	// Without it, unclosed content continues
	OAK_ASSERT_EQ(markup(parse::parse_grammar(plain), "```\n\"y\n```\n# h\n"), "«doc»«fence»```«code»\n«str»\"«in»y\n```\n# h\n«/in»«/str»«/code»«/fence»«/doc»");
}

static void reload_included_grammar ()
{
	auto lang = [](std::string const& name){ return "{ scopeName = 'lang'; uuid = '7B0C4A3E-3C39-4B44-9C1D-0D5B5B0E8A11'; patterns = ( { name = '" + name + "'; match = 'x'; } ); }"; };
	std::string const doc = "{ scopeName = 'doc'; uuid = '7B0C4A3E-3C39-4B44-9C1D-0D5B5B0E8A12'; patterns = ( { include = 'lang'; } ); }";

	test::bundle_index_t before;
	before.add(bundles::kItemTypeGrammar, lang("old"));
	auto item = before.add(bundles::kItemTypeGrammar, doc);
	before.commit();
	auto grammar = parse::parse_grammar(item);
	OAK_ASSERT_EQ(markup(grammar, "x"), "«doc»«old»x«/old»«/doc»");

	test::bundle_index_t after;
	after.add(bundles::kItemTypeGrammar, lang("new"));
	after.add(bundles::kItemTypeGrammar, doc);
	after.commit();
	bundles::did_reload();
	OAK_ASSERT_EQ(markup(grammar, "x"), "«doc»«new»x«/new»«/doc»");
}

// One test, as tests run in parallel and there is only one bundle index
void test_included_grammars ()
{
	apply_while_to_content();
	reload_included_grammar();
}
