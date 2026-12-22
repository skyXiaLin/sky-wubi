#import "QWEngine.h"
static int passed=0, failed=0;
static void check(BOOL ok,NSString *name) {
    printf("%s %s\n",ok?"PASS":"FAIL",name.UTF8String); ok?passed++:failed++;
}
static NSDictionary *type(QWEngine *engine,RimeSessionId session,NSString *code) {
    engine.api->clear_composition(session); [engine takeCommit:session];
    engine.api->simulate_key_sequence(session,code.UTF8String);
    return [engine snapshot:session];
}
static NSArray *words(NSDictionary *state) { return [state[@"candidates"] valueForKey:@"text"] ?: @[]; }
int main(int argc,const char **argv) {
    @autoreleasepool {
        if (argc!=3) return 2;
        QWEngine *engine=[QWEngine new]; NSError *error=nil;
        if (![engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error]) return 2;
        RimeSessionId session=[engine newSessionLearning:NO];
        check(session!=0,@"整句测试使用不学习的隔离会话");
        if (!session) return 1;
        NSArray *samples=@[
            @[@"woxiangshiyixiapinyinlianda",@"我想试一下拼音连打"],
            @[@"bangwobazhegewenjianfageita",@"帮我把这个文件发给他"],
            @[@"qingbangwochayixiazhegewenjian",@"请帮我查一下这个文件"],
            @[@"qingbangwoquerenyixiazhegewenjian",@"请帮我确认一下这个文件"],
            @[@"zhegewenjianqingbangwochayixia",@"这个文件请帮我查一下"],
            @[@"zhegewenjianqingbangwozhuanfageita",@"这个文件请帮我转发给他"],
            @[@"womenmingtianxiawusandiankaigehui",@"我们明天下午三点开个会"],
            @[@"nihaowoxiangzixunyigewenti",@"你好我想咨询一个问题"],
            @[@"wozaishiyongrengongzhineng",@"我在使用人工智能"],
            @[@"womenyijingwanchenglezhegerenwu",@"我们已经完成了这个任务"],
            @[@"wozaijiazhunbeichifan",@"我在家准备吃饭"],
            @[@"womenmingtianyiqiqugongyuansanbu",@"我们明天一起去公园散步"],
            @[@"jintianxinqinghenhao",@"今天心情很好"],
            @[@"wo'ai'bei'jing'tian'an'men",@"我爱北京天安门"]];
        for (NSArray *sample in samples) {
            NSDictionary *state=type(engine,session,sample[0]);
            BOOL intact=[state[@"input"] isEqualToString:sample[0]] && [engine takeCommit:session].length==0;
            BOOL correct=[[words(state) firstObject] isEqualToString:sample[1]];
            engine.api->process_key(session,' ',0);
            check(intact && correct && [[engine takeCommit:session] isEqualToString:sample[1]] &&
                  [[engine snapshot:session][@"input"] length]==0,[@"完整连打并一次上屏：" stringByAppendingString:sample[1]]);
        }
        NSString *phraseFile=[NSString stringWithContentsOfFile:[@(argv[1]) stringByAppendingPathComponent:@"sky_pinyin_phrase_checks.tsv"] encoding:NSUTF8StringEncoding error:NULL];
        NSUInteger checked=0, missing=0;
        for (NSString *line in [phraseFile componentsSeparatedByString:@"\n"]) {
            if (!line.length || [line hasPrefix:@"#"]) continue;
            NSArray *fields=[line componentsSeparatedByString:@"\t"];
            if (fields.count!=2) {missing++;continue;}
            checked++;
            NSString *code=[fields[1] stringByReplacingOccurrencesOfString:@" " withString:@""];
            if (![words(type(engine,session,code)) containsObject:fields[0]]) {
                missing++; printf("MISSING %s\n",[fields[0] UTF8String]);
            }
        }
        printf("PINYIN CHUNKS %lu checked, %lu missing\n",(unsigned long)checked,(unsigned long)missing);
        check(checked>=60 && missing==0,@"全部新增口语搭配的完整拼音首页可选");
        NSString *ambiguous=@"woxiangzaiquerenyixiamingtiandehuiyi";
        NSString *intended=@"我想再确认一下明天的会议";
        NSArray *alternatives=words(type(engine,session,ambiguous));
        NSUInteger index=[alternatives indexOfObject:intended];
        check(alternatives.count>=3 && index<3 && index>0 && [NSSet setWithArray:alternatives].count==alternatives.count,@"同音歧义可选多个完整句子，首页去重且仍有分词候选");
        if (index<7) engine.api->process_key(session,(int)('1'+index),0);
        check([[engine takeCommit:session] isEqualToString:intended],@"数字键可一次提交非首选整句");
        NSDictionary *state=type(engine,session,@"qingbangwochayixiazhegewenjian");
        index=[words(state) indexOfObject:@"请帮我"];
        BOOL selected=index!=NSNotFound && engine.api->select_candidate_on_current_page(session,index);
        NSString *early=[engine takeCommit:session];
        state=[engine snapshot:session];
        check(selected && early.length==0 && [state[@"preedit"] containsString:@"请帮我"] && [state[@"input"] length]>0,@"选定句首短语后保留剩余拼音，不丢字或提前提交");
        engine.api->process_key(session,' ',0);
        check([[engine takeCommit:session] isEqualToString:@"请帮我查一下这个文件"],@"分段选词后空格提交完整句子");
        NSString *editing=@"nihaowoxiangzixunyigewenti";
        type(engine,session,editing); engine.api->process_key(session,0xff08,0);
        check([[engine snapshot:session][@"input"] isEqualToString:[editing substringToIndex:editing.length-1]],@"整句退格仅删除末尾一个编码");
        engine.api->process_key(session,'i',0); engine.api->process_key(session,' ',0);
        check([[engine takeCommit:session] isEqualToString:@"你好我想咨询一个问题"],@"整句编辑后仍能一次正确提交");
        type(engine,session,@"wozaijiazhunbeichifan");engine.api->process_key(session,',',0);
        check([[engine takeCommit:session] isEqualToString:@"我在家准备吃饭，"],@"中文标点提交完整句子并追加标点");
        type(engine,session,editing);engine.api->process_key(session,0xff0d,0);
        check([[engine takeCommit:session] isEqualToString:editing],@"整句状态回车仍输出原始拼音");
        type(engine,session,editing);engine.api->process_key(session,0xff1b,0);
        check([[engine snapshot:session][@"input"] length]==0 && [engine takeCommit:session].length==0,@"Esc取消整句，不产生文字");
        [engine stop];
        NSFileManager *fm=NSFileManager.defaultManager;
        check(![fm fileExistsAtPath:[@(argv[2]) stringByAppendingPathComponent:@"pinyin_simp.userdb"]],@"默认整句输入和分段选词不写入个人拼音库");
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error];
        session=[engine newSessionLearning:YES];
        BOOL committed=YES;
        for (int repeat=0;repeat<6;repeat++) {
            index=[words(type(engine,session,ambiguous)) indexOfObject:intended];
            if (index==NSNotFound) {committed=NO;break;}
            engine.api->select_candidate_on_current_page(session,index);
            committed &= [[engine takeCommit:session] isEqualToString:intended];
        }
        check(committed && [[words(type(engine,session,ambiguous)) firstObject] isEqualToString:intended],@"自愿开启学习后，选过的完整句子可提升到首位");
        [engine stop];
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error];
        session=[engine newSessionLearning:YES];
        check([[words(type(engine,session,ambiguous)) firstObject] isEqualToString:intended],@"重启后保留已学习的整句排序");
        [engine stop];
        printf("SENTENCE RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed?1:0;
}
