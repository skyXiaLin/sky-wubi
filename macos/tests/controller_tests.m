#import <Cocoa/Cocoa.h>
#import "QWInputController.h"
#import "QWCandidatePanel.h"

@interface QWQuietPanel : QWCandidatePanel
@end
@implementation QWQuietPanel
- (void)hide {}
- (void)showMode:(NSString *)mode caret:(NSRect)caret {}
- (void)showSnapshot:(NSDictionary *)snapshot caret:(NSRect)caret learning:(BOOL)learning {}
@end

@interface QWTestHandler : QWInputHandler
@property BOOL consent;
@property NSInteger confirmations;
@end
@implementation QWTestHandler
- (BOOL)confirmLocalLearning { self.confirmations++; return self.consent; }
@end

@interface QWMockClient : NSObject
@property(nonatomic,strong) NSMutableString *output;
@property(nonatomic,strong) NSString *marked;
@end
@implementation QWMockClient
- (instancetype)init { if ((self=[super init])) { _output=[NSMutableString new]; _marked=@""; } return self; }
- (void)insertText:(id)text replacementRange:(NSRange)range { [_output appendString:[text isKindOfClass:NSAttributedString.class] ? [text string] : text]; _marked=@""; }
- (void)setMarkedText:(id)text selectionRange:(NSRange)selection replacementRange:(NSRange)range { _marked=[text isKindOfClass:NSAttributedString.class] ? [text string] : text; }
- (NSRange)selectedRange { return NSMakeRange(_output.length,0); }
- (NSRange)markedRange { return _marked.length ? NSMakeRange(_output.length,_marked.length) : NSMakeRange(NSNotFound,0); }
- (NSDictionary *)attributesForCharacterIndex:(NSUInteger)index lineHeightRectangle:(NSRect *)rect { *rect=NSMakeRect(100,500,1,20); return @{}; }
- (NSString *)bundleIdentifier { return @"org.qingwubi.tests"; }
@end

@interface QWInputHandler (CaretTests)
- (NSRect)caretForClient:(id)sender;
- (void)selectCandidate:(NSUInteger)index;
@end
@interface QWPositionClient : QWMockClient
@property NSUInteger requestedIndex;
@property NSUInteger requestedDocumentIndex;
@property BOOL failEnd;
@property BOOL failAll;
@end
@implementation QWPositionClient
- (NSRange)selectedRange { return NSMakeRange(90000,0); }
- (NSDictionary *)attributesForCharacterIndex:(NSUInteger)index lineHeightRectangle:(NSRect *)rect {
    self.requestedIndex=index;
    *rect=(self.failAll || (self.failEnd && index!=0)) ? NSZeroRect : NSMakeRect(300+index,420,1,18);
    return @{};
}
- (NSRect)firstRectForCharacterRange:(NSRange)range actualRange:(NSRangePointer)actual {
    self.requestedDocumentIndex=range.location;
    return NSMakeRect(700,440,0,18);
}
@end

