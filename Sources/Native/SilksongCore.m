#import "SilksongCore.h"
#import <CommonCrypto/CommonCryptor.h>
#import <math.h>

NSString * const SSErrorDomain = @"local.xindali.silksong-trainer";
NSString * const SSBackupDirectoryName = @"SilksongTrainerBackups";
static BOOL SSUseEnglishLanguage = NO;

void SSSetEnglishLanguage(BOOL useEnglish) {
    SSUseEnglishLanguage = useEnglish;
}

BOOL SSIsEnglishLanguage(void) {
    return SSUseEnglishLanguage;
}

NSString *SSL(NSString *simplifiedChinese, NSString *english) {
    return SSUseEnglishLanguage ? english : simplifiedChinese;
}

static const uint8_t kBinaryFormatterHeader[] = {
    0, 1, 0, 0, 0, 255, 255, 255, 255, 1, 0,
    0, 0, 0, 0, 0, 0, 6, 1, 0, 0, 0
};
static NSString * const kAESKey = @"UKu52ePUBwetZ9wNX88o54dnfKRu0T1l";

typedef NS_ENUM(NSInteger, SSErrorCode) {
    SSErrorInvalidFile = 1,
    SSErrorInvalidHeader,
    SSErrorInvalidLength,
    SSErrorInvalidTrailer,
    SSErrorInvalidBase64,
    SSErrorCryptography,
    SSErrorInvalidJSON,
    SSErrorNoSaves,
    SSErrorInvalidPlayerData,
    SSErrorVerification,
    SSErrorNoBackup
};

static NSError *SSError(SSErrorCode code, NSString *message) {
    return [NSError errorWithDomain:SSErrorDomain
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

static BOOL SSNumberIsFloating(NSNumber *number) {
    const char *type = number.objCType;
    return strcmp(type, @encode(float)) == 0 ||
           strcmp(type, @encode(double)) == 0 ||
           [number isKindOfClass:NSClassFromString(@"NSDecimalNumber")];
}

BOOL SSJSONEquivalent(id left, id right) {
    if (left == right) return YES;
    if (!left || !right) return NO;
    if ([left isKindOfClass:[NSDictionary class]] && [right isKindOfClass:[NSDictionary class]]) {
        NSDictionary *leftDictionary = left;
        NSDictionary *rightDictionary = right;
        if (leftDictionary.count != rightDictionary.count) return NO;
        for (id key in leftDictionary) {
            if (!rightDictionary[key] || !SSJSONEquivalent(leftDictionary[key], rightDictionary[key])) return NO;
        }
        return YES;
    }
    if ([left isKindOfClass:[NSArray class]] && [right isKindOfClass:[NSArray class]]) {
        NSArray *leftArray = left;
        NSArray *rightArray = right;
        if (leftArray.count != rightArray.count) return NO;
        for (NSUInteger index = 0; index < leftArray.count; index++) {
            if (!SSJSONEquivalent(leftArray[index], rightArray[index])) return NO;
        }
        return YES;
    }
    if ([left isKindOfClass:[NSNumber class]] && [right isKindOfClass:[NSNumber class]]) {
        NSNumber *leftNumber = left;
        NSNumber *rightNumber = right;
        if (CFGetTypeID((__bridge CFTypeRef)leftNumber) == CFBooleanGetTypeID() ||
            CFGetTypeID((__bridge CFTypeRef)rightNumber) == CFBooleanGetTypeID()) {
            return CFGetTypeID((__bridge CFTypeRef)leftNumber) == CFGetTypeID((__bridge CFTypeRef)rightNumber) &&
                   leftNumber.boolValue == rightNumber.boolValue;
        }
        if (!SSNumberIsFloating(leftNumber) && !SSNumberIsFloating(rightNumber)) {
            return leftNumber.longLongValue == rightNumber.longLongValue;
        }
        double a = leftNumber.doubleValue;
        double b = rightNumber.doubleValue;
        double scale = fmax(1.0, fmax(fabs(a), fabs(b)));
        return isfinite(a) && isfinite(b) && fabs(a - b) <= scale * 1e-12;
    }
    return [left isEqual:right];
}

static NSData * _Nullable SSCrypt(NSData *input, CCOperation operation, NSError **error) {
    NSData *key = [kAESKey dataUsingEncoding:NSUTF8StringEncoding];
    NSMutableData *output = [NSMutableData dataWithLength:input.length + kCCBlockSizeAES128];
    size_t moved = 0;
    CCCryptorStatus status = CCCrypt(operation,
                                     kCCAlgorithmAES,
                                     kCCOptionECBMode | kCCOptionPKCS7Padding,
                                     key.bytes,
                                     kCCKeySizeAES256,
                                     NULL,
                                     input.bytes,
                                     input.length,
                                     output.mutableBytes,
                                     output.length,
                                     &moved);
    if (status != kCCSuccess) {
        if (error) *error = SSError(SSErrorCryptography,
                                    [NSString stringWithFormat:
                                        SSL(@"AES 操作失败（CommonCrypto 状态 %d）。",
                                            @"AES operation failed (CommonCrypto status %d)."),
                                        status]);
        return nil;
    }
    output.length = moved;
    return output;
}

@implementation SSSaveCodec

+ (NSMutableDictionary *)decodeSaveData:(NSData *)data error:(NSError **)error {
    const NSUInteger headerLength = sizeof(kBinaryFormatterHeader);
    if (data.length <= headerLength + 2) {
        if (error) *error = SSError(SSErrorInvalidFile,
                                    SSL(@"存档文件太短。", @"The save file is too short."));
        return nil;
    }
    if (memcmp(data.bytes, kBinaryFormatterHeader, headerLength) != 0) {
        if (error) *error = SSError(SSErrorInvalidHeader,
                                    SSL(@"不是受支持的 Silksong 存档（BinaryFormatter 头不匹配）。",
                                        @"This is not a supported Silksong save (BinaryFormatter header mismatch)."));
        return nil;
    }

    const uint8_t *bytes = data.bytes;
    if (bytes[data.length - 1] != 11) {
        if (error) *error = SSError(SSErrorInvalidTrailer,
                                    SSL(@"存档结尾标记损坏。", @"The save trailer is damaged."));
        return nil;
    }

    NSUInteger offset = headerLength;
    NSUInteger declaredLength = 0;
    NSUInteger shift = 0;
    BOOL finished = NO;
    for (NSUInteger index = 0; index < 5 && offset + index < data.length - 1; index++) {
        uint8_t byte = bytes[offset + index];
        declaredLength |= ((NSUInteger)(byte & 0x7f)) << shift;
        if ((byte & 0x80) == 0) {
            offset += index + 1;
            finished = YES;
            break;
        }
        shift += 7;
    }
    if (!finished) {
        if (error) *error = SSError(SSErrorInvalidLength,
                                    SSL(@"存档长度前缀损坏。", @"The save length prefix is damaged."));
        return nil;
    }

    NSUInteger actualLength = data.length - 1 - offset;
    if (actualLength != declaredLength) {
        if (error) *error = SSError(SSErrorInvalidLength,
                                    [NSString stringWithFormat:
                                     SSL(@"存档长度不一致（声明 %lu，实际 %lu）。",
                                         @"Save length mismatch (declared %lu, actual %lu)."),
                                     (unsigned long)declaredLength, (unsigned long)actualLength]);
        return nil;
    }

    NSData *base64 = [data subdataWithRange:NSMakeRange(offset, actualLength)];
    NSData *encrypted = [[NSData alloc] initWithBase64EncodedData:base64 options:0];
    if (!encrypted) {
        if (error) *error = SSError(SSErrorInvalidBase64,
                                    SSL(@"存档中的 Base64 数据无效。", @"The save contains invalid Base64 data."));
        return nil;
    }

    NSData *decrypted = SSCrypt(encrypted, kCCDecrypt, error);
    if (!decrypted) return nil;

    id object = [NSJSONSerialization JSONObjectWithData:decrypted
                                                 options:NSJSONReadingMutableContainers
                                                   error:error];
    if (![object isKindOfClass:[NSMutableDictionary class]]) {
        if (error && !*error) {
            *error = SSError(SSErrorInvalidJSON,
                             SSL(@"解密后的存档不是有效 JSON 对象。",
                                 @"The decrypted save is not a valid JSON object."));
        }
        return nil;
    }
    return object;
}

+ (NSData *)encodeSaveDictionary:(NSDictionary *)dictionary error:(NSError **)error {
    if (![NSJSONSerialization isValidJSONObject:dictionary]) {
        if (error) *error = SSError(SSErrorInvalidJSON,
                                    SSL(@"要写入的内容不是有效 JSON 对象。",
                                        @"The content to write is not a valid JSON object."));
        return nil;
    }
    NSData *json = [NSJSONSerialization dataWithJSONObject:dictionary options:0 error:error];
    if (!json) return nil;
    NSData *encrypted = SSCrypt(json, kCCEncrypt, error);
    if (!encrypted) return nil;
    NSData *base64 = [encrypted base64EncodedDataWithOptions:0];

    NSMutableData *output = [NSMutableData data];
    [output appendBytes:kBinaryFormatterHeader length:sizeof(kBinaryFormatterHeader)];
    NSUInteger remaining = base64.length;
    do {
        uint8_t byte = (uint8_t)(remaining & 0x7f);
        remaining >>= 7;
        if (remaining != 0) byte |= 0x80;
        [output appendBytes:&byte length:1];
    } while (remaining != 0);
    [output appendData:base64];
    uint8_t trailer = 11;
    [output appendBytes:&trailer length:1];
    return output;
}

+ (NSString *)prettyJSONString:(NSDictionary *)dictionary error:(NSError **)error {
    NSData *data = [NSJSONSerialization dataWithJSONObject:dictionary
                                                   options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys | NSJSONWritingWithoutEscapingSlashes
                                                     error:error];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
}

+ (NSMutableDictionary *)parseJSONString:(NSString *)string error:(NSError **)error {
    NSData *data = [string dataUsingEncoding:NSUTF8StringEncoding];
    id object = data ? [NSJSONSerialization JSONObjectWithData:data
                                                       options:NSJSONReadingMutableContainers
                                                         error:error] : nil;
    if (![object isKindOfClass:[NSMutableDictionary class]]) {
        if (error && !*error) {
            *error = SSError(SSErrorInvalidJSON,
                             SSL(@"高级编辑器中的内容不是有效 JSON 对象。",
                                 @"The advanced editor does not contain a valid JSON object."));
        }
        return nil;
    }
    return object;
}

@end

static NSArray<NSURL *> *SSCandidateRoots(void) {
    NSString *support = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory,
                                                             NSUserDomainMask,
                                                             YES).firstObject;
    if (!support) return @[];
    NSFileManager *manager = NSFileManager.defaultManager;
    NSMutableArray<NSURL *> *roots = [NSMutableArray arrayWithArray:@[
        [NSURL fileURLWithPath:[support stringByAppendingPathComponent:@"unity.Team-Cherry.Silksong"] isDirectory:YES],
        [NSURL fileURLWithPath:[support stringByAppendingPathComponent:@"unity.Team Cherry.Hollow Knight Silksong"] isDirectory:YES],
        [NSURL fileURLWithPath:[support stringByAppendingPathComponent:@"Team Cherry/Hollow Knight Silksong"] isDirectory:YES]
    ]];
    for (NSString *name in [manager contentsOfDirectoryAtPath:support error:nil] ?: @[]) {
        if ([name rangeOfString:@"silksong" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [roots addObject:[NSURL fileURLWithPath:[support stringByAppendingPathComponent:name] isDirectory:YES]];
        }
    }
    return roots;
}

@implementation SSSaveStore

+ (NSArray<NSDictionary *> *)discoverSlots:(NSError **)error {
    NSFileManager *manager = NSFileManager.defaultManager;
    NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:@"^user([1-9][0-9]*)\\.dat$"
                                                                              options:0
                                                                                error:nil];
    NSMutableArray<NSDictionary *> *slots = [NSMutableArray array];
    NSMutableSet<NSString *> *seenRoots = [NSMutableSet set];
    NSMutableSet<NSString *> *seenFiles = [NSMutableSet set];

    for (NSURL *root in SSCandidateRoots()) {
        NSString *canonical = root.URLByStandardizingPath.path;
        if ([seenRoots containsObject:canonical]) continue;
        [seenRoots addObject:canonical];
        BOOL isDirectory = NO;
        if (![manager fileExistsAtPath:root.path isDirectory:&isDirectory] || !isDirectory) continue;

        NSMutableArray<NSURL *> *directories = [NSMutableArray arrayWithObject:root];
        NSArray<NSURL *> *children = [manager contentsOfDirectoryAtURL:root
                                           includingPropertiesForKeys:@[NSURLIsDirectoryKey]
                                                              options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                error:nil] ?: @[];
        for (NSURL *child in children) {
            NSNumber *childIsDirectory = nil;
            [child getResourceValue:&childIsDirectory forKey:NSURLIsDirectoryKey error:nil];
            if (childIsDirectory.boolValue) [directories addObject:child];
        }

        for (NSURL *directory in directories) {
            NSArray<NSURL *> *files = [manager contentsOfDirectoryAtURL:directory
                                             includingPropertiesForKeys:nil
                                                                options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                  error:nil] ?: @[];
            for (NSURL *file in files) {
                NSString *name = file.lastPathComponent;
                NSTextCheckingResult *match = [pattern firstMatchInString:name options:0 range:NSMakeRange(0, name.length)];
                if (!match || [seenFiles containsObject:file.path]) continue;
                [seenFiles addObject:file.path];
                NSInteger slot = [[name substringWithRange:[match rangeAtIndex:1]] integerValue];
                NSString *account = [directory isEqual:root]
                    ? SSL(@"本地", @"Local")
                    : directory.lastPathComponent;
                [slots addObject:@{
                    @"url": file,
                    @"slot": @(slot),
                    @"account": account,
                    @"displayName": [NSString stringWithFormat:
                        SSL(@"存档 %ld · 账户 %@", @"Save %ld · Account %@"),
                        (long)slot, account]
                }];
            }
        }
    }

    [slots sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        NSComparisonResult accountOrder = [left[@"account"] localizedStandardCompare:right[@"account"]];
        if (accountOrder != NSOrderedSame) return accountOrder;
        return [left[@"slot"] compare:right[@"slot"]];
    }];
    if (slots.count == 0 && error) {
        *error = SSError(SSErrorNoSaves,
                         SSL(@"没有找到 Silksong 存档。请至少在游戏里创建一次存档。",
                             @"No Silksong save was found. Create at least one save in the game first."));
    }
    return slots;
}

