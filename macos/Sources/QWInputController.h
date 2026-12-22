#import <InputMethodKit/InputMethodKit.h>
#import "QWEngine.h"
extern QWEngine *QWSharedEngine;
// Input behavior is separate from IMK transport so it can be tested with a fake client.
@interface QWInputHandler : NSObject
@property(nonatomic, weak) id client;
- (void)activateServer:(id)sender;
- (void)deactivateServer:(id)sender;
- (BOOL)handleEvent:(NSEvent *)event client:(id)sender;
- (void)commitComposition:(id)sender;
- (NSMenu *)menu;
- (BOOL)confirmLocalLearning;
- (void)toggleASCII:(id)sender;
- (void)toggleLearning:(id)sender;
- (void)selectWubi:(id)sender;
- (void)selectPinyin:(id)sender;
- (void)selectMixed:(id)sender;
- (void)clearLearning:(id)sender;
- (void)openData:(id)sender;
- (void)showGuide:(id)sender;
@end
@interface QWInputController : IMKInputController
@end
