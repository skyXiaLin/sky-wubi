#import <Foundation/Foundation.h>
#include "rime_api.h"

NS_ASSUME_NONNULL_BEGIN
@interface QWEngine : NSObject
@property(nonatomic, readonly) RimeApi *api;
@property(nonatomic, readonly) NSString *userDirectory;
@property(nonatomic, readonly) NSUInteger generation;
- (BOOL)startWithSharedDirectory:(NSString *)shared userDirectory:(NSString *)user error:(NSError **)error;
- (void)stop;
- (RimeSessionId)newSessionLearning:(BOOL)learning;
- (NSDictionary *)snapshot:(RimeSessionId)session;
- (NSString *)takeCommit:(RimeSessionId)session;
- (NSArray<NSDictionary *> *)nearbyWubiForInput:(NSString *)input;
- (BOOL)clearLearning:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
