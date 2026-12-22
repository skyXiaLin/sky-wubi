#import "QWEngine.h"
#include <sys/stat.h>

@implementation QWEngine {
    BOOL _running;
    NSString *_sharedDirectory;
    NSDictionary<NSString *,NSArray<NSDictionary *> *> *_wubiLookup;
}
- (instancetype)init {
    if ((self = [super init])) _api = rime_get_api();
    return self;
}
- (BOOL)startWithSharedDirectory:(NSString *)shared userDirectory:(NSString *)user error:(NSError **)error {
    if (_running) return YES;
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *required in @[@"default.yaml", @"qingwubi.schema.yaml", @"qingwubi_learn.schema.yaml",
        @"qing_wubi_only.schema.yaml", @"qing_wubi_only_learn.schema.yaml",
        @"qing_pinyin_only.schema.yaml", @"qing_pinyin_only_learn.schema.yaml",
        @"wubi86.table.bin", @"wubi86.prism.bin", @"wubi86.reverse.bin", @"pinyin_simp.table.bin", @"qing_pinyin.prism.bin"]) {
        if (![fm fileExistsAtPath:[[shared stringByAppendingPathComponent:@"build"] stringByAppendingPathComponent:required]]) {
            if (error) *error = [NSError errorWithDomain:@"QingWubi" code:1 userInfo:@{NSLocalizedDescriptionKey:@"离线词库缺失，请重新安装完整安装包。"}];
            return NO;
        }
    }
    if (![fm createDirectoryAtPath:user withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions:@0700} error:error]) return NO;
    chmod(user.fileSystemRepresentation, 0700);
    _sharedDirectory = [shared copy];
    _wubiLookup=nil;
    _userDirectory = [user copy];
    RIME_STRUCT(RimeTraits, traits);
    traits.shared_data_dir = _sharedDirectory.UTF8String;
    traits.user_data_dir = _userDirectory.UTF8String;
    traits.distribution_name = "QingWubi";
    traits.distribution_code_name = "qingwubi";
    traits.distribution_version = "1.2.6";
    traits.app_name = "rime.qingwubi";
    traits.min_log_level = 3;
    traits.log_dir = ""; // No disk log; never log input or candidate text.
    static const char *modules[] = {"default", NULL};
    traits.modules = modules;
    _api->setup(&traits);
    _api->initialize(&traits);
    _running = YES;
    _generation++;
    return YES;
}
- (void)stop {
    if (_running) {
        _api->cleanup_all_sessions();
        _api->finalize();
        _running = NO;
        _generation++;
    }
}
- (RimeSessionId)newSessionLearning:(BOOL)learning {
    return [self newSessionMode:QWInputModeMixed learning:learning];
}
- (RimeSessionId)newSessionMode:(QWInputMode)mode learning:(BOOL)learning {
    if (!_running) return 0;
    RimeSessionId session = _api->create_session();
    if (session && ![self selectMode:mode learning:learning session:session]) {
        _api->destroy_session(session);
        return 0;
    }
    return session;
}
- (BOOL)selectMode:(QWInputMode)mode learning:(BOOL)learning session:(RimeSessionId)session {
    if (!_running || !session) return NO;
    NSString *schema;
    switch (mode) {
        case QWInputModeMixed: schema=learning ? @"qingwubi_learn" : @"qingwubi"; break;
        case QWInputModeWubi: schema=learning ? @"qing_wubi_only_learn" : @"qing_wubi_only"; break;
        case QWInputModePinyin: schema=learning ? @"qing_pinyin_only_learn" : @"qing_pinyin_only"; break;
        default: return NO;
    }
    return _api->select_schema(session,schema.UTF8String);
}
- (NSDictionary *)snapshot:(RimeSessionId)session {
    RIME_STRUCT(RimeContext, context);
    if (!_api->get_context(session, &context)) return @{};
    NSMutableArray *candidates = [NSMutableArray array];
    for (int i = 0; i < context.menu.num_candidates; ++i) {
        RimeCandidate candidate = context.menu.candidates[i];
        [candidates addObject:@{@"text":candidate.text ? @(candidate.text) : @"",
                               @"comment":candidate.comment ? @(candidate.comment) : @""}];
    }
    NSString *preedit = context.composition.preedit ? @(context.composition.preedit) : @"";
    // Rime offsets are UTF-8 byte offsets; AppKit expects UTF-16 offsets.
    NSUInteger bytes = MIN((NSUInteger)MAX(context.composition.cursor_pos, 0), [preedit lengthOfBytesUsingEncoding:NSUTF8StringEncoding]);
    NSString *prefix = [[NSString alloc] initWithBytes:preedit.UTF8String length:bytes encoding:NSUTF8StringEncoding];
    const char *raw = _api->get_input(session);
    NSDictionary *result = @{@"preedit":preedit, @"cursor":@(prefix ? prefix.length : preedit.length),
        @"input":raw ? @(raw) : @"", @"candidates":candidates,
        @"highlighted":@(context.menu.highlighted_candidate_index), @"page":@(context.menu.page_no),
        @"lastPage":@(context.menu.is_last_page)};
    _api->free_context(&context);
    return result;
}
- (NSString *)takeCommit:(RimeSessionId)session {
    RIME_STRUCT(RimeCommit, commit);
    if (!_api->get_commit(session, &commit)) return @"";
    NSString *result = commit.text ? @(commit.text) : @"";
    _api->free_commit(&commit);
    return result;
}
- (void)loadWubiLookup {
    if (!_wubiLookup) {
        NSMutableDictionary *index=[NSMutableDictionary dictionary];
        NSString *dictionary=[NSString stringWithContentsOfFile:[_sharedDirectory stringByAppendingPathComponent:@"wubi86.dict.yaml"] encoding:NSUTF8StringEncoding error:NULL];
        __block BOOL body=NO;
        [dictionary enumerateLinesUsingBlock:^(NSString *line,BOOL *stop) {
            if ([line isEqualToString:@"..."]) { body=YES; return; }
            if (!body || [line hasPrefix:@"#"]) return;
            NSArray *fields=[line componentsSeparatedByString:@"\t"];
            if (fields.count<3) return;
            NSString *word=fields[0],*code=fields[1];
            if (!word.length || code.length<3 || code.length>4 || [code rangeOfCharacterFromSet:
                [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxy"] invertedSet]].location!=NSNotFound) return;
            NSMutableArray *bucket=index[code];
            if (!bucket) { bucket=[NSMutableArray array]; index[code]=bucket; }
            [bucket addObject:@{@"text":word,@"code":code,@"weight":@([fields[2] doubleValue])}];
            [bucket sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b) {
                NSComparisonResult order=[b[@"weight"] compare:a[@"weight"]];
                return order==NSOrderedSame ? [a[@"text"] compare:b[@"text"]] : order;
            }];
            if (bucket.count>3) [bucket removeLastObject];
        }];
        _wubiLookup=[index copy];
    }
}
- (NSArray<NSDictionary *> *)wubiCompletionsForInput:(NSString *)input {
    // Called only after Rime returns no exact Wubi/Pinyin candidates. Search
    // true four-key prefixes before attempting substitutions or transpositions.
    if (input.length!=3 || [input rangeOfCharacterFromSet:
        [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxy"] invertedSet]].location!=NSNotFound) return @[];
    [self loadWubiLookup];
    NSMutableArray *matches=[NSMutableArray array];
    for (unichar c='a';c<='y';c++) {
        NSString *code=[input stringByAppendingFormat:@"%C",c];
        [matches addObjectsFromArray:_wubiLookup[code] ?: @[]];
    }
    [matches sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b) {
        NSComparisonResult order=[b[@"weight"] compare:a[@"weight"]];
        if (order==NSOrderedSame) order=[a[@"code"] compare:b[@"code"]];
        return order==NSOrderedSame ? [a[@"text"] compare:b[@"text"]] : order;
    }];
    NSMutableSet *seen=[NSMutableSet set];
    NSMutableArray *results=[NSMutableArray array];
    for (NSDictionary *match in matches) {
        if ([seen containsObject:match[@"text"]]) continue;
        [seen addObject:match[@"text"]];
        [results addObject:@{@"text":match[@"text"],@"comment":[NSString stringWithFormat:@"〔五笔 %@〕",match[@"code"]],@"correction":match[@"code"],@"completion":@YES}];
        if (results.count==7) break;
    }
    return results;
}
- (NSArray<NSDictionary *> *)nearbyWubiForInput:(NSString *)input {
    // One edit only, 3–5 lowercase letters; never change a valid Rime result.
    if (input.length<3 || input.length>5 || [input rangeOfCharacterFromSet:
        [[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz"] invertedSet]].location!=NSNotFound) return @[];
    [self loadWubiLookup];
    NSMutableSet<NSString *> *codes=[NSMutableSet set];
    for (NSUInteger i=0;i<input.length;i++) {
        NSMutableString *deleted=[input mutableCopy];
        [deleted deleteCharactersInRange:NSMakeRange(i,1)];
        [codes addObject:deleted];
        if (i+1<input.length) {
            NSMutableString *swapped=[input mutableCopy];
            [swapped replaceCharactersInRange:NSMakeRange(i,2) withString:[NSString stringWithFormat:@"%C%C",[input characterAtIndex:i+1],[input characterAtIndex:i]]];
            [codes addObject:swapped];
        }
        if (input.length<=4) for (unichar c='a';c<='y';c++) {
            NSMutableString *replaced=[input mutableCopy];
            [replaced replaceCharactersInRange:NSMakeRange(i,1) withString:[NSString stringWithCharacters:&c length:1]];
            [codes addObject:replaced];
        }
    }
    if (input.length==3) for (NSUInteger i=0;i<=input.length;i++) for (unichar c='a';c<='y';c++) {
        NSMutableString *inserted=[input mutableCopy];
        [inserted insertString:[NSString stringWithCharacters:&c length:1] atIndex:i];
        [codes addObject:inserted];
    }
    [codes removeObject:input];
    NSMutableArray *matches=[NSMutableArray array];
    for (NSString *code in codes) [matches addObjectsFromArray:_wubiLookup[code] ?: @[]];
    [matches sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b) {
        NSComparisonResult order=[b[@"weight"] compare:a[@"weight"]];
        if (order==NSOrderedSame) order=[a[@"code"] compare:b[@"code"]];
        return order==NSOrderedSame ? [a[@"text"] compare:b[@"text"]] : order;
    }];
    NSMutableSet *seen=[NSMutableSet set];
    NSMutableArray *results=[NSMutableArray array];
    for (NSDictionary *match in matches) {
        if ([seen containsObject:match[@"text"]]) continue;
        [seen addObject:match[@"text"]];
        [results addObject:@{@"text":match[@"text"],@"comment":[NSString stringWithFormat:@"〔五笔 %@〕",match[@"code"]],@"correction":match[@"code"]}];
        if (results.count==7) break;
    }
    return results;
}
- (BOOL)clearLearning:(NSError **)error {
    // Called only after UI confirmation. Exact app-owned DBs, never a broad path.
    NSString *shared = _sharedDirectory;
    NSString *user = _userDirectory;
    [self stop];
    BOOL success = YES;
    for (NSString *name in @[@"wubi86.userdb", @"pinyin_simp.userdb"]) {
        NSString *path = [user stringByAppendingPathComponent:name];
        if ([NSFileManager.defaultManager fileExistsAtPath:path] &&
            ![NSFileManager.defaultManager removeItemAtPath:path error:error]) success = NO;
    }
    NSError *restartError = nil;
    if (![self startWithSharedDirectory:shared userDirectory:user error:&restartError]) {
        if (error) *error = restartError;
        return NO;
    }
    return success;
}
@end
