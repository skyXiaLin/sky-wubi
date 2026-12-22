#import "QWCandidatePanel.h"

BOOL QWValidCaret(NSRect r) {
    return isfinite(r.origin.x) && isfinite(r.origin.y) &&
        isfinite(r.size.width) && isfinite(r.size.height) && r.size.width>=0 && r.size.height>0;
}
NSRect QWPanelFrameNearCaret(NSRect caret, NSSize size, NSRect visible) {
    CGFloat gap=2, margin=3;
    CGFloat x=MAX(NSMinX(visible)+margin,MIN(NSMaxX(caret)+gap,NSMaxX(visible)-size.width-margin));
    CGFloat y=NSMinY(caret)-size.height-gap;
    if (y<NSMinY(visible)+margin) y=NSMaxY(caret)+gap;
    y=MAX(NSMinY(visible)+margin,MIN(y,NSMaxY(visible)-size.height-margin));
    return NSMakeRect(x,y,size.width,size.height);
}

// Draw both rows in the same button so clicking the code also selects the word.
@interface QWCompactCandidateButton : NSButton
@property(nonatomic,copy) NSAttributedString *wordLabel;
@property(nonatomic,copy) NSAttributedString *numberLabel;
@property(nonatomic,copy) NSAttributedString *codeLabel;
@property(nonatomic) BOOL candidateHighlighted;
@end
@implementation QWCompactCandidateButton
- (void)drawRect:(NSRect)dirtyRect {
    if (self.candidateHighlighted) {
        NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:5 yRadius:5];
        NSGradient *fill=[[NSGradient alloc] initWithStartingColor:[NSColor colorWithSRGBRed:.21 green:.48 blue:.96 alpha:1]
            endingColor:[NSColor colorWithSRGBRed:.14 green:.36 blue:.84 alpha:1]];
        [fill drawInBezierPath:shape angle:90];
    }
    // NSButton is flipped: top row first, then the code directly under the word.
    CGFloat wordAreaWidth = self.bounds.size.width-11;
    [self.numberLabel drawAtPoint:NSMakePoint(1,2)];
    [self.wordLabel drawAtPoint:NSMakePoint(9+(wordAreaWidth-self.wordLabel.size.width)/2,0)];
    [self.codeLabel drawAtPoint:NSMakePoint(9+(wordAreaWidth-self.codeLabel.size.width)/2,15)];
}
@end

@interface QWCandidateSurface : NSView
@end
@implementation QWCandidateSurface
- (void)drawRect:(NSRect)dirtyRect {
    BOOL dark=[[self.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua,NSAppearanceNameDarkAqua]] isEqualToString:NSAppearanceNameDarkAqua];
    NSBezierPath *shape=[NSBezierPath bezierPathWithRoundedRect:NSInsetRect(self.bounds,.5,.5) xRadius:7 yRadius:7];
    [(dark ? [NSColor colorWithSRGBRed:.12 green:.14 blue:.18 alpha:1] : [NSColor colorWithSRGBRed:.98 green:.985 blue:1 alpha:1]) setFill];
    [shape fill];
    [(dark ? [NSColor colorWithWhite:1 alpha:.16] : [NSColor colorWithSRGBRed:.4 green:.5 blue:.65 alpha:.25]) setStroke];
    shape.lineWidth=.5; [shape stroke];
}
@end

