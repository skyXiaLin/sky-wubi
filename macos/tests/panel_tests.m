#import <Cocoa/Cocoa.h>
#import "QWCandidatePanel.h"
static int passed=0,failed=0;
static void check(BOOL ok, NSString *name) {
    printf("%s %s\n",ok ? "PASS":"FAIL",name.UTF8String);
    ok ? passed++ : failed++;
}
static NSScrollView *candidateScroll(NSPanel *window) {
    for (NSView *view in window.contentView.subviews) if ([view isKindOfClass:NSScrollView.class]) return (NSScrollView *)view;
    return nil;
}
int main(int argc,const char **argv) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        if (argc!=2) return 2;
        NSImage *logo=[[NSImage alloc] initWithContentsOfFile:@(argv[1])];
        check(logo.isValid,@"随包Logo资源有效");
        QWCandidatePanel *panel=[[QWCandidatePanel alloc] initWithLogo:logo];
        NSArray *items=@[@{@"text":@"悄",@"comment":@"〔五笔 ni nie nieg〕"},
            @{@"text":@"你",@"comment":@"〔五笔 wq wqi wqiy〕"},
            @{@"text":@"拟",@"comment":@"〔五笔 rny rnyw〕"},
            @{@"text":@"尼",@"comment":@"〔五笔 nx nxv〕"},
            @{@"text":@"呢",@"comment":@"〔五笔 knx knxn〕"},
            @{@"text":@"泥",@"comment":@"〔五笔 inx inxn〕"},
            @{@"text":@"妳",@"comment":@"〔五笔 vqiy〕"}];
        NSDictionary *state=@{@"input":@"ni",@"candidates":items,@"highlighted":@0,@"page":@0};
        [panel showSnapshot:state caret:NSMakeRect(50,650,1,20) learning:NO];
        NSPanel *window=[panel valueForKey:@"panel"];
        NSScrollView *scroll=candidateScroll(window);
        NSArray<NSButton *> *buttons=(id)scroll.documentView.subviews;
        check(scroll!=nil && buttons.count==7,@"同一行保留全部 7 个候选");
        BOOL aligned=YES, ordered=YES, identical=YES, complete=YES;
        for (NSUInteger i=0;i<buttons.count;i++) {
            NSButton *button=buttons[i];
            aligned &= NSMinY(button.frame)==NSMinY(buttons[0].frame);
            if (i) ordered &= NSMinX(button.frame)>NSMaxX(buttons[i-1].frame);
            NSString *expected=[NSString stringWithFormat:@" %lu %@",(unsigned long)i+1,items[i][@"text"]];
            identical &= [button.attributedTitle.string isEqualToString:expected] && button.tag==(NSInteger)i
                && [button.toolTip containsString:items[i][@"comment"]];
            NSAttributedString *word=[button valueForKey:@"wordLabel"];
            NSAttributedString *code=[button valueForKey:@"codeLabel"];
            complete &= button.frame.size.width >= ceil(MAX(word.size.width,code.size.width))+11;
            complete &= word.size.height<=15 && 15+code.size.height<=button.frame.size.height;
        }
        check(aligned && ordered,@"横向同高排列且顺序不变");
        check(identical,@"序号和候选不变，完整编码保留在悬停提示");
        check(complete,@"每项按完整文字宽度布局，不截断内容");
        check(window.frame.size.height==48 && window.frame.size.width<290,@"增加Logo后高度仍48pt、宽小于290pt");
        NSImageView *brand=nil;
        for (NSView *view in window.contentView.subviews) if ([view isKindOfClass:NSImageView.class]) brand=(id)view;
        check(brand.image==logo && !brand.image.isTemplate && NSMaxX(brand.frame)<NSMinX(scroll.frame),@"彩色Logo位于候选行左侧且不覆盖文字");
        check([[buttons[0].attributedTitle attribute:NSFontAttributeName atIndex:3 effectiveRange:NULL] pointSize]==12,@"候选字体微调至12pt");
        NSArray *expectedCodes=@[@"nieg",@"wqiy",@"rnyw",@"nxv",@"knxn",@"inxn",@"vqiy"];
        BOOL codesCorrect=YES;
        for (NSUInteger i=0;i<buttons.count;i++) {
            NSAttributedString *code=[buttons[i] valueForKey:@"codeLabel"];
            codesCorrect &= [code.string isEqualToString:expectedCodes[i]] && [[code attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] pointSize]==9;
        }
        check(codesCorrect,@"每项均有9pt五笔完整编码标签，而不只显示简码");
        __block NSUInteger selected=NSNotFound;
        panel.onSelect=^(NSUInteger index){selected=index;};
        [buttons[1] performClick:nil];
        check(selected==1,@"横向候选点击仍映射到原索引");
        NSMutableArray *longItems=[NSMutableArray array];
        NSString *longText=[@"长词组" stringByPaddingToLength:90 withString:@"长词组" startingAtIndex:0];
        for (int i=0;i<7;i++) [longItems addObject:@{@"text":longText,@"comment":@"〔五笔 abcd〕"}];
        [panel showSnapshot:@{@"input":@"test",@"candidates":longItems,@"highlighted":@6,@"page":@2}
                      caret:NSMakeRect(50,650,1,20) learning:YES];
        scroll=candidateScroll(window); buttons=(id)scroll.documentView.subviews;
        check(scroll.documentView.frame.size.width>scroll.contentSize.width && scroll.hasHorizontalScroller,@"超长页横向滚动而非删词或缩字");
        check(scroll.contentView.bounds.origin.x>0 && NSIntersectsRect(buttons[6].frame,scroll.contentView.bounds),@"高亮靠后的候选时自动滚动到该候选");
        check([buttons[6].attributedTitle.string containsString:longText],@"超宽词组仍保留完整文本");
        NSScreen *screen=NSScreen.mainScreen;
        check(window.frame.size.width <= (screen ? screen.visibleFrame.size.width : 1280),@"候选窗口宽度不超出屏幕");
        check(window.frame.size.width<=380 && window.frame.size.height==48,@"长词页宽度最多380pt且不增加高度");
        [panel showSnapshot:@{@"input":@"gongshi",@"candidates":@[@{@"text":@"工事",@"comment":@""}],@"highlighted":@0,@"page":@0} caret:NSMakeRect(50,650,1,20) learning:NO];
        buttons=(id)candidateScroll(window).documentView.subviews;
        check([[[buttons[0] valueForKey:@"codeLabel"] string] isEqualToString:@"gong shi"] && [buttons[0].toolTip containsString:@"拼音参考"],@"没有五笔反查时显示本地拼音参考并说明多音字限制");
        [panel showSnapshot:@{@"input":@"lv",@"candidates":@[@{@"text":@"绿",@"comment":@""}],@"highlighted":@0,@"page":@0} caret:NSMakeRect(50,650,1,20) learning:NO];
        buttons=(id)candidateScroll(window).documentView.subviews;
        check([[[buttons[0] valueForKey:@"codeLabel"] string] isEqualToString:@"lv"],@"拼音参考保留ü区别，按输入惯例显示v");
        [panel showSnapshot:@{@"candidates":@[]} caret:NSZeroRect learning:NO];
        check(!window.visible,@"空候选时隐藏横向窗口");
        [panel showMode:@"学习已开启" caret:NSMakeRect(50,650,1,20)];
        NSTextField *mode=(id)window.contentView.subviews.firstObject;
        check(window.frame.size.width==80 && window.frame.size.height==28 && mode.font.pointSize==12,@"状态提示同步缩小至80×28pt和12pt字体");
        [panel hide];
        [panel showSnapshot:@{@"input":@"wqiz",@"candidates":@[@{@"text":@"你",@"comment":@"〔五笔 wqiy〕",@"correction":@"wqiy"}],@"highlighted":@0,@"page":@0,@"nearby":@YES} caret:NSMakeRect(50,650,1,20) learning:NO];
        BOOL badge=NO;
        for (NSView *view in window.contentView.subviews) {
            if ([view isKindOfClass:NSTextField.class]) badge |= [[(NSTextField *)view stringValue] containsString:@"近似"];
        }
        buttons=(id)candidateScroll(window).documentView.subviews;
        check(badge && [buttons[0].toolTip containsString:@"wqiz → wqiy"],@"近似候选明确标记并保留错码到正确码的提示");
        [panel showSnapshot:@{@"input":@"tht",@"candidates":@[@{@"text":@"怎么",@"comment":@"〔五笔 thtc〕",@"correction":@"thtc"}],@"highlighted":@0,@"page":@0,@"nearby":@YES,@"completion":@YES} caret:NSMakeRect(50,650,1,20) learning:NO];
        BOOL completionBadge=NO;
        for (NSView *view in window.contentView.subviews) {
            if ([view isKindOfClass:NSTextField.class]) completionBadge |= [[(NSTextField *)view stringValue] containsString:@"补全"];
        }
        buttons=(id)candidateScroll(window).documentView.subviews;
        check(completionBadge && [buttons[0].toolTip containsString:@"补全：tht → thtc"] && ![buttons[0].toolTip containsString:@"近似"],@"真实前缀补全与错码建议显示不同标签");
        [panel hide];
        NSRect visible=NSMakeRect(0,0,1200,800);
        NSRect placed=QWPanelFrameNearCaret(NSMakeRect(300,420,1,18),NSMakeSize(240,48),visible);
        check(placed.origin.x==303 && NSMaxY(placed)==418,@"候选框紧邻光标右侧及下方2pt");
        placed=QWPanelFrameNearCaret(NSMakeRect(1190,420,1,18),NSMakeSize(240,48),visible);
        check(NSMaxX(placed)<=1197,@"靠屏幕右缘时完整框留在屏内");
        placed=QWPanelFrameNearCaret(NSMakeRect(300,10,1,18),NSMakeSize(240,48),visible);
        check(placed.origin.y==30,@"屏幕底部空间不足时贴近光标上方2pt");
        placed=QWPanelFrameNearCaret(NSMakeRect(-900,400,1,18),NSMakeSize(240,48),NSMakeRect(-1200,0,1200,800));
        check(placed.origin.x==-897 && NSMaxY(placed)==398,@"支持负坐标外接显示器，不跳回主屏");
        check(QWValidCaret(NSMakeRect(0,0,0,18)) && !QWValidCaret(NSZeroRect) && !QWValidCaret(NSMakeRect(NAN,0,1,18)) && !QWValidCaret(NSMakeRect(0,0,INFINITY,18)),@"校验光标几何：允许零宽，拒绝零高及非有限值");
        printf("RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed ? 1:0;
}
