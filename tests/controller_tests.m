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
        [NSUserDefaults.standardUserDefaults removeObjectForKey:@"LocalLearning"];
        controller=nil;
        [QWSharedEngine stop];
        printf("RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed ? 1:0;
}