static NSString *QWCompactCode(NSDictionary *item) {
    NSString *comment=item[@"comment"] ?: @"";
    if ([comment hasPrefix:@"〔五笔 "] && [comment hasSuffix:@"〕"]) {
        NSString *codes=[comment substringWithRange:NSMakeRange(4,comment.length-5)];
        NSString *full=@"";
        for (NSString *code in [codes componentsSeparatedByString:@" "]) {
            if (code.length>full.length) full=code;
        }
        if (full.length) return full;
    }
    // Rare entries without a Wubi reverse lookup get a local pronunciation
    // reference, not the raw input (which may cover only a partial syllable).
    NSString *latin=[item[@"text"] stringByApplyingTransform:NSStringTransformMandarinToLatin reverse:NO];
    NSString *decomposed=[latin decomposedStringWithCanonicalMapping];
    NSMutableString *plain=[NSMutableString string];
    for (NSUInteger i=0;i<decomposed.length;i++) {
        unichar ch=[decomposed characterAtIndex:i];
        if (ch==0x0308 && [plain hasSuffix:@"u"]) {
            [plain replaceCharactersInRange:NSMakeRange(plain.length-1,1) withString:@"v"];
        } else if (ch<0x0300 || ch>0x036f) {
            [plain appendString:[NSString stringWithCharacters:&ch length:1]];
        }
    }
    return plain.length ? plain : @"—";
}
@implementation QWCandidatePanel {
    NSPanel *_panel;
    NSTimer *_modeTimer;
    NSImage *_logo;
}
- (instancetype)init {
    return [self initWithLogo:[NSImage imageNamed:@"SkyWubiLogo"]];
}
- (instancetype)initWithLogo:(NSImage *)logo {
    if ((self = [super init])) {
        _logo=logo;
        _logo.template=NO;
        _panel = [[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,340,200)
            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
            backing:NSBackingStoreBuffered defer:NO];
        _panel.level = NSPopUpMenuWindowLevel;
        _panel.hidesOnDeactivate = NO;
        _panel.becomesKeyOnlyIfNeeded = YES;
        _panel.opaque = NO;
        _panel.backgroundColor = NSColor.clearColor;
        _panel.hasShadow = YES;
        _panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
            NSWindowCollectionBehaviorFullScreenAuxiliary | NSWindowCollectionBehaviorTransient;
        _panel.accessibilityLabel = @"sky五笔候选词";
    }
    return self;
}
- (void)hide { [_modeTimer invalidate]; _modeTimer=nil; [_panel orderOut:nil]; }
- (void)showMode:(NSString *)mode caret:(NSRect)caret {
    [self hide];
    NSVisualEffectView *view = [[NSVisualEffectView alloc] initWithFrame:NSMakeRect(0,0,80,28)];
    view.material = NSVisualEffectMaterialPopover; view.state = NSVisualEffectStateActive;
    view.wantsLayer = YES; view.layer.cornerRadius = 6; view.layer.masksToBounds = YES;
    NSTextField *label = [NSTextField labelWithString:mode];
    label.alignment = NSTextAlignmentCenter; label.font = [NSFont systemFontOfSize:12 weight:NSFontWeightMedium];
    label.frame = NSMakeRect(0,5,80,18); [view addSubview:label];
    _panel.contentView = view;
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *s in NSScreen.screens) if (NSPointInRect(caret.origin,s.frame)) { screen=s; break; }
    NSRect visible=screen ? screen.visibleFrame : NSMakeRect(0,0,1280,800);
    [_panel setFrame:QWPanelFrameNearCaret(caret,NSMakeSize(80,28),visible) display:YES]; [_panel orderFrontRegardless];
    __weak QWCandidatePanel *weakSelf=self;
    _modeTimer=[NSTimer scheduledTimerWithTimeInterval:0.7 repeats:NO block:^(NSTimer *timer) { [weakSelf hide]; }];
}
- (void)choose:(NSButton *)sender {
    if (_onSelect) _onSelect(sender.tag);
}
- (void)showSnapshot:(NSDictionary *)snapshot caret:(NSRect)caret learning:(BOOL)learning {
    [_modeTimer invalidate]; _modeTimer=nil;
    NSArray *candidates = snapshot[@"candidates"] ?: @[];
    if (!candidates.count) { [self hide]; return; }
    NSScreen *screen = NSScreen.mainScreen;
    for (NSScreen *candidate in NSScreen.screens) {
        if (NSPointInRect(caret.origin, candidate.frame)) { screen = candidate; break; }
    }
    NSRect visible = screen ? screen.visibleFrame : NSMakeRect(0,0,1280,800);
    NSFont *textFont = [NSFont systemFontOfSize:12 weight:NSFontWeightRegular];
    NSView *row = [[NSView alloc] initWithFrame:NSMakeRect(0,0,1,30)];
    NSMutableArray<NSButton *> *buttons = [NSMutableArray array];
    CGFloat nextX = 0;
    for (NSUInteger i=0; i<candidates.count; i++) {
        NSDictionary *item = candidates[i];
        BOOL highlighted = i == [snapshot[@"highlighted"] unsignedIntegerValue];
        QWCompactCandidateButton *button = [[QWCompactCandidateButton alloc] initWithFrame:NSZeroRect];
        button.bordered = NO;
        button.buttonType = NSButtonTypeMomentaryChange;
        button.alignment = NSTextAlignmentLeft;
        button.tag = i;
        button.target = self;
        button.action = @selector(choose:);
        button.wantsLayer = YES;
        button.candidateHighlighted=highlighted;
        NSColor *mainColor = highlighted ? NSColor.whiteColor : NSColor.labelColor;
        NSColor *hintColor = highlighted ? [NSColor.whiteColor colorWithAlphaComponent:.9] : [NSColor.labelColor colorWithAlphaComponent:.75];
        NSMutableAttributedString *label = [[NSMutableAttributedString alloc] initWithString:
            [NSString stringWithFormat:@" %lu ", (unsigned long)i+1]
            attributes:@{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:9 weight:NSFontWeightRegular], NSForegroundColorAttributeName:hintColor}];
        [label appendAttributedString:[[NSAttributedString alloc] initWithString:item[@"text"]
            attributes:@{NSFontAttributeName:textFont, NSForegroundColorAttributeName:mainColor}]];
        button.attributedTitle = label;
        button.numberLabel = [[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%lu",(unsigned long)i+1]
            attributes:@{NSFontAttributeName:[NSFont monospacedDigitSystemFontOfSize:9 weight:NSFontWeightRegular],NSForegroundColorAttributeName:hintColor}];
        button.wordLabel = [[NSAttributedString alloc] initWithString:item[@"text"]
            attributes:@{NSFontAttributeName:textFont,NSForegroundColorAttributeName:mainColor}];
        NSString *code=QWCompactCode(item);
        button.codeLabel = [[NSAttributedString alloc] initWithString:code
            attributes:@{NSFontAttributeName:[NSFont monospacedSystemFontOfSize:9 weight:NSFontWeightRegular],NSForegroundColorAttributeName:hintColor}];
        NSString *fullHint=[item[@"comment"] length] ? item[@"comment"] : [@"拼音参考（多音字以实际读音为准）：" stringByAppendingString:code];
        button.toolTip = [NSString stringWithFormat:@"%@ %@%@", item[@"text"], fullHint,
            [snapshot[@"nearby"] boolValue] ? [NSString stringWithFormat:@" · %@：%@ → %@",[snapshot[@"completion"] boolValue] ? @"补全" : @"近似",snapshot[@"input"],item[@"correction"]] : @""];
        CGFloat itemWidth = ceil(MAX(button.wordLabel.size.width,button.codeLabel.size.width)) + 11;
        button.frame = NSMakeRect(nextX,1,itemWidth,28);
        nextX += itemWidth + 1;
        button.accessibilityLabel = [NSString stringWithFormat:@"%lu %@ %@", (unsigned long)i+1,item[@"text"],fullHint];
        [row addSubview:button];
        [buttons addObject:button];
    }
    CGFloat rowWidth = MAX(1,nextX-1);
    CGFloat logoRail = _logo ? 26 : 0;
    CGFloat width = MIN(MAX(140,rowWidth+8+logoRail),MIN(380,MAX(1,visible.size.width-10)));
    CGFloat height = 48;
    QWCandidateSurface *content = [[QWCandidateSurface alloc] initWithFrame:NSMakeRect(0,0,width,height)];
    content.wantsLayer = YES;
    content.layer.cornerRadius = 7;
    content.layer.masksToBounds = YES;
    if (_logo) {
        NSImageView *brand=[[NSImageView alloc] initWithFrame:NSMakeRect(4,13,22,22)];
        brand.image=_logo;
        brand.imageScaling=NSImageScaleProportionallyUpOrDown;
        brand.accessibilityLabel=@"sky五笔 Logo";
        brand.toolTip=@"sky五笔";
        [content addSubview:brand];
    }
    NSTextField *header = [NSTextField labelWithString:snapshot[@"input"] ?: @""];
    header.font = [NSFont monospacedSystemFontOfSize:10 weight:NSFontWeightMedium];
    header.textColor = NSColor.secondaryLabelColor;
    header.frame = NSMakeRect(5+logoRail,33,width-82-logoRail,13);
    header.lineBreakMode = NSLineBreakByTruncatingMiddle;
    header.toolTip = snapshot[@"input"];
    [content addSubview:header];
    NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(4+logoRail,1,width-8-logoRail,30)];
    scroll.borderType = NSNoBorder;
    scroll.drawsBackground = NO;
    scroll.hasHorizontalScroller = YES;
    scroll.scrollerStyle = NSScrollerStyleOverlay;
    scroll.hasVerticalScroller = NO;
    scroll.autohidesScrollers = YES;
    scroll.horizontalScrollElasticity = NSScrollElasticityNone;
    scroll.verticalScrollElasticity = NSScrollElasticityNone;
    row.frame = NSMakeRect(0,0,MAX(rowWidth,scroll.contentSize.width),30);
    scroll.documentView = row;
    [content addSubview:scroll];
    NSUInteger selected = [snapshot[@"highlighted"] unsignedIntegerValue];
    if (selected < buttons.count) {
        NSRect target = buttons[selected].frame;
        // For a single candidate wider than the screen, show its start; the
        // remaining full text stays available through horizontal scrolling.
        target.size.width = MIN(target.size.width,scroll.contentSize.width);
        [row scrollRectToVisible:target];
    }
    BOOL nearby=[snapshot[@"nearby"] boolValue];
    BOOL completion=[snapshot[@"completion"] boolValue];
    NSString *statusText = nearby ? (completion ? @"补全 · 选词确认" : @"近似 · 选词确认") : [NSString stringWithFormat:@"%@ · %ld  −/＝",learning ? @"学习" : @"不记",(long)[snapshot[@"page"] integerValue]+1];
    NSTextField *status = [NSTextField labelWithString:statusText];
    status.font = [NSFont systemFontOfSize:9];
    status.textColor = nearby ? NSColor.systemOrangeColor : NSColor.secondaryLabelColor;
    status.alignment = NSTextAlignmentRight;
    status.frame = NSMakeRect(width-75,33,70,13);
    status.toolTip = nearby ? (completion ? @"原编码无候选：按三键前缀补全四码五笔词，按词频排序；空格/数字/点击确认，回车输出原码，Esc取消，不学习补全码。" : @"原编码无候选：仅提示相差一次编辑的五笔词，空格/数字/点击确认；回车输出原码，Esc取消，不学习错码。") : (learning ? @"86五笔＋拼音 · 本地学习已开启 · −/＝翻页" : @"86五笔＋拼音 · 本地学习已关闭 · −/＝翻页");
    [content addSubview:status];
    _panel.contentView = content;
    [_panel setFrame:QWPanelFrameNearCaret(caret,NSMakeSize(width,height),visible) display:YES];
    [_panel orderFrontRegardless];
}
@end
