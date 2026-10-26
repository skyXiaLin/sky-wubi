#import <Cocoa/Cocoa.h>
BOOL QWValidCaret(NSRect caret);
NSRect QWPanelFrameNearCaret(NSRect caret, NSSize size, NSRect visible);
@interface QWCandidatePanel : NSObject
@property(nonatomic, copy) void (^onSelect)(NSUInteger);
- (instancetype)initWithLogo:(NSImage *)logo;
- (void)showSnapshot:(NSDictionary *)snapshot caret:(NSRect)caret learning:(BOOL)learning;
- (void)hide;
- (void)showMode:(NSString *)mode caret:(NSRect)caret;
@end
