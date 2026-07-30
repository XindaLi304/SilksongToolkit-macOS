#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString * const SSErrorDomain;
FOUNDATION_EXPORT NSString * const SSBackupDirectoryName;
FOUNDATION_EXPORT void SSSetEnglishLanguage(BOOL useEnglish);
FOUNDATION_EXPORT BOOL SSIsEnglishLanguage(void);
FOUNDATION_EXPORT NSString *SSL(NSString *simplifiedChinese, NSString *english);

@interface SSSaveCodec : NSObject

+ (nullable NSMutableDictionary *)decodeSaveData:(NSData *)data error:(NSError **)error;
+ (nullable NSData *)encodeSaveDictionary:(NSDictionary *)dictionary error:(NSError **)error;
+ (nullable NSString *)prettyJSONString:(NSDictionary *)dictionary error:(NSError **)error;
+ (nullable NSMutableDictionary *)parseJSONString:(NSString *)string error:(NSError **)error;

@end

@interface SSSaveStore : NSObject

+ (NSArray<NSDictionary *> *)discoverSlots:(NSError **)error;
+ (nullable NSMutableDictionary *)readSlot:(NSDictionary *)slot error:(NSError **)error;
+ (nullable NSURL *)writeDictionary:(NSDictionary *)dictionary
                              toSlot:(NSDictionary *)slot
                               error:(NSError **)error;
+ (NSArray<NSDictionary *> *)backupsForSlot:(NSDictionary *)slot;
+ (BOOL)restoreBackup:(NSDictionary *)backup
               toSlot:(NSDictionary *)slot
                error:(NSError **)error;

@end

FOUNDATION_EXPORT NSInteger SSIntegerField(NSDictionary *document, NSString *key, NSInteger fallback);
FOUNDATION_EXPORT BOOL SSSetIntegerField(NSMutableDictionary *document, NSString *key, NSInteger value, NSError **error);
FOUNDATION_EXPORT BOOL SSBooleanField(NSDictionary *document, NSString *key, BOOL fallback);
FOUNDATION_EXPORT BOOL SSSetBooleanField(NSMutableDictionary *document, NSString *key, BOOL value, NSError **error);
FOUNDATION_EXPORT NSArray<NSString *> *SSAllMapFieldNames(void);
FOUNDATION_EXPORT NSArray<NSString *> *SSAllMapPinFieldNames(void);
FOUNDATION_EXPORT NSArray<NSString *> *SSAllMapMarkerFieldNames(void);
FOUNDATION_EXPORT BOOL SSUnlockAllMaps(NSMutableDictionary *document,
                                       BOOL includePinsAndMarkers,
                                       NSError **error);
FOUNDATION_EXPORT NSArray<NSDictionary *> *SSSafeTeleportDestinations(void);
FOUNDATION_EXPORT BOOL SSTeleportToDestination(NSMutableDictionary *document,
                                               NSString *destinationIdentifier,
                                               NSError **error);
FOUNDATION_EXPORT NSArray<NSDictionary *> *SSBossPracticeDefinitions(void);
FOUNDATION_EXPORT BOOL SSPrepareBossPractice(NSMutableDictionary *document,
                                             NSString *bossIdentifier,
                                             NSError **error);
FOUNDATION_EXPORT NSArray<NSString *> *SSTraversalAbilityFieldNames(void);
FOUNDATION_EXPORT NSArray<NSString *> *SSSilkSkillFieldNames(void);
FOUNDATION_EXPORT BOOL SSUnlockAbilities(NSMutableDictionary *document,
                                         BOOL includeSilkSkills,
                                         NSUInteger * _Nullable changedCount,
                                         NSUInteger * _Nullable addedToolCount,
                                         NSError **error);
FOUNDATION_EXPORT NSInteger SSCollectableAmount(NSDictionary *document,
                                                NSString *collectableName,
                                                NSInteger fallback);
FOUNDATION_EXPORT BOOL SSSetCollectableAmount(NSMutableDictionary *document,
                                              NSString *collectableName,
                                              NSInteger amount,
                                              NSError **error);
FOUNDATION_EXPORT BOOL SSUnlockPermanentTools(NSMutableDictionary *document,
                                              NSUInteger * _Nullable changedCount,
                                              NSUInteger * _Nullable addedCount,
                                              NSError **error);
FOUNDATION_EXPORT NSArray<NSDictionary *> *SSCrestDefinitions(void);
FOUNDATION_EXPORT BOOL SSUnlockAllCrests(NSMutableDictionary *document,
                                         NSUInteger * _Nullable changedCount,
                                         NSUInteger * _Nullable addedCount,
                                         NSError **error);
FOUNDATION_EXPORT BOOL SSJSONEquivalent(id left, id right);

NS_ASSUME_NONNULL_END
