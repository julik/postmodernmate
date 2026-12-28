#include <plist/fs_cache.h>
#include <io/path.h>
#include <test/jail.h>
#include <sys/time.h>

void test_cache_clear ()
{
	test::jail_t jail;
	std::string const path = jail.path("a.plist");
	timeval const times[] = { { 1000000000, 0 }, { 1000000000, 0 } };

	plist::cache_t cache;
	jail.set_content("a.plist", "{ name = 'old'; }");
	utimes(path.c_str(), times);
	OAK_ASSERT_EQ(cache.entries(jail.path(), "*.plist").size(), 1);
	OAK_ASSERT_EQ(plist::get<std::string>(cache.content(path)["name"]), "old");
	cache.set_event_id_for_path(42, jail.path());

	// Changed without a new date (in whole seconds): not noticed
	jail.set_content("a.plist", "{ name = 'new'; }");
	utimes(path.c_str(), times);
	OAK_ASSERT(!cache.reload(path));
	OAK_ASSERT_EQ(plist::get<std::string>(cache.content(path)["name"]), "old");

	cache.clear();
	OAK_ASSERT_EQ(cache.entries(jail.path(), "*.plist").size(), 1);
	OAK_ASSERT_EQ(plist::get<std::string>(cache.content(path)["name"]), "new");
	OAK_ASSERT_EQ(cache.event_id_for_path(jail.path()), 42);
}