static int passed=0,failed=0;
static void check(BOOL ok,NSString *name) { printf("%s %s\n",ok ? "PASS":"FAIL",name.UTF8String); ok ? passed++:failed++; }
static NSEvent *key(NSString *text,unsigned short code,NSEventModifierFlags flags) {
    return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:flags timestamp:0 windowNumber:0 context:nil characters:text charactersIgnoringModifiers:text isARepeat:NO keyCode:code];
}
static NSEvent *shift(BOOL down) {
    return [NSEvent keyEventWithType:NSEventTypeFlagsChanged location:NSZeroPoint modifierFlags:down ? NSEventModifierFlagShift : 0 timestamp:0 windowNumber:0 context:nil characters:@"" charactersIgnoringModifiers:@"" isARepeat:NO keyCode:56];
}
static void type(QWInputHandler *controller,QWMockClient *client,NSString *text) {
    for (NSUInteger i=0;i<text.length;i++) {
        NSString *part=[text substringWithRange:NSMakeRange(i,1)];
        if (![controller handleEvent:key(part,0,0) client:client]) [client.output appendString:part];
    }
}
int main(int argc,const char **argv) {
    @autoreleasepool {
        if (argc!=3) return 2;
        [NSApplication sharedApplication];
        QWCandidatePanel *bundledPanel=[QWCandidatePanel new];
        check([[bundledPanel valueForKey:@"logo"] isValid],@"应用默认初始化可从Bundle加载新Logo");
        [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"LocalLearning"];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"InputMode"];
        QWSharedEngine=[QWEngine new];
        NSError *error;
        if (![QWSharedEngine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error]) return 1;
        QWMockClient *client=[QWMockClient new];
        QWTestHandler *controller=[QWTestHandler new];
        controller.client=client;
        check(controller!=nil,@"原生按键处理器可创建（模拟客户端，非系统端到端测试）");
        [controller setValue:[QWQuietPanel new] forKey:@"panel"];
        [controller activateServer:client];
        type(controller,client,@"nihao");
        check([client.marked isEqualToString:@"ni'hao"],@"前端显示拼音预编辑文字");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:@"你好"] && client.marked.length==0,@"前端空格提交且清除预编辑");
        [client.output setString:@""];
        type(controller,client,@"woxiangshiyixiapinyinlianda");
        check(client.output.length==0 && client.marked.length>0,@"逐键拼音连打整句时不提前上屏或被五笔切断");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:@"我想试一下拼音连打"] && client.marked.length==0,@"前端空格一次提交正确的完整句子");
        [client.output setString:@""];
        type(controller,client,@"woxiangzaiquerenyixiamingtiandehuiyi");
        [controller handleEvent:key(@"2",19,0) client:client];
        check([client.output isEqualToString:@"我想再确认一下明天的会议"] && client.marked.length==0,@"前端数字2选择第二个整句候选并一次上屏");
        [client.output setString:@""];
        type(controller,client,@"qingbangwochayixiazhegewenjian");
        RimeSessionId sentenceSession=[[controller valueForKey:@"session"] unsignedLongLongValue];
        NSDictionary *sentenceState=[QWSharedEngine snapshot:sentenceSession];
        NSUInteger prefixIndex=[[sentenceState[@"candidates"] valueForKey:@"text"] indexOfObject:@"请帮我"];
        if (prefixIndex!=NSNotFound) [controller selectCandidate:prefixIndex];
        check(prefixIndex!=NSNotFound && client.output.length==0 && [client.marked containsString:@"请帮我"],@"前端分段选词保留中文句首和未选拼音");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:@"请帮我查一下这个文件"] && client.marked.length==0,@"前端分段选词后提交整句且清除预编辑");
        [controller handleEvent:shift(YES) client:client]; [controller handleEvent:shift(NO) client:client];
        check(![controller handleEvent:key(@"a",0,0) client:client],@"轻按 Shift 后英文按键直通");
        [controller handleEvent:shift(YES) client:client]; [controller handleEvent:shift(NO) client:client];
        check([controller handleEvent:key(@"n",45,0) client:client],@"再次轻按 Shift 返回中文");
        [controller handleEvent:key(@"",53,0) client:client];
        [controller handleEvent:shift(YES) client:client];
        [controller handleEvent:key(@"A",0,NSEventModifierFlagShift) client:client];
        [controller handleEvent:shift(NO) client:client];
        [controller handleEvent:key(@"",53,0) client:client];
        type(controller,client,@"nihao");
        check([client.marked isEqualToString:@"ni'hao"],@"Shift＋字母不误切换中英文");
        [controller handleEvent:shift(YES) client:client]; [controller handleEvent:shift(NO) client:client];
        check([client.output hasSuffix:@"nihao"] && client.marked.length==0,@"中文转英文时输出原始编码");
        check(![controller handleEvent:key(@"c",8,NSEventModifierFlagCommand) client:client],@"Command 快捷键交给应用处理");
        [controller handleEvent:shift(YES) client:client]; [controller handleEvent:shift(NO) client:client];
        type(controller,client,@"wqiy");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output hasSuffix:@"你"],@"前端完整五笔编码提交");
        type(controller,client,@"nihao");
        [controller handleEvent:key(@"",53,0) client:client];
        check(client.marked.length==0,@"Esc 清除客户端预编辑");
        type(controller,client,@"nihao");
        [controller deactivateServer:client];
        check([client.output hasSuffix:@"你好"] && client.marked.length==0,@"切换应用提交未完成的候选");
        check([controller menu].numberOfItems>=6,@"设置菜单可构造");
        NSString *bundleVersion=[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        check([[[controller menu].itemArray firstObject].title hasSuffix:bundleVersion],@"输入法菜单显示安装包实际版本号");
        BOOL routed=YES;
        for (NSMenuItem *item in [controller menu].itemArray) {
            if (item.action) routed &= [QWInputController instancesRespondToSelector:item.action];
        }
        check(routed,@"系统IMK控制器实现全部菜单动作入口（防止点击无响应）");
        [controller activateServer:client];
        controller.consent=NO;
        [controller toggleLearning:nil];
        check(![NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"] && controller.confirmations==1,@"取消确认不启用学习");
        controller.consent=YES;
        [controller toggleLearning:nil];
        check([NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"] && controller.confirmations==2,@"确认后开启学习并保存偏好");
        RimeSessionId learningSession=[[controller valueForKey:@"session"] unsignedLongLongValue];
        char schema[128]={0};
        QWSharedEngine.api->get_current_schema(learningSession,schema,sizeof(schema));
        check(strcmp(schema,"qingwubi_learn")==0 && [controller menu].itemArray[2].state==NSControlStateValueOn,@"实际切换到学习方案，菜单显示勾选");
        type(controller,client,@"ceshi ");
        [controller toggleLearning:nil];
        QWSharedEngine.api->get_current_schema(learningSession,schema,sizeof(schema));
        check(strcmp(schema,"qingwubi")==0 && ![NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"] && controller.confirmations==2,@"关闭立即返回不记词模式且不再询问启用确认");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        NSArray *nearby=[controller valueForKey:@"nearby"];
        [controller handleEvent:key(@"",53,0) client:client];
        type(controller,client,@"tht");
        NSArray *completed=[controller valueForKey:@"nearby"];
        check([completed[0][@"text"] isEqualToString:@"怎么"] && [completed[0][@"completion"] boolValue] && client.output.length==0,@"tht先显示怎么的真实前缀补全，未选择不提前上屏");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:@"怎么"] && client.marked.length==0,@"tht空格提交怎么而非第");
        [client.output setString:@""];
        type(controller,client,@"tht");
        [controller handleEvent:key(@"",36,0) client:client];
        check([client.output isEqualToString:@"tht"],@"补全状态回车仍能保留原码");
        [client.output setString:@""];
        type(controller,client,@"tht");
        type(controller,client,@"c");
        check([[controller valueForKey:@"nearby"] count]==0,@"补齐thtc后恢复标准候选");
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:@"怎么"],@"thtc完整编码正常提交怎么");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        nearby=[controller valueForKey:@"nearby"];
        check(nearby.count>0 && client.output.length==0 && [client.marked isEqualToString:@"wqiz"],@"错码仅显示近似，不自动替换或提前上屏");
        NSString *firstNearby=nearby[0][@"text"];
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:firstNearby] && client.marked.length==0,@"空格显式确认近似候选后才提交");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        nearby=[controller valueForKey:@"nearby"];
        [controller handleEvent:key(@"2",19,0) client:client];
        check(nearby.count>1 && [client.output isEqualToString:nearby[1][@"text"]],@"数字2选择第二个近似候选");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        nearby=[controller valueForKey:@"nearby"];
        [controller handleEvent:key(@"",125,0) client:client];
        [controller handleEvent:key(@" ",49,0) client:client];
        check([client.output isEqualToString:nearby[1][@"text"]],@"近似候选可用下箭头移动再空格选中");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        nearby=[controller valueForKey:@"nearby"];
        [controller selectCandidate:0];
        check([client.output isEqualToString:nearby[0][@"text"]],@"鼠标候选路径也能提交近似词");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        [controller handleEvent:key(@"",53,0) client:client];
        check(client.output.length==0 && client.marked.length==0,@"Esc取消近似建议，不产生文字");
        type(controller,client,@"wqiz");
        [controller handleEvent:key(@"",36,0) client:client];
        check([client.output isEqualToString:@"wqiz"],@"近似状态回车仍输出原始错码");
        [client.output setString:@""];
        type(controller,client,@"wqiz");
        [controller deactivateServer:client];
        check([client.output isEqualToString:@"wqiz"],@"切换应用不擅自提交猜测词，只保留原码");
        [controller activateServer:client];
        type(controller,client,@"wqiz");
        [controller handleEvent:key(@"",51,0) client:client];
        check([[controller valueForKey:@"nearby"] count]==0,@"退格回到有效编码即恢复正常候选");
        [controller handleEvent:key(@"",53,0) client:client];
        type(controller,client,@"nihao");
        check([[controller valueForKey:@"nearby"] count]==0 && [client.marked isEqualToString:@"ni'hao"],@"有效拼音不被近似五笔干扰");
        [controller handleEvent:key(@"",53,0) client:client];
        QWPositionClient *position=[QWPositionClient new];
        [controller setValue:@YES forKey:@"hasMarkedText"];
        [controller setValue:@7 forKey:@"inlineCursor"];
        NSRect caret=[controller caretForClient:position];
        check(position.requestedIndex==7 && caret.origin.x==307,@"光标定位使用输入串内偏移7，不误传文档位置90000");
        position.failEnd=YES;
        caret=[controller caretForClient:position];
        check(position.requestedIndex==0 && caret.origin.x==300,@"客户端不支持末尾位置时回退到当前输入区起点");
        [controller setValue:@NO forKey:@"hasMarkedText"];
        position.failEnd=NO;
        caret=[controller caretForClient:position];
        check(position.requestedIndex==0 && caret.origin.x==300,@"没有预编辑时用索引0查询当前插入位置");
        position.failAll=YES;
        caret=[controller caretForClient:position];
        check(position.requestedDocumentIndex==90000 && caret.origin.x==700 && caret.size.width==0,@"备用范围接口使用文档索引，接受零宽光标");
        [client.output setString:@""];
        [controller selectPinyin:nil];
        RimeSessionId modeSession=[[controller valueForKey:@"session"] unsignedLongLongValue];
        QWSharedEngine.api->get_current_schema(modeSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_pinyin_only")==0 && [NSUserDefaults.standardUserDefaults integerForKey:@"InputMode"]==QWInputModePinyin,@"菜单选择纯拼音实际切换方案并保存偏好");
        NSUInteger modeChoices=0,checkedModes=0;
        for (NSMenuItem *item in [controller menu].itemArray) {
            if (item.action==@selector(selectWubi:) || item.action==@selector(selectPinyin:) || item.action==@selector(selectMixed:)) {
                modeChoices++;checkedModes+=item.state==NSControlStateValueOn;
            }
        }
        check(modeChoices==3 && checkedModes==1,@"菜单展示纯五笔纯拼音混合三个互斥选项");
        type(controller,client,@"ni ");
        check([client.output isEqualToString:@"你"],@"前端纯拼音ni空格提交你");
        type(controller,client,@"wqiz");
        check([[controller valueForKey:@"nearby"] count]==0,@"纯拼音不显示五笔错码或前缀补全");
        [controller handleEvent:key(@"",53,0) client:client];
        [controller handleEvent:shift(YES) client:client];[controller handleEvent:shift(NO) client:client];
        check(![controller handleEvent:key(@"a",0,0) client:client],@"纯拼音仍可用Shift切换英文");
        [controller handleEvent:shift(YES) client:client];[controller handleEvent:shift(NO) client:client];
        type(controller,client,@"ni ");
        check([client.output isEqualToString:@"你你"],@"Shift返回中文后仍为纯拼音");
        [controller toggleLearning:nil];
        QWSharedEngine.api->get_current_schema(modeSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_pinyin_only_learn")==0 && [NSUserDefaults.standardUserDefaults integerForKey:@"InputMode"]==QWInputModePinyin,@"开启学习时保留纯拼音模式");
        [controller selectWubi:nil];
        QWSharedEngine.api->get_current_schema(modeSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_wubi_only_learn")==0 && [NSUserDefaults.standardUserDefaults boolForKey:@"LocalLearning"],@"切换纯五笔时保留学习开关");
        [controller toggleLearning:nil];
        QWSharedEngine.api->get_current_schema(modeSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_wubi_only")==0,@"关闭学习时保留纯五笔模式");
        [controller selectPinyin:nil];
        [client.output setString:@""];
        type(controller,client,@"nihao");
        [controller selectWubi:nil];
        check([client.output isEqualToString:@"你好"] && client.marked.length==0,@"输入中切换模式先按原模式提交候选，不丢失文字");
        [client.output setString:@""];
        type(controller,client,@"ni ");
        check([client.output isEqualToString:@"悄"],@"前端纯五笔ni空格提交悄");
        type(controller,client,@"tht");
        check([[controller valueForKey:@"nearby"] count]>0,@"纯五笔保留原有真实前缀补全");
        [controller selectPinyin:nil];
        check([client.output isEqualToString:@"悄tht"] && [[controller valueForKey:@"nearby"] count]==0,@"补全中切换模式保留原码，不擅自提交猜测词");
        QWTestHandler *other=[QWTestHandler new];
        QWMockClient *otherClient=[QWMockClient new];other.client=otherClient;
        [other setValue:[QWQuietPanel new] forKey:@"panel"];
        [other activateServer:otherClient];
        RimeSessionId otherSession=[[other valueForKey:@"session"] unsignedLongLongValue];
        QWSharedEngine.api->get_current_schema(otherSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_pinyin_only")==0,@"新输入客户端恢复已保存的纯拼音选择");
        type(other,otherClient,@"nihao");
        [controller selectWubi:nil];
        [other activateServer:otherClient];
        QWSharedEngine.api->get_current_schema(otherSession,schema,sizeof(schema));
        check(strcmp(schema,"qing_wubi_only")==0 && [otherClient.output isEqualToString:@"你好"] && otherClient.marked.length==0,@"其他客户端同步模式变化前先提交自己的旧模式输入");
        [other deactivateServer:otherClient];
        [controller selectMixed:nil];
        QWSharedEngine.api->get_current_schema(modeSession,schema,sizeof(schema));
        check(strcmp(schema,"qingwubi")==0,@"菜单可切回原有混合方案");
        [NSUserDefaults.standardUserDefaults setInteger:99 forKey:@"InputMode"];
        [controller activateServer:client];
        type(controller,client,@"ni");
        check([[[QWSharedEngine snapshot:modeSession][@"candidates"] firstObject][@"text"] isEqualToString:@"悄"],@"损坏的模式偏好安全回退到混合输入");
        [controller handleEvent:key(@"",53,0) client:client];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"LocalLearning"];
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"InputMode"];
        controller=nil;
        [QWSharedEngine stop];
        printf("RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed ? 1:0;
}
