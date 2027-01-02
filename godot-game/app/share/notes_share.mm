// The iPhone's own share sheet for the game's notes (game/pixel/play/app_notes.gd). The engine has no call for it, so this
// small part watches the folder Documents/outbox: ask.txt holds the path of the file to share; answer.txt says "open"
// while the sheet is up, then "sent" or "closed". The engine calls the two functions at the end by name (notes_share.gdip).
#import <UIKit/UIKit.h>
#include <fcntl.h>
#include <unistd.h>

static dispatch_source_t watch = nil;
static NSString *dir() {
	NSString *d = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
	return [d stringByAppendingPathComponent:@"outbox"];
}

static void answer(NSString *s) {
	[s writeToFile:[dir() stringByAppendingPathComponent:@"answer.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static UIViewController *front() {
	UIViewController *c = nil;
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
		if (![s isKindOfClass:UIWindowScene.class]) continue;
		for (UIWindow *w in ((UIWindowScene *)s).windows)
			if (w.rootViewController && !w.hidden && (!c || w.isKeyWindow)) c = w.rootViewController;
	}
	while (c.presentedViewController) c = c.presentedViewController;
	return c;
}

static void look() {
	NSString *ask = [dir() stringByAppendingPathComponent:@"ask.txt"];
	NSString *path = [NSString stringWithContentsOfFile:ask encoding:NSUTF8StringEncoding error:nil];
	if (!path.length) return;
	[NSFileManager.defaultManager removeItemAtPath:ask error:nil];
	UIViewController *c = front();
	if (!c || ![NSFileManager.defaultManager fileExistsAtPath:path]) { NSLog(@"notes: nothing to share from"); return; }
	UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[ [NSURL fileURLWithPath:path] ] applicationActivities:nil];
	a.completionWithItemsHandler = ^(UIActivityType type, BOOL done, NSArray *items, NSError *err) { answer(done ? @"sent" : @"closed"); };
	a.popoverPresentationController.sourceView = c.view;
	a.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(c.view.bounds), CGRectGetMaxY(c.view.bounds) - 1, 1, 1);
	answer(@"open");
	[c presentViewController:a animated:YES completion:^{ NSLog(@"notes: share sheet up"); }];
}

void notes_share_init() {
	[NSFileManager.defaultManager createDirectoryAtPath:dir() withIntermediateDirectories:YES attributes:nil error:nil];
	int fd = open(dir().fileSystemRepresentation, O_EVTONLY);
	if (fd < 0) return;
	watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE, dispatch_get_main_queue());
	dispatch_source_set_event_handler(watch, ^{ look(); });
	dispatch_source_set_cancel_handler(watch, ^{ close(fd); });
	dispatch_resume(watch);
}

void notes_share_deinit() {
	if (watch) dispatch_source_cancel(watch);
	watch = nil;
}