+ (NSMutableDictionary *)readSlot:(NSDictionary *)slot error:(NSError **)error {
    NSURL *url = slot[@"url"];
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:error];
    return data ? [SSSaveCodec decodeSaveData:data error:error] : nil;
}

+ (NSURL *)writeDictionary:(NSDictionary *)dictionary toSlot:(NSDictionary *)slot error:(NSError **)error {
    NSURL *saveURL = slot[@"url"];
    NSFileManager *manager = NSFileManager.defaultManager;
    NSData *encoded = [SSSaveCodec encodeSaveDictionary:dictionary error:error];
    if (!encoded) return nil;

    NSMutableDictionary *preflight = [SSSaveCodec decodeSaveData:encoded error:error];
    if (!preflight || !SSJSONEquivalent(preflight, dictionary)) {
        if (error && !*error) {
            *error = SSError(SSErrorVerification,
                             SSL(@"写入前回读校验失败。", @"Pre-write read-back verification failed."));
        }
        return nil;
    }

    NSURL *backupDirectory = [[saveURL URLByDeletingLastPathComponent]
                              URLByAppendingPathComponent:SSBackupDirectoryName isDirectory:YES];
    if (![manager createDirectoryAtURL:backupDirectory
            withIntermediateDirectories:YES
                             attributes:nil
                                  error:error]) return nil;

    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    formatter.dateFormat = @"yyyyMMdd-HHmmss-SSS";
    NSString *backupName = [NSString stringWithFormat:@"%@.%@.bak",
                            saveURL.lastPathComponent, [formatter stringFromDate:NSDate.date]];
    NSURL *backupURL = [backupDirectory URLByAppendingPathComponent:backupName];
    if (![manager copyItemAtURL:saveURL toURL:backupURL error:error]) return nil;

    NSURL *temporaryURL = [[saveURL URLByDeletingLastPathComponent]
                           URLByAppendingPathComponent:[NSString stringWithFormat:@".silksong-trainer-%@.tmp", NSUUID.UUID.UUIDString]];
    if (![encoded writeToURL:temporaryURL options:NSDataWritingAtomic error:error]) return nil;

    NSURL *resultingURL = nil;
    BOOL replaced = [manager replaceItemAtURL:saveURL
                                withItemAtURL:temporaryURL
                               backupItemName:nil
                                      options:NSFileManagerItemReplacementUsingNewMetadataOnly
                             resultingItemURL:&resultingURL
                                        error:error];
    if (!replaced) {
        [manager removeItemAtURL:temporaryURL error:nil];
        return nil;
    }

    NSData *written = [NSData dataWithContentsOfURL:saveURL options:0 error:error];
    NSMutableDictionary *verified = written ? [SSSaveCodec decodeSaveData:written error:error] : nil;
    if (!verified || !SSJSONEquivalent(verified, dictionary)) {
        [manager removeItemAtURL:saveURL error:nil];
        [manager copyItemAtURL:backupURL toURL:saveURL error:nil];
        if (error && !*error) {
            *error = SSError(SSErrorVerification,
                             SSL(@"写入后回读校验失败，已恢复原存档。",
                                 @"Post-write read-back verification failed; the original save was restored."));
        }
        return nil;
    }

    NSArray<NSDictionary *> *backups = [self backupsForSlot:slot];
    if (backups.count > 20) {
        for (NSDictionary *old in [backups subarrayWithRange:NSMakeRange(20, backups.count - 20)]) {
            [manager removeItemAtURL:old[@"url"] error:nil];
        }
    }
    return backupURL;
}

