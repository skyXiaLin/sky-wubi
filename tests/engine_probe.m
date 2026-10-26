#import "QWEngine.h"
int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc < 4) { fprintf(stderr, "usage: engine_probe SHARED USER INPUT...\n"); return 2; }
        QWEngine *engine = [QWEngine new];
        NSError *error;
        if (![engine startWithSharedDirectory:@(argv[1]) userDirectory:@(argv[2]) error:&error]) {
            fprintf(stderr, "%s\n", error.localizedDescription.UTF8String); return 1;
        }
        RimeSessionId session = [engine newSessionLearning:NO];
        if (!session) { fprintf(stderr, "Failed to load schema\n"); return 1; }
        for (int i=3; i<argc; i++) {
            engine.api->clear_composition(session);
            engine.api->simulate_key_sequence(session, argv[i]);
            NSData *json = [NSJSONSerialization dataWithJSONObject:[engine snapshot:session] options:NSJSONWritingSortedKeys error:nil];
            puts([[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding].UTF8String);
        }
        [engine stop];
    }
    return 0;
}
