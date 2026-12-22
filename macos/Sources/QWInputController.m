#import "QWInputController.h"
#import "QWCandidatePanel.h"
QWEngine *QWSharedEngine;
static NSRange QWNoRange(void) { return NSMakeRange(NSNotFound,NSNotFound); }
static QWInputMode QWPreferredMode(void) {
    NSInteger value=[NSUserDefaults.standardUserDefaults integerForKey:@"InputMode"];
    return value>=QWInputModeMixed && value<=QWInputModePinyin ? (QWInputMode)value : QWInputModeMixed;
}
static NSString *QWModeName(QWInputMode mode) {
    switch (mode) {
        case QWInputModeWubi: return @"纯五笔";
        case QWInputModePinyin: return @"纯拼音";
        default: return @"混合输入";
    }
}

@implementation QWInputHandler {
    RimeSessionId _session;
    NSUInteger _generation;
    BOOL _learning, _ascii, _shiftArmed, _hasMarkedText;
    QWInputMode _mode;
    NSUInteger _inlineCursor;
    NSArray<NSDictionary *> *_nearby;
    NSString *_nearbyInput;
    NSUInteger _nearbySelected;
    QWCandidatePanel *_panel;
    __weak id _activeClient;
}
- (BOOL)ensureSession {
    BOOL learning = [NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"];
    QWInputMode mode=QWPreferredMode();
    if (!_session || _generation != QWSharedEngine.generation) {
        _session = [QWSharedEngine newSessionMode:mode learning:learning];
        _generation = QWSharedEngine.generation;
        _learning = learning;
        _mode=mode;
    } else if (_learning != learning || _mode != mode) {
        [self commitComposition:_activeClient ?: self.client];
        if (![QWSharedEngine selectMode:mode learning:learning session:_session]) return NO;
        _learning = learning;
        _mode=mode;
        _nearby=nil; _nearbyInput=nil; _nearbySelected=0;
    }
    if (!_panel) {
        _panel = [QWCandidatePanel new];
        __weak QWInputHandler *weakSelf = self;
        _panel.onSelect = ^(NSUInteger index) { [weakSelf selectCandidate:index]; };
    }
    return _session != 0;
}
- (void)dealloc {
    [_panel hide];
    if (_session && _generation == QWSharedEngine.generation) QWSharedEngine.api->destroy_session(_session);
}
- (void)activateServer:(id)sender {
    _activeClient = sender;
    _shiftArmed = NO;
    [self ensureSession];
}
- (void)deactivateServer:(id)sender {
    [self commitComposition:sender];
    [_panel hide];
    _activeClient = nil;
    _shiftArmed = NO;
}
- (NSUInteger)recognizedEvents:(id)sender { return NSEventMaskKeyDown | NSEventMaskFlagsChanged; }
- (NSRect)caretForClient:(id)sender {
    NSRect caret = NSZeroRect;
    // IMK's character index is relative to the inline session, NOT the document.
    // Outside composition, 0 requests the current selection's insertion point.
    NSUInteger index = _hasMarkedText ? _inlineCursor : 0;
    @try {
        [sender attributesForCharacterIndex:index lineHeightRectangle:&caret];
    } @catch (NSException *exception) { /* Some clients don't expose a caret rect. */ }
    if (!QWValidCaret(caret) && index != 0) {
        @try { [sender attributesForCharacterIndex:0 lineHeightRectangle:&caret]; }
        @catch (NSException *exception) { caret=NSZeroRect; }
    }
    if (!QWValidCaret(caret)) {
        @try {
            NSRange selected=[sender selectedRange];
            if (selected.location!=NSNotFound && [sender respondsToSelector:@selector(firstRectForCharacterRange:actualRange:)]) {
                caret=[sender firstRectForCharacterRange:NSMakeRange(selected.location,0) actualRange:NULL];
                caret=NSRectFromCGRect(CGRectStandardize(NSRectToCGRect(caret)));
            }
        } @catch (NSException *exception) { caret=NSZeroRect; }
    }
    if (!QWValidCaret(caret)) {
        // Last-resort approximation only; do not jump to a fixed screen centre.
        NSPoint mouse=NSEvent.mouseLocation;
        caret=NSMakeRect(mouse.x,mouse.y,1,18);
    }
    return caret;
}
- (void)refresh:(id)sender {
    NSString *commit = [QWSharedEngine takeCommit:_session];
    if (commit.length) {
        [sender insertText:commit replacementRange:QWNoRange()];
        _hasMarkedText = NO;
    }
    NSMutableDictionary *state = [[QWSharedEngine snapshot:_session] mutableCopy];
    NSString *raw=state[@"input"] ?: @"";
    if (_mode!=QWInputModePinyin && [state[@"candidates"] count]==0 && raw.length) {
        if (![_nearbyInput isEqualToString:raw]) {
            _nearby=[QWSharedEngine wubiCompletionsForInput:raw];
            if (!_nearby.count) _nearby=[QWSharedEngine nearbyWubiForInput:raw];
            _nearbyInput=[raw copy];
            _nearbySelected=0;
        }
        if (_nearby.count) {
            state[@"candidates"]=_nearby;
            state[@"nearby"]=@YES;
            state[@"completion"]=@([_nearby[0][@"completion"] boolValue]);
            state[@"highlighted"]=@(_nearbySelected);
            state[@"page"]=@0;
            state[@"lastPage"]=@YES;
        }
    } else { _nearby=nil; _nearbyInput=nil; _nearbySelected=0; }
    NSString *preedit = state[@"preedit"] ?: @"";
    if (preedit.length) {
        NSAttributedString *marked = [[NSAttributedString alloc] initWithString:preedit
            attributes:@{NSUnderlineStyleAttributeName:@(NSUnderlineStyleSingle)}];
        _inlineCursor=MIN([state[@"cursor"] unsignedIntegerValue],preedit.length);
        [sender setMarkedText:marked selectionRange:NSMakeRange(_inlineCursor,0) replacementRange:QWNoRange()];
        _hasMarkedText = YES;
    } else if (_hasMarkedText) {
        [sender setMarkedText:@"" selectionRange:NSMakeRange(0,0) replacementRange:QWNoRange()];
        _hasMarkedText = NO;
    }
    [_panel showSnapshot:state caret:[self caretForClient:sender] learning:_learning];
}
- (void)selectCandidate:(NSUInteger)index {
    id sender = _activeClient;
    if (!sender || ![self ensureSession]) return;
    if (_nearby.count) {
        NSDictionary *current=[QWSharedEngine snapshot:_session];
        if (index>=_nearby.count || ![current[@"input"] isEqualToString:_nearbyInput] || [current[@"candidates"] count]) return;
        NSString *word=_nearby[index][@"text"];
        QWSharedEngine.api->clear_composition(_session);
        [sender insertText:word replacementRange:QWNoRange()];
        _hasMarkedText=NO;
        // Explicit approximate selections do not train the mistyped code.
        [self refresh:sender];
        return;
    }
    if (QWSharedEngine.api->select_candidate_on_current_page(_session,index)) [self refresh:sender];
}
- (void)commitComposition:(id)sender {
    if (!_session || _generation != QWSharedEngine.generation) { [_panel hide]; return; }
    if (_nearby.count) { [self commitRaw:sender]; [_panel hide]; return; }
    QWSharedEngine.api->commit_composition(_session);
    [self refresh:sender];
    [_panel hide];
}
- (void)commitRaw:(id)sender {
    NSString *raw = [QWSharedEngine snapshot:_session][@"input"] ?: @"";
    QWSharedEngine.api->clear_composition(_session);
    if (raw.length) { [sender insertText:raw replacementRange:QWNoRange()]; _hasMarkedText = NO; }
    [self refresh:sender];
}
- (BOOL)handleEvent:(NSEvent *)event client:(id)sender {
    _activeClient = sender;
    if (![self ensureSession]) return NO;
    NSEventModifierFlags flags = event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask;
    if (event.type == NSEventTypeFlagsChanged) {
        if (event.keyCode == 56 || event.keyCode == 60) {
            if (flags & NSEventModifierFlagShift) {
                _shiftArmed = !(flags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption | NSEventModifierFlagCapsLock));
            } else {
                if (_shiftArmed) {
                    [self commitRaw:sender]; _ascii = !_ascii;
                    [_panel showMode:_ascii ? @"英  ABC" : QWModeName(_mode) caret:[self caretForClient:sender]];
                }
                _shiftArmed = NO;
            }
        } else { _shiftArmed = NO; }
        return NO;
    }
    if (event.type != NSEventTypeKeyDown) return NO;
    _shiftArmed = NO;
    if (flags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption)) {
        [self commitComposition:sender];
        return NO;
    }
    if (_ascii || (flags & NSEventModifierFlagCapsLock)) { [self commitRaw:sender]; return NO; }
    int key = 0;
    switch (event.keyCode) {
        case 36: case 76: key=0xff0d; break; // Return
        case 48: key=0xff09; break;
        case 51: key=0xff08; break;
        case 53: key=0xff1b; break;
        case 117: key=0xffff; break;
        case 123: key=0xff51; break;
        case 124: key=0xff53; break;
        case 125: key=0xff54; break;
        case 126: key=0xff52; break;
        case 115: key=0xff50; break;
        case 119: key=0xff57; break;
        case 116: key=0xff55; break;
        case 121: key=0xff56; break;
        default:
            if (event.characters.length != 1 || [event.characters characterAtIndex:0] > 0x7f) {
                [self commitComposition:sender]; return NO;
            }
            key = [event.characters characterAtIndex:0];
    }
    // Bound pathological compositions without ever logging their contents.
    NSString *input = [QWSharedEngine snapshot:_session][@"input"];
    if (_nearby.count && [input isEqualToString:_nearbyInput]) {
        if (key==' ') { [self selectCandidate:_nearbySelected]; return YES; }
        if (key>='1' && key<='7') { [self selectCandidate:(NSUInteger)(key-'1')]; return YES; }
        if (key==0xff54 || key==0xff52 || key==0xff09) {
            BOOL previous=key==0xff52 || (key==0xff09 && (flags & NSEventModifierFlagShift));
            _nearbySelected=(_nearbySelected+_nearby.count+(previous ? -1 : 1))%_nearby.count;
            [self refresh:sender]; return YES;
        }
        if (key=='-' || key=='=') return YES; // A bounded single page of suggestions.
    }
    if (input.length >= 128 && key >= 'a' && key <= 'z') { NSBeep(); return YES; }
    BOOL handled = QWSharedEngine.api->process_key(_session,key,(flags & NSEventModifierFlagShift) ? 1 : 0);
    [self refresh:sender];
    return handled;
}
- (NSMenu *)menu {
    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"sky五笔"];
    NSString *version=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.2.6";
    NSMenuItem *title = [[NSMenuItem alloc] initWithTitle:[@"sky五笔 " stringByAppendingString:version] action:nil keyEquivalent:@""];
    [menu addItem:title];
    NSMenuItem *ascii = [menu addItemWithTitle:_ascii ? @"切换到中文（轻按 Shift）" : @"切换到英文（轻按 Shift）" action:@selector(toggleASCII:) keyEquivalent:@""];
    ascii.target = self;
    NSMenuItem *learn = [menu addItemWithTitle:@"本地学习常用词（默认关闭）" action:@selector(toggleLearning:) keyEquivalent:@""];
    learn.target = self;
    learn.state = [NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"] ? NSControlStateValueOn : NSControlStateValueOff;
    [menu addItem:NSMenuItem.separatorItem];
    for (NSArray *choice in @[@[@(QWInputModeWubi),NSStringFromSelector(@selector(selectWubi:))],
                              @[@(QWInputModePinyin),NSStringFromSelector(@selector(selectPinyin:))],
                              @[@(QWInputModeMixed),NSStringFromSelector(@selector(selectMixed:))]]) {
        QWInputMode mode=[choice[0] integerValue];
        NSMenuItem *item=[menu addItemWithTitle:QWModeName(mode) action:NSSelectorFromString(choice[1]) keyEquivalent:@""];
        item.target=self;
        item.state=QWPreferredMode()==mode ? NSControlStateValueOn : NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    for (NSArray *item in @[@[@"清除本地学习记录…",NSStringFromSelector(@selector(clearLearning:))],
                            @[@"打开本地数据文件夹",NSStringFromSelector(@selector(openData:))],
                            @[@"安装与使用说明",NSStringFromSelector(@selector(showGuide:))]]) {
        NSMenuItem *entry = [menu addItemWithTitle:item[0] action:NSSelectorFromString(item[1]) keyEquivalent:@""];
        entry.target = self;
    }
    return menu;
}
- (void)toggleASCII:(id)sender {
    id client = _activeClient ?: self.client;
    [self commitRaw:client]; _ascii = !_ascii;
    [_panel showMode:_ascii ? @"英  ABC" : QWModeName(_mode) caret:[self caretForClient:client]];
}
- (void)setInputMode:(QWInputMode)mode {
    id client=_activeClient ?: self.client;
    if (![self ensureSession]) return;
    [self commitComposition:client];
    QWInputMode previous=_mode;
    [NSUserDefaults.standardUserDefaults setInteger:mode forKey:@"InputMode"];
    if (![self ensureSession]) {
        [NSUserDefaults.standardUserDefaults setInteger:previous forKey:@"InputMode"];
        NSAlert *failure=[NSAlert new]; failure.messageText=@"切换输入模式失败";
        failure.informativeText=@"设置未改变，请重新安装完整安装包后重试。";
        [failure runModal]; return;
    }
    _ascii=NO; _shiftArmed=NO;
    [self refresh:client];
    [_panel showMode:QWModeName(_mode) caret:[self caretForClient:client]];
}
- (void)selectWubi:(id)sender { [self setInputMode:QWInputModeWubi]; }
- (void)selectPinyin:(id)sender { [self setInputMode:QWInputModePinyin]; }
- (void)selectMixed:(id)sender { [self setInputMode:QWInputModeMixed]; }
- (BOOL)confirmLocalLearning {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"启用本地学习？";
        alert.informativeText = @"选过的词和频率可能保存在本机词库中，不会上传。敏感内容也可能被记住；不需要时请保持关闭。关闭学习不会删除已有记录。";
        [alert addButtonWithTitle:@"启用本地学习"]; [alert addButtonWithTitle:@"取消"];
        [NSApp activateIgnoringOtherApps:YES];
        return [alert runModal] == NSAlertFirstButtonReturn;
}
- (void)toggleLearning:(id)sender {
    id client = _activeClient ?: self.client;
    [self commitComposition:client];
    BOOL enabled = [NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"];
    if (!enabled && ![self confirmLocalLearning]) return;
    [NSUserDefaults.standardUserDefaults setBool:!enabled forKey:@"LocalLearning"];
    if (![self ensureSession]) {
        [NSUserDefaults.standardUserDefaults setBool:enabled forKey:@"LocalLearning"];
        NSAlert *failure = [NSAlert new];
        failure.messageText = @"切换学习模式失败";
        failure.informativeText = @"设置未改变，请退出登录后重试，或重新安装完整安装包。";
        [failure runModal];
        return;
    }
    [_panel showMode:!enabled ? @"学习已开启" : @"学习已关闭" caret:[self caretForClient:client]];
}
- (void)clearLearning:(id)sender {
    [self commitComposition:_activeClient ?: self.client];
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"清除sky五笔记住的词？";
    alert.informativeText = @"只删除sky五笔自己的五笔和拼音学习数据库，关闭学习；不影响系统、搜狗或鼠须管词库。此操作不能撤销，不会删除 Time Machine 等外部备份。";
    [alert addButtonWithTitle:@"取消"]; [alert addButtonWithTitle:@"清除"];
    if ([alert runModal] != NSAlertSecondButtonReturn) return;
    [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"LocalLearning"];
    NSError *error;
    if (![QWSharedEngine clearLearning:&error]) {
        NSAlert *failure = [NSAlert new]; failure.messageText = @"清除未完成";
        failure.informativeText = error.localizedDescription; [failure runModal];
    }
    [self ensureSession];
}
- (void)openData:(id)sender { [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:QWSharedEngine.userDirectory]]; }
- (void)showGuide:(id)sender {
    [NSWorkspace.sharedWorkspace openURL:[NSBundle.mainBundle URLForResource:@"使用说明" withExtension:@"html"]];
}
@end

@implementation QWInputController {
    QWInputHandler *_handler;
}
- (QWInputHandler *)handler {
    if (!_handler) _handler = [QWInputHandler new];
    _handler.client = self.client;
    return _handler;
}
- (NSUInteger)recognizedEvents:(id)sender { return NSEventMaskKeyDown | NSEventMaskFlagsChanged; }
- (void)activateServer:(id)sender { [self.handler activateServer:sender]; }
- (void)deactivateServer:(id)sender { [self.handler deactivateServer:sender]; }
- (BOOL)handleEvent:(NSEvent *)event client:(id)sender { return [self.handler handleEvent:event client:sender]; }
- (void)commitComposition:(id)sender { [self.handler commitComposition:sender]; }
- (NSMenu *)menu {
    NSMenu *menu = [self.handler menu];
    for (NSMenuItem *item in menu.itemArray) if (item.action) item.target = self;
    return menu;
}
// IMK dispatches menu commands to its controller, not the NSMenuItem's
// helper target. Keep explicit entry points for every supported menu action.
- (void)toggleASCII:(id)sender { [self.handler toggleASCII:sender]; }
- (void)toggleLearning:(id)sender { [self.handler toggleLearning:sender]; }
- (void)selectWubi:(id)sender { [self.handler selectWubi:sender]; }
- (void)selectPinyin:(id)sender { [self.handler selectPinyin:sender]; }
- (void)selectMixed:(id)sender { [self.handler selectMixed:sender]; }
- (void)clearLearning:(id)sender { [self.handler clearLearning:sender]; }
- (void)openData:(id)sender { [self.handler openData:sender]; }
- (void)showGuide:(id)sender { [self.handler showGuide:sender]; }
@end