+ (NSArray<NSDictionary *> *)backupsForSlot:(NSDictionary *)slot {
    NSURL *saveURL = slot[@"url"];
    NSURL *directory = [[saveURL URLByDeletingLastPathComponent]
                        URLByAppendingPathComponent:SSBackupDirectoryName isDirectory:YES];
    NSString *prefix = [saveURL.lastPathComponent stringByAppendingString:@"."];
    NSFileManager *manager = NSFileManager.defaultManager;
    NSArray<NSURL *> *files = [manager contentsOfDirectoryAtURL:directory
                                     includingPropertiesForKeys:@[NSURLContentModificationDateKey]
                                                        options:NSDirectoryEnumerationSkipsHiddenFiles
                                                          error:nil] ?: @[];
    NSMutableArray<NSDictionary *> *result = [NSMutableArray array];
    for (NSURL *file in files) {
        if (![file.lastPathComponent hasPrefix:prefix] || ![file.pathExtension isEqualToString:@"bak"]) continue;
        NSDate *date = nil;
        [file getResourceValue:&date forKey:NSURLContentModificationDateKey error:nil];
        [result addObject:@{@"url": file, @"date": date ?: NSDate.distantPast}];
    }
    [result sortUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        return [right[@"date"] compare:left[@"date"]];
    }];
    return result;
}

+ (BOOL)restoreBackup:(NSDictionary *)backup toSlot:(NSDictionary *)slot error:(NSError **)error {
    NSURL *backupURL = backup[@"url"];
    NSURL *saveURL = slot[@"url"];
    NSData *backupData = [NSData dataWithContentsOfURL:backupURL options:0 error:error];
    if (!backupData || ![SSSaveCodec decodeSaveData:backupData error:error]) return NO;

    NSURL *safetyURL = [[saveURL URLByDeletingLastPathComponent]
                        URLByAppendingPathComponent:[NSString stringWithFormat:@"%@.before-restore-%@.bak",
                                                        saveURL.lastPathComponent, NSUUID.UUID.UUIDString]];
    NSFileManager *manager = NSFileManager.defaultManager;
    if (![manager copyItemAtURL:saveURL toURL:safetyURL error:error]) return NO;
    if (![backupData writeToURL:saveURL options:NSDataWritingAtomic error:error]) return NO;
    NSData *written = [NSData dataWithContentsOfURL:saveURL options:0 error:error];
    return written && [SSSaveCodec decodeSaveData:written error:error] != nil;
}

@end

NSInteger SSIntegerField(NSDictionary *document, NSString *key, NSInteger fallback) {
    NSDictionary *playerData = document[@"playerData"];
    id value = [playerData isKindOfClass:[NSDictionary class]] ? playerData[key] : nil;
    return [value respondsToSelector:@selector(integerValue)] ? [value integerValue] : fallback;
}

BOOL SSSetIntegerField(NSMutableDictionary *document, NSString *key, NSInteger value, NSError **error) {
    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }
    playerData[key] = @(value);
    return YES;
}

BOOL SSBooleanField(NSDictionary *document, NSString *key, BOOL fallback) {
    NSDictionary *playerData = document[@"playerData"];
    id value = [playerData isKindOfClass:[NSDictionary class]] ? playerData[key] : nil;
    if (![value isKindOfClass:[NSNumber class]] ||
        CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID()) return fallback;
    return [value boolValue];
}

BOOL SSSetBooleanField(NSMutableDictionary *document, NSString *key, BOOL value, NSError **error) {
    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }
    id existing = playerData[key];
    if (![existing isKindOfClass:[NSNumber class]] ||
        CFGetTypeID((__bridge CFTypeRef)existing) != CFBooleanGetTypeID()) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    [NSString stringWithFormat:
                                        SSL(@"布尔字段 %@ 不存在或不是布尔值。",
                                            @"Boolean field %@ is missing or is not a Boolean."),
                                        key]);
        return NO;
    }
    playerData[key] = @(value);
    return YES;
}

NSArray<NSString *> *SSAllMapFieldNames(void) {
    static NSArray<NSString *> *fields;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fields = @[
            @"mapAllRooms",
            @"HasMossGrottoMap", @"HasWildsMap", @"HasBoneforestMap", @"HasDocksMap",
            @"HasGreymoorMap", @"HasBellhartMap", @"HasShellwoodMap", @"HasCrawlMap",
            @"HasHuntersNestMap", @"HasJudgeStepsMap", @"HasDustpensMap", @"HasSlabMap",
            @"HasPeakMap", @"HasCitadelUnderstoreMap", @"HasCoralMap", @"HasSwampMap",
            @"HasCloverMap", @"HasAbyssMap", @"HasHangMap", @"HasSongGateMap",
            @"HasHallsMap", @"HasWardMap", @"HasCogMap", @"HasLibraryMap",
            @"HasCradleMap", @"HasArboriumMap", @"HasAqueductMap", @"HasWeavehomeMap"
        ];
    });
    return fields;
}

NSArray<NSString *> *SSAllMapPinFieldNames(void) {
    static NSArray<NSString *> *fields;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fields = @[
            @"hasPinBench", @"hasPinCocoon", @"hasPinShop", @"hasPinSpa", @"hasPinStag",
            @"hasPinTube", @"hasPinFleaMarrowlands", @"hasPinFleaMidlands",
            @"hasPinFleaBlastedlands", @"hasPinFleaCitadel", @"hasPinFleaPeaklands",
            @"hasPinFleaMucklands"
        ];
    });
    return fields;
}

NSArray<NSString *> *SSAllMapMarkerFieldNames(void) {
    static NSArray<NSString *> *fields;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fields = @[@"hasMarker", @"hasMarker_a", @"hasMarker_b", @"hasMarker_c",
                   @"hasMarker_d", @"hasMarker_e"];
    });
    return fields;
}

BOOL SSUnlockAllMaps(NSMutableDictionary *document, BOOL includePinsAndMarkers, NSError **error) {
    NSMutableArray<NSString *> *fields = [NSMutableArray arrayWithArray:SSAllMapFieldNames()];
    [fields addObject:@"hasQuill"];
    if (includePinsAndMarkers) {
        [fields addObjectsFromArray:SSAllMapPinFieldNames()];
        [fields addObjectsFromArray:SSAllMapMarkerFieldNames()];
    }

    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }

    // Validate every field before changing anything so a future game update
    // cannot leave the save in a partially unlocked state.
    for (NSString *field in fields) {
        id existing = playerData[field];
        if (![existing isKindOfClass:[NSNumber class]] ||
            CFGetTypeID((__bridge CFTypeRef)existing) != CFBooleanGetTypeID()) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"地图字段 %@ 不存在或不是布尔值。",
                                                @"Map field %@ is missing or is not a Boolean."),
                                            field]);
            return NO;
        }
    }
    for (NSString *field in fields) playerData[field] = @YES;
    return YES;
}

