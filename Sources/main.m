#import <Cocoa/Cocoa.h>
#import "QWInputController.h"
#import "QWCandidatePanel.h"
#include <sys/stat.h>

@interface QWApplicationDelegate : NSObject <NSApplicationDelegate>
@property(nonatomic, strong) IMKServer *server;
@end
@implementation QWApplicationDelegate
- (void)applicationWillTerminate:(NSNotification *)note { [QWSharedEngine stop]; }
@end

int main(int argc, const char **argv) {
    @autoreleasepool {
        umask(0077);
        [NSApplication sharedApplication];
        NSBundle *bundle = NSBundle.mainBundle;
        BOOL selfTest = argc == 2 && strcmp(argv[1],"--self-test") == 0;
        NSString *shared = [bundle.resourcePath stringByAppendingPathComponent:@"Rime"];
        NSString *base = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,NSUserDomainMask,YES) firstObject];
        NSString *user = [base stringByAppendingPathComponent:@"QingWubi"];
        if (selfTest) user = [NSTemporaryDirectory() stringByAppendingPathComponent:
            [@"QingWubi-selftest-" stringByAppendingString:NSUUID.UUID.UUIDString]];
        QWSharedEngine = [QWEngine new];
        NSError *error;
        if (![QWSharedEngine startWithSharedDirectory:shared userDirectory:user error:&error]) {
            NSAlert *alert = [NSAlert new]; alert.messageText = @"sky五笔未能启动";
            alert.informativeText = error.localizedDescription; [alert runModal]; return 1;
        }
        // Resource self-test must not register a second server while the user
        // is actively using the installed input method.
        if (selfTest) {
            RimeSessionId session = [QWSharedEngine newSessionLearning:NO];
            BOOL ok = session != 0;
            if (ok) {
                QWSharedEngine.api->simulate_key_sequence(session,"nihao");
                NSArray *candidates = [QWSharedEngine snapshot:session][@"candidates"];
                ok = [[candidates firstObject][@"text"] isEqualToString:@"你好"];
            }
            [QWSharedEngine stop];
            puts(ok ? "PASS: bundled dylib and offline dictionaries. No IMK connection registered; no input source installed or selected." : "FAIL: bundled engine initialization.");
            return ok ? 0 : 1;
        }
        __attribute__((objc_precise_lifetime)) QWApplicationDelegate *delegate = [QWApplicationDelegate new];
        NSApp.delegate = delegate;
        delegate.server = [[IMKServer alloc] initWithName:[bundle objectForInfoDictionaryKey:@"InputMethodConnectionName"]
                                       bundleIdentifier:bundle.bundleIdentifier];
        if (!delegate.server) return 2;
        [NSApp run];
        [QWSharedEngine stop];
    }
    return 0;
}
