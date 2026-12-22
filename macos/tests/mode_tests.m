#import "QWEngine.h"
static int passed=0,failed=0;
static void check(BOOL ok,NSString *name) {
    printf("%s %s\n",ok?"PASS":"FAIL",name.UTF8String); ok?passed++:failed++;
}
static NSArray *type(QWEngine *engine,RimeSessionId session,const char *code) {
    engine.api->clear_composition(session); [engine takeCommit:session];
    engine.api->simulate_key_sequence(session,code);
    return [[engine snapshot:session][@"candidates"] valueForKey:@"text"] ?: @[];
}
static NSString *schema(QWEngine *engine,RimeSessionId session) {
    char buffer[128]={0};engine.api->get_current_schema(session,buffer,sizeof(buffer));return @(buffer);
}
int main(int argc,const char **argv) {
    @autoreleasepool {
        if (argc!=3) return 2;
        QWEngine *engine=[QWEngine new];NSError *error=nil;
        if (![engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error]) return 2;
        for (NSNumber *value in @[@(QWInputModeMixed),@(QWInputModeWubi),@(QWInputModePinyin)]) {
            QWInputMode mode=value.integerValue;
            RimeSessionId session=[engine newSessionMode:mode learning:NO];
            check(session!=0,[NSString stringWithFormat:@"输入模式%ld可独立创建不学习会话",(long)mode]);
            if (!session) continue;
            NSArray *candidates=type(engine,session,"ni");
            if (mode==QWInputModeWubi) {
                check([candidates.firstObject isEqualToString:@"悄"] && ![candidates containsObject:@"你"],@"纯五笔ni只有五笔候选，不混入拼音你");
                check(![type(engine,session,"nihao") containsObject:@"你好"],@"纯五笔不把完整拼音翻译成你好");
                check([type(engine,session,"watc") containsObject:@"人工智能"],@"纯五笔保留现代词组四码");
            } else if (mode==QWInputModePinyin) {
                check([candidates.firstObject isEqualToString:@"你"] && ![candidates containsObject:@"悄"],@"纯拼音ni首选你，不混入五笔悄");
                check([type(engine,session,"dian").firstObject isEqualToString:@"点"],@"纯拼音dian首选点，不被五笔耟抢占");
                check(![type(engine,session,"watc") containsObject:@"人工智能"],@"纯拼音不把五笔码翻译成人工智能");
            } else {
                check([candidates.firstObject isEqualToString:@"悄"] && [candidates containsObject:@"你"],@"混合模式保留原有五笔优先及拼音候选");
            }
            if (mode!=QWInputModeWubi) {
                check([type(engine,session,"woxiangshiyixiapinyinlianda").firstObject isEqualToString:@"我想试一下拼音连打"],@"拼音及混合模式均保留整句首选");
                engine.api->process_key(session,' ',0);
                check([[engine takeCommit:session] isEqualToString:@"我想试一下拼音连打"],@"整句空格一次完整提交");
            }
            NSString *before=schema(engine,session);
            check(![engine selectMode:(QWInputMode)99 learning:NO session:session] && [schema(engine,session) isEqualToString:before],@"非法模式拒绝且不改变当前方案");
            engine.api->destroy_session(session);
        }
        [engine stop];
        NSFileManager *fm=NSFileManager.defaultManager;
        check(![fm fileExistsAtPath:[@(argv[2]) stringByAppendingPathComponent:@"wubi86.userdb"]] &&
              ![fm fileExistsAtPath:[@(argv[2]) stringByAppendingPathComponent:@"pinyin_simp.userdb"]],@"三种默认模式输入后均不创建学习数据库");
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error];
        RimeSessionId session=[engine newSessionMode:QWInputModePinyin learning:YES];
        check([schema(engine,session) isEqualToString:@"qing_pinyin_only_learn"],@"纯拼音学习方案可选");
        type(engine,session,"nihao");engine.api->process_key(session,' ',0);[engine takeCommit:session];
        [engine stop];
        check([fm fileExistsAtPath:[@(argv[2]) stringByAppendingPathComponent:@"pinyin_simp.userdb"]] &&
              ![fm fileExistsAtPath:[@(argv[2]) stringByAppendingPathComponent:@"wubi86.userdb"]],@"纯拼音学习仅创建拼音学习库");
        [engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error];
        session=[engine newSessionMode:QWInputModeWubi learning:YES];
        check([schema(engine,session) isEqualToString:@"qing_wubi_only_learn"],@"纯五笔学习方案可选");
        check([type(engine,session,"wqiy").firstObject isEqualToString:@"你"],@"纯五笔学习方案仍能正常输入");
        engine.api->process_key(session,' ',0);[engine takeCommit:session];
        check([engine selectMode:QWInputModeMixed learning:YES session:session] && [schema(engine,session) isEqualToString:@"qingwubi_learn"],@"同一会话切换回混合模式时保留学习开关");
        check([engine selectMode:QWInputModePinyin learning:NO session:session] && [schema(engine,session) isEqualToString:@"qing_pinyin_only"],@"切换到纯拼音不学习方案");
        [engine stop];
        printf("MODE RESULT %d passed, %d failed\n",passed,failed);
    }
    return failed?1:0;
}