static BOOL SSIsJSONBoolean(id value) {
    return [value isKindOfClass:[NSNumber class]] &&
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

NSArray<NSDictionary *> *SSSafeTeleportDestinations(void) {
    static NSArray<NSDictionary *> *destinations;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Every scene below contains an exact RestBench GameObject. mapZone and
        // extraRestZone come from that scene's SceneManager in the local build.
        destinations = @[
            @{@"id": @"bonetown", @"title": @"骸骨底镇（Bone Bottom）", @"titleEN": @"Bone Bottom", @"scene": @"Bonetown", @"mapZone": @12, @"extraRestZone": @0},
            @{@"id": @"ruined_chapel", @"title": @"废弃教堂（古之心交付）", @"titleEN": @"Ruined Chapel (Ancient Heart delivery)", @"scene": @"Bone_East_10_Room", @"mapZone": @16, @"extraRestZone": @0},
            @{@"id": @"bone_depths", @"title": @"骸骨洞窟", @"titleEN": @"The Marrow", @"scene": @"Bone_01c", @"mapZone": @2, @"extraRestZone": @0},
            @{@"id": @"bone_east", @"title": @"猎者小径东部", @"titleEN": @"Hunter's March East", @"scene": @"Bone_East_15", @"mapZone": @16, @"extraRestZone": @0},
            @{@"id": @"belltown", @"title": @"钟心镇（Bellhart）", @"titleEN": @"Bellhart", @"scene": @"Belltown", @"mapZone": @10, @"extraRestZone": @0},
            @{@"id": @"grand_bellway", @"title": @"大钟道", @"titleEN": @"Grand Bellway", @"scene": @"Bellway_03", @"mapZone": @16, @"extraRestZone": @0},
            @{@"id": @"song_enclave", @"title": @"圣歌盟地", @"titleEN": @"Songclave", @"scene": @"Song_Enclave", @"mapZone": @6, @"extraRestZone": @11},
            @{@"id": @"song_tower", @"title": @"圣堡高处", @"titleEN": @"High Halls", @"scene": @"Song_18", @"mapZone": @6, @"extraRestZone": @0},
            @{@"id": @"shellwood", @"title": @"甲木林", @"titleEN": @"Shellwood", @"scene": @"Shellwood_08c", @"mapZone": @4, @"extraRestZone": @0},
            @{@"id": @"greymoor", @"title": @"灰沼", @"titleEN": @"Greymoor", @"scene": @"Greymoor_08", @"mapZone": @3, @"extraRestZone": @0},
            @{@"id": @"cogworks", @"title": @"机枢工坊", @"titleEN": @"Cogwork Core", @"scene": @"Cog_Bench", @"mapZone": @23, @"extraRestZone": @0},
            @{@"id": @"coral", @"title": @"珊瑚区", @"titleEN": @"Coral Area", @"scene": @"Coral_02", @"mapZone": @32, @"extraRestZone": @0},
            @{@"id": @"judge_arena", @"title": @"裁决者竞技场", @"titleEN": @"Last Judge Arena", @"scene": @"Coral_Judge_Arena", @"mapZone": @32, @"extraRestZone": @4},
            @{@"id": @"coral_tower", @"title": @"珊瑚塔", @"titleEN": @"Coral Tower", @"scene": @"Coral_Tower_01", @"mapZone": @32, @"extraRestZone": @13},
            @{@"id": @"far_fields", @"title": @"远野／猎手区域", @"titleEN": @"Far Fields / Hunter Area", @"scene": @"Ant_17", @"mapZone": @11, @"extraRestZone": @0},
            @{@"id": @"mount_fay", @"title": @"费山", @"titleEN": @"Mount Fay", @"scene": @"Peak_02", @"mapZone": @24, @"extraRestZone": @0},
            @{@"id": @"moss_grotto", @"title": @"苔藓洞窟", @"titleEN": @"Moss Grotto", @"scene": @"Tut_04", @"mapZone": @12, @"extraRestZone": @0},
            @{@"id": @"weavenest", @"title": @"织巢阿特拉", @"titleEN": @"Weavenest Atla", @"scene": @"Weave_07", @"mapZone": @17, @"extraRestZone": @0},
            @{@"id": @"shadow", @"title": @"低语穹窿", @"titleEN": @"Whispering Vaults", @"scene": @"Shadow_18", @"mapZone": @36, @"extraRestZone": @0},
            @{@"id": @"dust", @"title": @"沙噬虫道", @"titleEN": @"Sands of Karak", @"scene": @"Dust_10", @"mapZone": @9, @"extraRestZone": @0},
            @{@"id": @"slab", @"title": @"石牢", @"titleEN": @"The Slab", @"scene": @"Slab_16", @"mapZone": @7, @"extraRestZone": @0},
            @{@"id": @"wisp", @"title": @"罪途", @"titleEN": @"Wisp Thicket", @"scene": @"Wisp_04", @"mapZone": @35, @"extraRestZone": @0},
            @{@"id": @"dock", @"title": @"深坞", @"titleEN": @"Deep Docks", @"scene": @"Dock_10", @"mapZone": @15, @"extraRestZone": @0},
            @{@"id": @"hang", @"title": @"圣堡中枢", @"titleEN": @"The Citadel", @"scene": @"Hang_06b", @"mapZone": @27, @"extraRestZone": @0},
            @{@"id": @"library", @"title": @"圣堡图书馆", @"titleEN": @"Citadel Library", @"scene": @"Library_10", @"mapZone": @20, @"extraRestZone": @0},
            @{@"id": @"ward", @"title": @"白愈厅", @"titleEN": @"Whiteward", @"scene": @"Ward_01", @"mapZone": @26, @"extraRestZone": @0},
            @{@"id": @"clover", @"title": @"四叶草庭", @"titleEN": @"Clover Garden", @"scene": @"Clover_20", @"mapZone": @21, @"extraRestZone": @0},
            @{@"id": @"crawl", @"title": @"腐殖渠", @"titleEN": @"Bilewater", @"scene": @"Crawl_08", @"mapZone": @34, @"extraRestZone": @0},
            @{@"id": @"pinstress", @"title": @"针姬居所", @"titleEN": @"Pinstress's Home", @"scene": @"Room_Pinstress", @"mapZone": @32, @"extraRestZone": @1},
            @{@"id": @"cradle", @"title": @"摇篮挑战区", @"titleEN": @"Cradle Challenge Area", @"scene": @"Cradle_Destroyed_Challenge_Bench", @"mapZone": @29, @"extraRestZone": @19},
            @{@"id": @"abyss", @"title": @"深渊", @"titleEN": @"The Abyss", @"scene": @"Abyss_12", @"mapZone": @37, @"extraRestZone": @0}
        ];
    });
    return destinations;
}

static NSDictionary *SSDefinitionWithIdentifier(NSArray<NSDictionary *> *definitions,
                                                 NSString *identifier) {
    for (NSDictionary *definition in definitions) {
        if ([definition[@"id"] isEqualToString:identifier]) return definition;
    }
    return nil;
}

static BOOL SSSetRespawnLocation(NSMutableDictionary *document,
                                 NSString *scene,
                                 NSString *marker,
                                 NSInteger respawnType,
                                 NSNumber *mapZone,
                                 NSNumber *extraRestZone,
                                 BOOL atBench,
                                 NSError **error) {
    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }
    if (!scene.length || !marker.length ||
        ![mapZone isKindOfClass:[NSNumber class]] || SSIsJSONBoolean(mapZone) ||
        ![extraRestZone isKindOfClass:[NSNumber class]] || SSIsJSONBoolean(extraRestZone)) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"传送目标定义不完整。", @"The teleport destination definition is incomplete."));
        return NO;
    }
    for (NSString *field in @[@"respawnScene", @"respawnMarkerName"]) {
        if (![playerData[field] isKindOfClass:[NSString class]]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"传送字段 %@ 不存在或不是字符串。",
                                                @"Teleport field %@ is missing or is not a string."),
                                            field]);
            return NO;
        }
    }
    for (NSString *field in @[@"respawnType", @"mapZone", @"extraRestZone"]) {
        if (![playerData[field] isKindOfClass:[NSNumber class]] || SSIsJSONBoolean(playerData[field])) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"传送字段 %@ 不存在或不是数值。",
                                                @"Teleport field %@ is missing or is not numeric."),
                                            field]);
            return NO;
        }
    }
    if (!SSIsJSONBoolean(playerData[@"atBench"])) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"传送字段 atBench 不存在或不是布尔值。",
                                        @"Teleport field atBench is missing or is not a Boolean."));
        return NO;
    }

    playerData[@"respawnScene"] = scene;
    playerData[@"respawnMarkerName"] = marker;
    playerData[@"respawnType"] = @(respawnType);
    playerData[@"mapZone"] = mapZone;
    playerData[@"extraRestZone"] = extraRestZone;
    playerData[@"atBench"] = @(atBench);
    return YES;
}

BOOL SSTeleportToDestination(NSMutableDictionary *document,
                             NSString *destinationIdentifier,
                             NSError **error) {
    NSDictionary *destination = SSDefinitionWithIdentifier(SSSafeTeleportDestinations(),
                                                           destinationIdentifier);
    if (!destination) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    [NSString stringWithFormat:
                                        SSL(@"未知的安全传送点：%@。",
                                            @"Unknown safe teleport destination: %@."),
                                        destinationIdentifier]);
        return NO;
    }
    return SSSetRespawnLocation(document, destination[@"scene"], @"RestBench", 1,
                                destination[@"mapZone"], destination[@"extraRestZone"],
                                YES, error);
}

