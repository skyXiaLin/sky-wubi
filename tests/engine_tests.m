#import "QWEngine.h"
#include <sys/stat.h>
static int passed = 0, failed = 0;
static void check(BOOL condition, NSString *name) {
    printf("%s %s\n", condition ? "PASS" : "FAIL", name.UTF8String);
    condition ? passed++ : failed++;
}
static NSDictionary *type(QWEngine *engine, RimeSessionId session, const char *input) {
    engine.api->clear_composition(session);
    [engine takeCommit:session];
    engine.api->simulate_key_sequence(session,input);
    return [engine snapshot:session];
}
static NSString *first(NSDictionary *state) { return [state[@"candidates"] firstObject][@"text"] ?: @""; }
int main(int argc, const char **argv) {
    @autoreleasepool {
        umask(0077);
        if (argc != 3) return 2;
        QWEngine *engine = [QWEngine new];
        NSError *error;
        check([engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error],@"离线初始化");
        RimeSessionId session = [engine newSessionLearning:NO];
        check(session != 0,@"加载不记词模式");
        if (!session) return 1;
        CFAbsoluteTime fuzzyStart=CFAbsoluteTimeGetCurrent();
        NSArray *nearby=[engine nearbyWubiForInput:@"wqiz"];
        printf("NEARBY first lookup %.3fs\n",CFAbsoluteTimeGetCurrent()-fuzzyStart);
        check([[nearby valueForKey:@"text"] containsObject:@"你"] && nearby.count<=7,@"错一个字母wqiz提供你等最多7个近似候选");
        check([[[engine nearbyWubiForInput:@"wqyi"] valueForKey:@"text"] containsObject:@"你"],@"相邻字母颠倒wqyi可找回你");
        check([[[engine nearbyWubiForInput:@"wqiyz"] valueForKey:@"text"] containsObject:@"你"],@"多打一个字母wqiyz可找回你");
        check([[[engine nearbyWubiForInput:@"wqy"] valueForKey:@"text"] containsObject:@"你"],@"少打一个字母wqy可找回你");
        check([engine nearbyWubiForInput:@"zzzz"].count==0 && [engine nearbyWubiForInput:@"w"].count==0 && [engine nearbyWubiForInput:@"abcdef"].count==0 && [engine nearbyWubiForInput:@"https://"].count==0,@"不可靠错码、短码、长串和网址不乱猜");
        check([[nearby valueForKey:@"text"] count]==[NSSet setWithArray:[nearby valueForKey:@"text"]].count && [nearby[0][@"correction"] length]>0,@"近似候选去重且附带实际正确编码");
        NSDictionary *samples = @{@"wqiy":@"你", @"vbg":@"好", @"wqvb":@"你好", @"khlg":@"中国", @"imya":@"测试",
            @"nihao":@"你好", @"zhongguo":@"中国", @"ceshi":@"测试", @"gongzuo":@"工作", @"shurufa":@"输入法",
            @"lvse":@"绿色", @"xi'an":@"西安", @"nihaoshijie":@"你好世界", @"jisuanji":@"计算机"};
        for (NSString *code in [[samples allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
            check([first(type(engine,session,code.UTF8String)) isEqualToString:samples[code]],[@"首选词 " stringByAppendingString:code]);
        }
        NSDictionary *state = type(engine,session,"ni");
        check([first(state) isEqualToString:@"悄"],@"冲突编码 ni：86 五笔优先");
        check([state[@"candidates"][1][@"text"] isEqualToString:@"你"],@"同一页同时含拼音候选");
        state = type(engine,session,"nihao");
        check([state[@"input"] isEqualToString:@"nihao"],@"五字母拼音未被四码规则截断");
        check([state[@"candidates"][0][@"comment"] containsString:@"wqvb"],@"拼音候选提示五笔编码");
        check([engine takeCommit:session].length == 0,@"未选择候选不提前上屏");
        engine.api->process_key(session,' ',0);
        check([[engine takeCommit:session] isEqualToString:@"你好"],@"空格选中首选词");
        type(engine,session,"ni"); engine.api->process_key(session,'2',0);
        check([[engine takeCommit:session] isEqualToString:@"你"],@"数字 2 选择拼音候选");
        type(engine,session,"nihao"); engine.api->select_candidate_on_current_page(session,0);
        check([[engine takeCommit:session] isEqualToString:@"你好"],@"鼠标候选选择接口");
        type(engine,session,"nihao"); engine.api->process_key(session,0xff08,0);
        check([[engine snapshot:session][@"input"] isEqualToString:@"niha"],@"退格删除一个编码");
        engine.api->process_key(session,0xff1b,0);
        check([[engine snapshot:session][@"input"] length] == 0 && [engine takeCommit:session].length == 0,@"Esc 取消且不提交文字");
        type(engine,session,"nihao"); engine.api->process_key(session,0xff0d,0);
        check([[engine takeCommit:session] isEqualToString:@"nihao"],@"回车输出原编码");
        type(engine,session,"ni"); engine.api->process_key(session,'=',0);
        check([[engine snapshot:session][@"page"] intValue] == 1,@"等号向后翻页");
        engine.api->process_key(session,'-',0);
        check([[engine snapshot:session][@"page"] intValue] == 0,@"减号向前翻页");
        type(engine,session,"ni"); engine.api->process_key(session,0xff54,0);
        check([[engine snapshot:session][@"highlighted"] intValue] == 1,@"下箭头移动候选");
        engine.api->process_key(session,' ',0);
        check([[engine takeCommit:session] isEqualToString:@"你"],@"空格提交高亮候选");
        type(engine,session,""); engine.api->process_key(session,',',0);
        check([[engine takeCommit:session] isEqualToString:@"，"],@"中文逗号");
        engine.api->process_key(session,'\\',0);
        check([[engine takeCommit:session] isEqualToString:@"、"],@"反斜杠输入中文顿号");
        type(engine,session,"nihao"); engine.api->commit_composition(session);
        check([[engine takeCommit:session] isEqualToString:@"你好"],@"失去焦点时提交当前候选");
        state = type(engine,session,"ni");
        NSArray *texts = [state[@"candidates"] valueForKey:@"text"];
        check([NSSet setWithArray:texts].count == texts.count,@"候选词去重");
        for (int i=0; i<25; i++) { type(engine,session,"ceshi{space}"); [engine takeCommit:session]; }
        [engine stop];
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *user = @(argv[2]);
        check(![fm fileExistsAtPath:[user stringByAppendingPathComponent:@"pinyin_simp.userdb"]] &&
              ![fm fileExistsAtPath:[user stringByAppendingPathComponent:@"wubi86.userdb"]],@"默认模式实际提交后仍不创建学习数据库");
        struct stat st;
        stat(user.fileSystemRepresentation,&st);
        check((st.st_mode & 0777) == 0700,@"用户数据目录仅当前账户可访问");
        check([engine startWithSharedDirectory:@(argv[1]) userDirectory:user error:&error],@"停止后可重新初始化");
        session = [engine newSessionLearning:YES];
        check(session != 0,@"加载本地学习模式");
        state=type(engine,session,"shishi");
        NSString *learnedWord=state[@"candidates"][1][@"text"];
        BOOL committed=YES;
        for (int repeat=0; repeat<12; repeat++) {
            state=type(engine,session,"shishi");
            NSArray *words=[state[@"candidates"] valueForKey:@"text"];
            NSUInteger index=[words indexOfObject:learnedWord];
            if (index!=NSNotFound) engine.api->select_candidate_on_current_page(session,index);
            committed &= [[engine takeCommit:session] isEqualToString:learnedWord];
        }
        check(committed,@"学习测试每次确实提交完整同音词而非部分音节");
        check([first(type(engine,session,"shishi")) isEqualToString:learnedWord],@"反复选中非首选拼音词后提升到首位");
        [engine stop];
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:user error:&error];
        session=[engine newSessionLearning:YES];
        check([first(type(engine,session,"shishi")) isEqualToString:learnedWord],@"重启引擎后仍保留已学习词的排序");
        for (int i=0; i<3; i++) { type(engine,session,"ceshi{space}"); [engine takeCommit:session]; }
        type(engine,session,"wqiy{space}"); [engine takeCommit:session];
        [engine stop];
        check([fm fileExistsAtPath:[user stringByAppendingPathComponent:@"pinyin_simp.userdb"]],@"显式启用后生成本地拼音学习数据库");
        check([fm fileExistsAtPath:[user stringByAppendingPathComponent:@"wubi86.userdb"]],@"显式启用后生成本地五笔学习数据库");
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:user error:&error];
        check([engine clearLearning:&error],@"关闭引擎后安全清除学习数据库并重启");
        session = [engine newSessionLearning:NO];
        check([first(type(engine,session,"nihao")) isEqualToString:@"你好"],@"清除后仍能正常输入");
        [engine stop];
        check(![fm fileExistsAtPath:[user stringByAppendingPathComponent:@"pinyin_simp.userdb"]] &&
              ![fm fileExistsAtPath:[user stringByAppendingPathComponent:@"wubi86.userdb"]],@"清除后两个学习库均已移除");
        printf("RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed ? 1 : 0;
}
