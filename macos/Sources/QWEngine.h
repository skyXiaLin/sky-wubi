#import <Foundation/Foundation.h>
#include "rime_api.h"

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, QWInputMode) {
    QWInputModeMixed = 0,
    QWInputModeWubi = 1,
    QWInputModePinyin = 2,
};
@interface QWEngine : NSObject
@property(nonatomic, readonly) RimeApi *api;
@property(nonatomic, readonly) NSString *userDirectory;
@property(nonatomic, readonly) NSUInteger generation;
- (BOOL)startWithSharedDirectory:(NSString *)shared userDirectory:(NSString *)user error:(NSError **)error;
- (void)stop;
- (RimeSessionId)newSessionLearning:(BOOL)learning;
- (RimeSessionId)newSessionMode:(QWInputMode)mode learning:(BOOL)learning;
- (BOOL)selectMode:(QWInputMode)mode learning:(BOOL)learning session:(RimeSessionId)session;
- (NSDictionary *)snapshot:(RimeSessionId)session;
- (NSString *)takeCommit:(RimeSessionId)session;
- (NSArray<NSDictionary *> *)wubiCompletionsForInput:(NSString *)input;
- (NSArray<NSDictionary *> *)nearbyWubiForInput:(NSString *)input;
- (BOOL)clearLearning:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
