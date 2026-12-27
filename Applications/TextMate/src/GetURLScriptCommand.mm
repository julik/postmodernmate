@interface GetURLScriptCommand : NSScriptCommand
@end

@implementation GetURLScriptCommand
- (id)performDefaultImplementation
{
	NSString* urlString = [self directParameter];
	for(NSString* scheme in @[ @"pmate", @"txmt" ])
	{
		NSString* prefix = [scheme stringByAppendingString:@":"];
		if([urlString hasPrefix:prefix] && ![urlString hasPrefix:[prefix stringByAppendingString:@"//"]])
			urlString = [NSString stringWithFormat:@"%@//%@", prefix, [urlString substringFromIndex:prefix.length]];
	}
	[NSApp sendAction:@selector(handleTxMtURL:) to:nil from:[NSURL URLWithString:urlString]];
	return nil;
}
@end