NSArray<NSDictionary *> *SSBossPracticeDefinitions(void) {
    static NSArray<NSDictionary *> *definitions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Entries without defeatField only navigate to a verified nearby bench.
        // They never forge story, reward, or encounter state.
        definitions = @[
            @{@"id": @"bell_beast", @"imageTitle": @"Bell Beast", @"title": @"钟兽（Bell Beast）", @"act": @1, @"destination": @"bone_depths", @"defeatField": @"defeatedBellBeast", @"runtimeBoss": @"Bell Beast"},
            @{@"id": @"fourth_chorus", @"imageTitle": @"Fourth Chorus", @"title": @"第四合唱团（Fourth Chorus）", @"act": @1, @"destination": @"cogworks", @"defeatField": @"cog7_automaton_defeated", @"runtimeBoss": @"Fourth Chorus"},
            @{@"id": @"great_conchflies", @"imageTitle": @"Great Conchflies", @"title": @"巨型甲螺蝇（Great Conchflies）", @"act": @1, @"destination": @"coral", @"defeatField": @"defeatedCoralDrillers", @"runtimeBoss": @"Double Conchfly"},
            @{@"id": @"lace_docks", @"imageTitle": @"Lace", @"title": @"蕾丝 · 深坞（Lace）", @"titleEN": @"Lace · Deep Docks", @"act": @1, @"destination": @"bone_east", @"defeatField": @"defeatedLace1", @"runtimeBoss": @"Fire Lace"},
            @{@"id": @"last_judge", @"imageTitle": @"Last Judge", @"title": @"最后的裁决者（Last Judge）", @"act": @1, @"destination": @"judge_arena", @"defeatField": @"defeatedLastJudge", @"runtimeBoss": @"Last Judge"},
            @{@"id": @"moorwing", @"imageTitle": @"Moorwing", @"title": @"沼翼（Moorwing）", @"act": @1, @"destination": @"greymoor", @"defeatField": @"defeatedVampireGnatBoss", @"runtimeBoss": @"Moorwing"},
            @{@"id": @"moss_mother_chapel", @"imageTitle": @"Moss Mother", @"title": @"苔藓之母 · 废弃教堂", @"titleEN": @"Moss Mother · Ruined Chapel", @"act": @1, @"destination": @"moss_grotto", @"defeatField": @"defeatedMossMother", @"runtimeBoss": @"Moss Mother"},
            @{@"id": @"moss_mother_atla", @"imageTitle": @"Moss Mother", @"title": @"苔藓之母 · 织巢阿特拉", @"titleEN": @"Moss Mother · Weavenest Atla", @"act": @1, @"destination": @"weavenest", @"defeatField": @"defeatedMossMother", @"allowsCompletedNavigation": @YES, @"runtimeBoss": @"Moss Mother 2"},
            @{@"id": @"phantom", @"imageTitle": @"Phantom", @"title": @"幻影（Phantom）", @"act": @1, @"destination": @"shadow", @"defeatField": @"defeatedPhantom", @"runtimeBoss": @"Phantom"},
            @{@"id": @"beastfly_chapel", @"imageTitle": @"Savage Beastfly", @"title": @"野蛮兽蝇 · 教堂", @"titleEN": @"Savage Beastfly · Chapel", @"act": @1, @"destination": @"ruined_chapel", @"defeatField": @"defeatedBoneFlyerGiantGolemScene", @"runtimeBoss": @"Savage Beastfly"},
            @{@"id": @"sister_splinter", @"imageTitle": @"Sister Splinter", @"title": @"碎枝姐妹（Sister Splinter）", @"act": @1, @"destination": @"shellwood", @"defeatField": @"defeatedSplinterQueen", @"runtimeBoss": @"Sister Splinter"},
            @{@"id": @"skull_tyrant", @"imageTitle": @"Skull Tyrant", @"title": @"骷髅暴君（Skull Tyrant）", @"act": @1, @"destination": @"bonetown", @"defeatField": @"skullKingDefeated", @"runtimeBoss": @"Skull Tyrant"},
            @{@"id": @"widow", @"imageTitle": @"Widow", @"title": @"寡妇（Widow）", @"act": @1, @"destination": @"belltown", @"defeatField": @"spinnerDefeated", @"runtimeBoss": @"Widow"},

            @{@"id": @"broodmother", @"imageTitle": @"Broodmother", @"title": @"育母（Broodmother）", @"act": @2, @"destination": @"slab", @"defeatField": @"defeatedBroodMother", @"runtimeBoss": @"Broodmother"},
            @{@"id": @"cogwork_dancers", @"imageTitle": @"Cogwork Dancers", @"title": @"齿轮舞者（Cogwork Dancers）", @"act": @2, @"destination": @"cogworks", @"defeatField": @"defeatedCogworkDancers", @"runtimeBoss": @"Cogwork Dancers"},
            @{@"id": @"chef_lugoli", @"imageTitle": @"Disgraced Chef Lugoli", @"title": @"失势厨师卢戈利", @"act": @2, @"destination": @"dust", @"defeatField": @"defeatedRoachkeeperChef", @"runtimeBoss": @"Chef Lugoli"},
            @{@"id": @"father_of_flame", @"imageTitle": @"Father of the Flame", @"title": @"焰之父（Father of the Flame）", @"act": @2, @"destination": @"wisp", @"defeatField": @"defeatedWispPyreEffigy", @"runtimeBoss": @"Father of Flame"},
            @{@"id": @"first_sinner", @"imageTitle": @"First Sinner", @"title": @"初罪者（First Sinner）", @"act": @2, @"destination": @"slab", @"defeatField": @"defeatedFirstWeaver", @"runtimeBoss": @"First Sinner"},
            @{@"id": @"forebrothers", @"imageTitle": @"Forebrothers Signis & Gron", @"title": @"前兄弟西格尼斯与格隆", @"act": @2, @"destination": @"dock", @"defeatField": @"defeatedDockForemen", @"runtimeBoss": @"Signis & Gron"},
            @{@"id": @"garmond_zaza", @"imageTitle": @"Garmond and Zaza", @"title": @"加蒙德与扎扎", @"act": @2, @"destination": @"hang", @"runtimeBoss": @"Garmond and Zaza"},
            @{@"id": @"grand_mother_silk", @"imageTitle": @"Grand Mother Silk", @"title": @"丝之祖母（Grand Mother Silk）", @"act": @2, @"destination": @"song_tower", @"runtimeBoss": @"Grandmother"},
            @{@"id": @"groal", @"imageTitle": @"Groal", @"title": @"格罗尔（Groal）", @"act": @2, @"destination": @"shadow", @"defeatField": @"DefeatedSwampShaman", @"runtimeBoss": @"Groal"},
            @{@"id": @"lace_cradle", @"imageTitle": @"Lace", @"title": @"蕾丝 · 摇篮", @"titleEN": @"Lace · Cradle", @"act": @2, @"destination": @"song_tower", @"defeatField": @"defeatedLaceTower", @"runtimeBoss": @"Flower Lace"},
            @{@"id": @"raging_conchfly", @"imageTitle": @"Raging Conchfly", @"title": @"狂暴甲螺蝇", @"act": @2, @"destination": @"coral", @"defeatField": @"defeatedCoralDrillerSolo", @"runtimeBoss": @"Single Conchfly"},
            @{@"id": @"beastfly_fields", @"imageTitle": @"Savage Beastfly", @"title": @"野蛮兽蝇 · 远野", @"titleEN": @"Savage Beastfly · Far Fields", @"act": @2, @"destination": @"far_fields", @"defeatField": @"defeatedBoneFlyerGiant", @"runtimeBoss": @"Savage Beastfly 2"},
            @{@"id": @"second_sentinel", @"imageTitle": @"Second Sentinel", @"title": @"第二守卫（Second Sentinel）", @"act": @2, @"destination": @"hang", @"defeatField": @"defeatedSongChevalierBoss", @"runtimeBoss": @"Second Sentinel"},
            @{@"id": @"shakra", @"imageTitle": @"Shakra", @"title": @"沙克拉（Shakra）", @"act": @2, @"destination": @"hang", @"runtimeBoss": @"Shakra"},
            @{@"id": @"summoned_saviour", @"imageTitle": @"Summoned Saviour", @"title": @"受召救主（Summoned Saviour）", @"act": @2, @"destination": @"ward", @"defeatField": @"wardBossDefeated"},
            @{@"id": @"unravelled", @"imageTitle": @"The Unravelled", @"title": @"解缚者（The Unravelled）", @"act": @2, @"destination": @"slab", @"defeatField": @"defeatedFirstWeaver", @"allowsCompletedNavigation": @YES, @"runtimeBoss": @"Unravelled"},
            @{@"id": @"trobbio", @"imageTitle": @"Trobbio", @"title": @"特罗比奥（Trobbio）", @"act": @2, @"destination": @"library", @"defeatField": @"defeatedTrobbio", @"runtimeBoss": @"Trobbio"},
            @{@"id": @"voltvyrm", @"imageTitle": @"Voltvyrm", @"title": @"伏特蠕龙（Voltvyrm）", @"act": @2, @"destination": @"coral", @"defeatField": @"defeatedZapCoreEnemy", @"runtimeBoss": @"Voltvyrm"},
            @{@"id": @"zango", @"imageTitle": @"Zango", @"title": @"赞戈（Zango）", @"act": @2, @"destination": @"crawl", @"runtimeBoss": @"Zango"},

            @{@"id": @"bell_eater", @"imageTitle": @"Bell Eater", @"title": @"噬钟者（Bell Eater）", @"act": @3, @"destination": @"belltown", @"runtimeBoss": @"Bell Eater"},
            @{@"id": @"clover_dancers", @"imageTitle": @"Clover Dancers", @"title": @"四叶草舞者（Clover Dancers）", @"act": @3, @"destination": @"clover", @"defeatField": @"defeatedCloverDancers", @"runtimeBoss": @"Clover Dancer"},
            @{@"id": @"crawfather", @"imageTitle": @"Crawfather", @"title": @"鸦父（Crawfather）", @"act": @3, @"destination": @"crawl", @"defeatField": @"defeatedCrowCourt", @"runtimeBoss": @"Crawfather"},
            @{@"id": @"khann", @"imageTitle": @"Crust King Khann", @"title": @"甲壳王卡恩（Crust King Khann）", @"act": @3, @"destination": @"coral_tower", @"defeatField": @"defeatedCoralKing", @"runtimeBoss": @"Khann"},
            @{@"id": @"gurr", @"imageTitle": @"Gurr", @"title": @"古尔（Gurr）", @"act": @3, @"destination": @"far_fields", @"defeatField": @"defeatedAntTrapper", @"runtimeBoss": @"Gurr"},
            @{@"id": @"lost_garmond", @"imageTitle": @"Lost Garmond", @"title": @"迷失的加蒙德", @"act": @3, @"destination": @"coral", @"defeatField": @"garmondBlackThreadDefeated", @"runtimeBoss": @"Lost Garmond"},
            @{@"id": @"lost_lace", @"imageTitle": @"Lost Lace", @"title": @"迷失的蕾丝（Lost Lace）", @"act": @3, @"destination": @"cradle", @"runtimeBoss": @"Lost Lace"},
            @{@"id": @"nyleth", @"imageTitle": @"Nyleth", @"title": @"奈莱丝（Nyleth）", @"act": @3, @"destination": @"shellwood", @"defeatField": @"defeatedFlowerQueen", @"runtimeBoss": @"Nyleth"},
            @{@"id": @"palestag", @"imageTitle": @"Palestag", @"title": @"苍白鹿（Palestag）", @"act": @3, @"destination": @"clover", @"defeatField": @"defeatedWhiteCloverstag", @"runtimeBoss": @"Palestag"},
            @{@"id": @"pinstress", @"imageTitle": @"Pinstress", @"title": @"针姬（Pinstress）", @"act": @3, @"destination": @"pinstress", @"runtimeBoss": @"Pinstress"},
            @{@"id": @"plasmified_zango", @"imageTitle": @"Plasmified Zango", @"title": @"质化赞戈（Plasmified Zango）", @"act": @3, @"destination": @"crawl"},
            @{@"id": @"seth", @"imageTitle": @"Shrine Guardian Seth", @"title": @"神龛守卫塞斯", @"act": @3, @"destination": @"shellwood", @"defeatField": @"defeatedSeth", @"runtimeBoss": @"Seth"},
            @{@"id": @"karmelita", @"imageTitle": @"Karmelita", @"title": @"卡梅利塔（Karmelita）", @"act": @3, @"destination": @"far_fields", @"defeatField": @"defeatedAntQueen", @"runtimeBoss": @"Kramelita"},
            @{@"id": @"tormented_trobbio", @"imageTitle": @"Tormented Trobbio", @"title": @"受难的特罗比奥", @"act": @3, @"destination": @"library", @"defeatField": @"defeatedTormentedTrobbio", @"runtimeBoss": @"Tormented Trobbio"},
            @{@"id": @"watcher_edge", @"imageTitle": @"Watcher at the Edge", @"title": @"边际守望者（Watcher at the Edge）", @"act": @3, @"destination": @"coral", @"defeatField": @"defeatedGreyWarrior", @"runtimeBoss": @"Watcher"}
        ];
    });
    return definitions;
}

