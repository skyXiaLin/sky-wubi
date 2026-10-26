#import <Cocoa/Cocoa.h>
#import "QWEngine.h"
#import "QWCandidatePanel.h"
int main(int argc,const char **argv) {
    @autoreleasepool {
        if (argc < 4 || argc > 6) return 2;
        [NSApplication sharedApplication];
        NSApp.appearance=[NSAppearance appearanceNamed:argc==6 ? NSAppearanceNameDarkAqua : NSAppearanceNameAqua];
        QWEngine *engine=[QWEngine new];
        NSError *error;
        if (![engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error]) return 1;
        RimeSessionId session=[engine newSessionLearning:NO];
        engine.api->simulate_key_sequence(session,argc>=5 ? argv[4] : "ni");
        NSImage *logo=[[NSImage alloc] initWithContentsOfFile:@"Resources/SkyWubiLogo.png"];
        if (!logo.isValid) return 3;
        QWCandidatePanel *panel=[[QWCandidatePanel alloc] initWithLogo:logo];
        NSMutableDictionary *state=[[engine snapshot:session] mutableCopy];
        if (![state[@"candidates"] count]) {
            state[@"candidates"]=[engine nearbyWubiForInput:state[@"input"]];
            state[@"nearby"]=@YES;
        }
        [panel showSnapshot:state caret:NSMakeRect(100,650,1,20) learning:NO];
        NSPanel *window=[panel valueForKey:@"panel"];
        [window display];
        NSView *view=window.contentView;
        NSBitmapImageRep *rep=[view bitmapImageRepForCachingDisplayInRect:view.bounds];
        [view cacheDisplayInRect:view.bounds toBitmapImageRep:rep];
        NSData *png=[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        [panel hide];
        BOOL ok=[png writeToFile:@(argv[3]) atomically:YES];
        [engine stop];
        return ok ? 0:1;
    }
}