BOOL SSPrepareBossPractice(NSMutableDictionary *document,
                           NSString *bossIdentifier,
                           NSError **error) {
    NSDictionary *definition = SSDefinitionWithIdentifier(SSBossPracticeDefinitions(), bossIdentifier);
    if (!definition) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    [NSString stringWithFormat:
                                        SSL(@"未知的 Boss 练习项：%@。",
                                            @"Unknown Boss practice entry: %@."),
                                        bossIdentifier]);
        return NO;
    }
    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }
    NSString *defeatField = definition[@"defeatField"];
    if (defeatField.length) {
        if (!SSIsJSONBoolean(playerData[defeatField])) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"Boss 状态字段 %@ 不存在或不是布尔值。",
                                                @"Boss state field %@ is missing or is not a Boolean."),
                                            defeatField]);
            return NO;
        }
        if ([playerData[defeatField] boolValue] &&
            ![definition[@"allowsCompletedNavigation"] boolValue]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        SSL(@"所选 Boss 已被击败。工具不会单独翻转击败标记，以免破坏场景、奖励和任务链。",
                                            @"The selected Boss has already been defeated. The toolkit will not flip the defeat flag alone because that can break scenes, rewards, and quest chains."));
            return NO;
        }
    }
    return SSTeleportToDestination(document, definition[@"destination"], error);
}

NSArray<NSString *> *SSTraversalAbilityFieldNames(void) {
    static NSArray<NSString *> *fields;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fields = @[@"hasDash", @"hasBrolly", @"hasWalljump", @"hasNeedolin",
                   @"hasHarpoonDash", @"hasDoubleJump", @"hasSuperJump"];
    });
    return fields;
}

NSArray<NSString *> *SSSilkSkillFieldNames(void) {
    static NSArray<NSString *> *fields;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fields = @[@"hasNeedleThrow", @"hasThreadSphere", @"hasParry",
                   @"hasSilkCharge", @"hasSilkBomb", @"hasSilkBossNeedle"];
    });
    return fields;
}

static NSArray<NSDictionary *> *SSSilkSkillToolDefinitions(void) {
    return @[
        @{@"name": @"Silk Spear", @"base": @5},
        @{@"name": @"Thread Sphere", @"base": @5},
        @{@"name": @"Parry", @"base": @5},
        @{@"name": @"Silk Charge", @"base": @5},
        @{@"name": @"Silk Bomb", @"base": @5},
        @{@"name": @"Silk Boss Needle", @"base": @5}
    ];
}

static NSArray<NSDictionary *> *SSPermanentToolDefinitions(void) {
    static NSArray<NSDictionary *> *definitions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Temporary quest tools and superseded lower-tier variants are excluded.
        definitions = @[
            @{@"name": @"Straight Pin", @"base": @12}, @{@"name": @"Tri Pin", @"base": @10},
            @{@"name": @"Sting Shard", @"base": @6}, @{@"name": @"Tack", @"base": @5},
            @{@"name": @"Harpoon", @"base": @10}, @{@"name": @"Curve Claws Upgraded", @"base": @8},
            @{@"name": @"Shakra Ring", @"base": @10}, @{@"name": @"Pimpilo", @"base": @4},
            @{@"name": @"Conch Drill", @"base": @8}, @{@"name": @"WebShot Weaver", @"base": @8},
            @{@"name": @"Screw Attack", @"base": @9}, @{@"name": @"Cogwork Saw", @"base": @5},
            @{@"name": @"Cogwork Flier", @"base": @4}, @{@"name": @"Rosary Cannon", @"base": @80},
            @{@"name": @"Lightning Rod", @"base": @5}, @{@"name": @"Flintstone", @"base": @3},
            @{@"name": @"Flea Brew", @"base": @3}, @{@"name": @"Lifeblood Syringe", @"base": @3},
            @{@"name": @"Silk Snare", @"base": @5},
            @{@"name": @"Mosscreep Tool 2", @"base": @0}, @{@"name": @"Lava Charm", @"base": @0},
            @{@"name": @"Bell Bind", @"base": @0}, @{@"name": @"Poison Pouch", @"base": @0},
            @{@"name": @"Fractured Mask", @"base": @1}, @{@"name": @"Multibind", @"base": @0},
            @{@"name": @"White Ring", @"base": @0}, @{@"name": @"Brolly Spike", @"base": @0},
            @{@"name": @"Quickbind", @"base": @0}, @{@"name": @"Spool Extender", @"base": @0},
            @{@"name": @"Reserve Bind", @"base": @1}, @{@"name": @"Dazzle Bind Upgraded", @"base": @0},
            @{@"name": @"Revenge Crystal", @"base": @0}, @{@"name": @"Thief Claw", @"base": @0},
            @{@"name": @"Zap Imbuement", @"base": @0}, @{@"name": @"Quick Sling", @"base": @0},
            @{@"name": @"Maggot Charm", @"base": @0}, @{@"name": @"Longneedle", @"base": @0},
            @{@"name": @"Wisp Lantern", @"base": @0}, @{@"name": @"Flea Charm", @"base": @0},
            @{@"name": @"Pinstress Tool", @"base": @0},
            @{@"name": @"Compass", @"base": @0}, @{@"name": @"Bone Necklace", @"base": @0},
            @{@"name": @"Rosary Magnet", @"base": @0}, @{@"name": @"Weighted Anklet", @"base": @0},
            @{@"name": @"Barbed Wire", @"base": @0}, @{@"name": @"Shell Satchel", @"base": @0},
            @{@"name": @"Magnetite Dice", @"base": @0}, @{@"name": @"Scuttlebrace", @"base": @0},
            @{@"name": @"Wallcling", @"base": @0}, @{@"name": @"Musician Charm", @"base": @0},
            @{@"name": @"Sprintmaster", @"base": @0}, @{@"name": @"Thief Charm", @"base": @0}
        ];
    });
    return definitions;
}

static BOOL SSUnlockToolDefinitions(NSMutableDictionary *document,
                                    NSArray<NSDictionary *> *definitions,
                                    NSUInteger *changedCount,
                                    NSUInteger *addedCount,
                                    NSError **error) {
    if (changedCount) *changedCount = 0;
    if (addedCount) *addedCount = 0;
    NSMutableDictionary *playerData = document[@"playerData"];
    NSMutableDictionary *tools = [playerData isKindOfClass:[NSMutableDictionary class]]
        ? playerData[@"Tools"] : nil;
    NSMutableArray *savedData = [tools isKindOfClass:[NSMutableDictionary class]]
        ? tools[@"savedData"] : nil;
    if (![savedData isKindOfClass:[NSMutableArray class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少可编辑的 Tools.savedData 工具列表。",
                                        @"The save is missing an editable Tools.savedData tool list."));
        return NO;
    }
    NSMutableSet<NSString *> *names = [NSMutableSet set];
    for (NSDictionary *definition in definitions) [names addObject:definition[@"name"]];
    NSMutableDictionary<NSString *, NSMutableDictionary *> *entriesByName = [NSMutableDictionary dictionary];
    NSArray<NSString *> *booleanKeys = @[@"HasBeenSeen", @"HasBeenSelected", @"IsHidden", @"IsUnlocked"];
    for (id rawEntry in savedData) {
        if (![rawEntry isKindOfClass:[NSMutableDictionary class]]) continue;
        NSMutableDictionary *entry = rawEntry;
        NSString *name = [entry[@"Name"] isKindOfClass:[NSString class]] ? entry[@"Name"] : nil;
        if (!name || ![names containsObject:name]) continue;
        if (entriesByName[name]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"工具列表中出现重复记录：%@。",
                                                @"The tool list contains a duplicate entry: %@."),
                                            name]);
            return NO;
        }
        NSMutableDictionary *data = entry[@"Data"];
        if (![data isKindOfClass:[NSMutableDictionary class]] ||
            ![data[@"AmountLeft"] isKindOfClass:[NSNumber class]] || SSIsJSONBoolean(data[@"AmountLeft"])) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"工具 %@ 的数据结构不受支持。",
                                                @"The data structure for tool %@ is unsupported."),
                                            name]);
            return NO;
        }
        for (NSString *key in booleanKeys) {
            if (!SSIsJSONBoolean(data[key])) {
                if (error) *error = SSError(SSErrorInvalidPlayerData,
                                            [NSString stringWithFormat:
                                                SSL(@"工具 %@ 缺少布尔字段 %@。",
                                                    @"Tool %@ is missing Boolean field %@."),
                                                name, key]);
                return NO;
            }
        }
        entriesByName[name] = entry;
    }

    NSUInteger changed = 0;
    NSUInteger added = 0;
    for (NSDictionary *definition in definitions) {
        NSString *name = definition[@"name"];
        NSInteger baseAmount = [definition[@"base"] integerValue];
        NSMutableDictionary *entry = entriesByName[name];
        if (!entry) {
            entry = [@{
                @"Name": name,
                @"Data": [@{
                    @"AmountLeft": @(baseAmount), @"HasBeenSeen": @NO,
                    @"HasBeenSelected": @NO, @"IsHidden": @NO, @"IsUnlocked": @YES
                } mutableCopy]
            } mutableCopy];
            [savedData addObject:entry];
            entriesByName[name] = entry;
            added++;
            continue;
        }
        NSMutableDictionary *data = entry[@"Data"];
        BOOL needsChange = ![data[@"IsUnlocked"] boolValue] || [data[@"IsHidden"] boolValue] ||
            [data[@"AmountLeft"] integerValue] < baseAmount;
        data[@"IsUnlocked"] = @YES;
        data[@"IsHidden"] = @NO;
        if ([data[@"AmountLeft"] integerValue] < baseAmount) data[@"AmountLeft"] = @(baseAmount);
        if (needsChange) changed++;
    }
    if (changedCount) *changedCount = changed;
    if (addedCount) *addedCount = added;
    return YES;
}

BOOL SSUnlockAbilities(NSMutableDictionary *document,
                       BOOL includeSilkSkills,
                       NSUInteger *changedCount,
                       NSUInteger *addedToolCount,
                       NSError **error) {
    if (changedCount) *changedCount = 0;
    if (addedToolCount) *addedToolCount = 0;
    NSMutableDictionary *playerData = document[@"playerData"];
    if (![playerData isKindOfClass:[NSMutableDictionary class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少 playerData 对象。", @"The save is missing the playerData object."));
        return NO;
    }
    NSMutableArray<NSString *> *fields = [NSMutableArray arrayWithArray:SSTraversalAbilityFieldNames()];
    if (includeSilkSkills) [fields addObjectsFromArray:SSSilkSkillFieldNames()];
    for (NSString *field in fields) {
        if (!SSIsJSONBoolean(playerData[field])) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"能力字段 %@ 不存在或不是布尔值。",
                                                @"Ability field %@ is missing or is not a Boolean."),
                                            field]);
            return NO;
        }
    }

    NSUInteger changedTools = 0;
    NSUInteger addedTools = 0;
    if (includeSilkSkills &&
        !SSUnlockToolDefinitions(document, SSSilkSkillToolDefinitions(), &changedTools, &addedTools, error)) {
        return NO;
    }
    NSUInteger changed = changedTools;
    for (NSString *field in fields) {
        if (![playerData[field] boolValue]) changed++;
        playerData[field] = @YES;
    }
    if (changedCount) *changedCount = changed;
    if (addedToolCount) *addedToolCount = addedTools;
    return YES;
}

NSInteger SSCollectableAmount(NSDictionary *document,
                              NSString *collectableName,
                              NSInteger fallback) {
    NSArray *savedData = [document[@"playerData"][@"Collectables"][@"savedData"] isKindOfClass:[NSArray class]]
        ? document[@"playerData"][@"Collectables"][@"savedData"] : nil;
    for (NSDictionary *entry in savedData ?: @[]) {
        if ([entry[@"Name"] isEqualToString:collectableName] &&
            [entry[@"Data"][@"Amount"] isKindOfClass:[NSNumber class]]) {
            return [entry[@"Data"][@"Amount"] integerValue];
        }
    }
    return fallback;
}

BOOL SSSetCollectableAmount(NSMutableDictionary *document,
                            NSString *collectableName,
                            NSInteger amount,
                            NSError **error) {
    if (amount < 0 || amount > 9999) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"收集物数量必须在 0–9999 之间。",
                                        @"Collectable amount must be between 0 and 9999."));
        return NO;
    }
    NSMutableArray *savedData = [document[@"playerData"][@"Collectables"][@"savedData"]
        isKindOfClass:[NSMutableArray class]] ? document[@"playerData"][@"Collectables"][@"savedData"] : nil;
    if (!savedData) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少可编辑的 Collectables.savedData 物品列表。",
                                        @"The save is missing an editable Collectables.savedData item list."));
        return NO;
    }
    NSDictionary<NSString *, NSString *> *collectedFlags = @{
        @"Tool Metal": @"CollectedToolMetal",
        @"Common Spine": @"CollectedCommonSpine",
        @"Great Shard": @"HasSeenShellShards"
    };
    NSString *collectedFlag = amount > 0 ? collectedFlags[collectableName] : nil;
    NSMutableDictionary *playerData = document[@"playerData"];
    if (collectedFlag && !SSIsJSONBoolean(playerData[collectedFlag])) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    [NSString stringWithFormat:
                                     SSL(@"物品状态字段 %@ 不存在或不是布尔值。",
                                         @"Item state field %@ is missing or is not a Boolean."),
                                     collectedFlag]);
        return NO;
    }
    NSMutableDictionary *found = nil;
    for (id rawEntry in savedData) {
        if (![rawEntry isKindOfClass:[NSMutableDictionary class]]) continue;
        NSMutableDictionary *entry = rawEntry;
        if (![entry[@"Name"] isEqualToString:collectableName]) continue;
        if (found) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"物品列表中出现重复记录：%@。",
                                                @"The item list contains a duplicate entry: %@."),
                                            collectableName]);
            return NO;
        }
        NSMutableDictionary *data = entry[@"Data"];
        if (![data isKindOfClass:[NSMutableDictionary class]] ||
            ![data[@"Amount"] isKindOfClass:[NSNumber class]] || SSIsJSONBoolean(data[@"Amount"]) ||
            ![data[@"AmountWhileHidden"] isKindOfClass:[NSNumber class]] ||
            ![data[@"IsSeenMask"] isKindOfClass:[NSNumber class]]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"物品 %@ 的数据结构不受支持。",
                                                @"The data structure for item %@ is unsupported."),
                                            collectableName]);
            return NO;
        }
        found = entry;
    }
    if (!found) {
        if (amount == 0) return YES;
        found = [@{
            @"Name": collectableName,
            @"Data": [@{@"Amount": @(amount), @"AmountWhileHidden": @0, @"IsSeenMask": @0} mutableCopy]
        } mutableCopy];
        [savedData addObject:found];
    } else {
        found[@"Data"][@"Amount"] = @(amount);
    }
    if (collectedFlag) playerData[collectedFlag] = @YES;
    return YES;
}

BOOL SSUnlockPermanentTools(NSMutableDictionary *document,
                            NSUInteger *changedCount,
                            NSUInteger *addedCount,
                            NSError **error) {
    return SSUnlockToolDefinitions(document, SSPermanentToolDefinitions(),
                                   changedCount, addedCount, error);
}

NSArray<NSDictionary *> *SSCrestDefinitions(void) {
    static NSArray<NSDictionary *> *definitions;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Slot order and initial availability are taken from the ToolCrest
        // assets in the macOS 1.0.30000 crestitems bundle. Hunter upgrades
        // copy the preceding tier's saved slots, matching ToolCrest.Unlock().
        definitions = @[
            @{@"name": @"Hunter", @"title": @"猎人纹章", @"titleEN": @"Hunter Crest", @"slots": @[@YES, @YES, @YES, @YES, @NO, @NO, @NO]},
            @{@"name": @"Hunter_v2", @"title": @"猎人纹章（二级）", @"titleEN": @"Hunter Crest (Level 2)", @"previous": @"Hunter",
              @"slots": @[@YES, @YES, @YES, @YES, @NO, @NO, @NO]},
            @{@"name": @"Hunter_v3", @"title": @"猎人纹章（三级）", @"titleEN": @"Hunter Crest (Level 3)", @"previous": @"Hunter_v2",
              @"slots": @[@YES, @YES, @YES, @YES, @NO, @NO, @NO]},
            @{@"name": @"Reaper", @"title": @"收割者纹章", @"titleEN": @"Reaper Crest", @"slots": @[@YES, @YES, @NO, @NO, @YES, @NO, @YES]},
            @{@"name": @"Wanderer", @"title": @"漫游者纹章", @"titleEN": @"Wanderer Crest", @"slots": @[@YES, @YES, @NO, @NO, @NO, @YES, @YES]},
            @{@"name": @"Warrior", @"title": @"野兽纹章", @"titleEN": @"Beast Crest", @"slots": @[@YES, @YES, @YES, @NO, @NO]},
            @{@"name": @"Witch", @"title": @"女巫纹章", @"titleEN": @"Witch Crest", @"slots": @[@YES, @YES, @NO, @NO, @NO, @YES]},
            @{@"name": @"Toolmaster", @"title": @"建筑师纹章", @"titleEN": @"Architect Crest", @"slots": @[@YES, @YES, @YES, @NO, @NO, @NO, @NO]},
            @{@"name": @"Spell", @"title": @"萨满纹章", @"titleEN": @"Shaman Crest", @"slots": @[@YES, @YES, @YES, @NO, @NO]}
        ];
    });
    return definitions;
}

static NSMutableArray *SSCrestSlotsFromAvailability(NSArray<NSNumber *> *availability) {
    NSMutableArray *slots = [NSMutableArray arrayWithCapacity:availability.count];
    for (NSNumber *isUnlocked in availability) {
        [slots addObject:[@{@"IsUnlocked": @([isUnlocked boolValue])} mutableCopy]];
    }
    return slots;
}

static NSMutableArray *SSMutableCrestSlotsCopy(NSArray *source) {
    NSMutableArray *slots = [NSMutableArray arrayWithCapacity:source.count];
    for (NSDictionary *slot in source) [slots addObject:[slot mutableCopy]];
    return slots;
}

static BOOL SSUnlockEveryCrestSlot(NSMutableArray *slots) {
    BOOL changed = NO;
    for (NSMutableDictionary *slot in slots) {
        if (![slot[@"IsUnlocked"] boolValue]) {
            slot[@"IsUnlocked"] = @YES;
            changed = YES;
        }
    }
    return changed;
}

BOOL SSUnlockAllCrests(NSMutableDictionary *document,
                       NSUInteger *changedCount,
                       NSUInteger *addedCount,
                       NSError **error) {
    if (changedCount) *changedCount = 0;
    if (addedCount) *addedCount = 0;
    NSMutableDictionary *playerData = document[@"playerData"];
    NSMutableDictionary *toolEquips = [playerData isKindOfClass:[NSMutableDictionary class]]
        ? playerData[@"ToolEquips"] : nil;
    NSMutableArray *savedData = [toolEquips isKindOfClass:[NSMutableDictionary class]]
        ? toolEquips[@"savedData"] : nil;
    if (![savedData isKindOfClass:[NSMutableArray class]]) {
        if (error) *error = SSError(SSErrorInvalidPlayerData,
                                    SSL(@"存档缺少可编辑的 ToolEquips.savedData 纹章列表。",
                                        @"The save is missing an editable ToolEquips.savedData crest list."));
        return NO;
    }
    for (NSString *field in @[@"UnlockedExtraYellowSlot", @"UnlockedExtraBlueSlot"]) {
        if (!SSIsJSONBoolean(playerData[field])) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"蜕形纹章字段 %@ 不存在或不是布尔值。",
                                                @"Architect crest field %@ is missing or is not a Boolean."),
                                            field]);
            return NO;
        }
    }

    NSMutableDictionary<NSString *, NSDictionary *> *definitionsByName =
        [NSMutableDictionary dictionary];
    NSMutableSet<NSString *> *targetNames = [NSMutableSet set];
    for (NSDictionary *definition in SSCrestDefinitions()) {
        definitionsByName[definition[@"name"]] = definition;
        [targetNames addObject:definition[@"name"]];
    }

    NSMutableDictionary<NSString *, NSMutableDictionary *> *entriesByName =
        [NSMutableDictionary dictionary];
    for (id rawEntry in savedData) {
        if (![rawEntry isKindOfClass:[NSMutableDictionary class]]) continue;
        NSMutableDictionary *entry = rawEntry;
        NSString *name = [entry[@"Name"] isKindOfClass:[NSString class]] ? entry[@"Name"] : nil;
        if (!name || ![targetNames containsObject:name]) continue;
        if (entriesByName[name]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"纹章列表中出现重复记录：%@。",
                                                @"The crest list contains a duplicate entry: %@."),
                                            name]);
            return NO;
        }
        NSMutableDictionary *data = entry[@"Data"];
        NSMutableArray *slots = [data isKindOfClass:[NSMutableDictionary class]]
            ? data[@"Slots"] : nil;
        if (![data isKindOfClass:[NSMutableDictionary class]] ||
            !SSIsJSONBoolean(data[@"IsUnlocked"]) ||
            !SSIsJSONBoolean(data[@"DisplayNewIndicator"]) ||
            ![slots isKindOfClass:[NSMutableArray class]]) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                            SSL(@"纹章 %@ 的数据结构不受支持。",
                                                @"The data structure for crest %@ is unsupported."),
                                            name]);
            return NO;
        }
        for (id rawSlot in slots) {
            if (![rawSlot isKindOfClass:[NSMutableDictionary class]] ||
                !SSIsJSONBoolean(rawSlot[@"IsUnlocked"]) ||
                (rawSlot[@"EquippedTool"] &&
                 ![rawSlot[@"EquippedTool"] isKindOfClass:[NSString class]])) {
                if (error) *error = SSError(SSErrorInvalidPlayerData,
                                            [NSString stringWithFormat:
                                                SSL(@"纹章 %@ 的槽位数据不受支持。",
                                                    @"The slot data for crest %@ is unsupported."),
                                                name]);
                return NO;
            }
        }
        NSDictionary *definition = definitionsByName[name];
        NSArray *defaultSlots = definition[@"slots"];
        NSString *previousName = definition[@"previous"];
        NSUInteger expectedCount = defaultSlots
            ? defaultSlots.count
            : [definitionsByName[previousName][@"slots"] count];
        if (slots.count != 0 && slots.count != expectedCount) {
            if (error) *error = SSError(SSErrorInvalidPlayerData,
                                        [NSString stringWithFormat:
                                         SSL(@"纹章 %@ 的槽位数量与游戏 1.0.30000 不一致。",
                                             @"The slot count for crest %@ does not match game version 1.0.30000."),
                                         name]);
            return NO;
        }
        entriesByName[name] = entry;
    }

    NSUInteger changed = 0;
    NSUInteger added = 0;
    for (NSDictionary *definition in SSCrestDefinitions()) {
        NSString *name = definition[@"name"];
        NSMutableDictionary *entry = entriesByName[name];
        NSMutableArray *initialSlots = nil;
        NSString *previousName = definition[@"previous"];
        if (previousName.length) {
            initialSlots = SSMutableCrestSlotsCopy(entriesByName[previousName][@"Data"][@"Slots"]);
        } else {
            initialSlots = SSCrestSlotsFromAvailability(definition[@"slots"]);
        }
        SSUnlockEveryCrestSlot(initialSlots);

        if (!entry) {
            entry = [@{
                @"Name": name,
                @"Data": [@{
                    @"DisplayNewIndicator": @YES,
                    @"IsUnlocked": @YES,
                    @"Slots": initialSlots
                } mutableCopy]
            } mutableCopy];
            [savedData addObject:entry];
            entriesByName[name] = entry;
            added++;
            continue;
        }

        NSMutableDictionary *data = entry[@"Data"];
        BOOL needsChange = ![data[@"IsUnlocked"] boolValue] ||
            [data[@"Slots"] count] == 0;
        if (![data[@"IsUnlocked"] boolValue]) data[@"DisplayNewIndicator"] = @YES;
        data[@"IsUnlocked"] = @YES;
        if ([data[@"Slots"] count] == 0) data[@"Slots"] = initialSlots;
        if (SSUnlockEveryCrestSlot(data[@"Slots"])) needsChange = YES;
        if (needsChange) changed++;
    }

    for (NSString *field in @[@"UnlockedExtraYellowSlot", @"UnlockedExtraBlueSlot"]) {
        if (![playerData[field] boolValue]) {
            playerData[field] = @YES;
            changed++;
        }
    }
    if (changedCount) *changedCount = changed;
    if (addedCount) *addedCount = added;
    return YES;
}
