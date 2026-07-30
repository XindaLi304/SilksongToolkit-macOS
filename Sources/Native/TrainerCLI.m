#import <Foundation/Foundation.h>
#import "SilksongCore.h"

static void SSUsage(void) {
    fprintf(stderr,
            "用法：\n"
            "  SilksongTrainerCLI selftest\n"
            "  SilksongTrainerCLI discover\n"
            "  SilksongTrainerCLI inspect <userN.dat>\n"
            "  SilksongTrainerCLI dumpjson <userN.dat>\n"
            "  SilksongTrainerCLI verify <userN.dat>\n"
            "  SilksongTrainerCLI roundtrip <输入.dat> <输出.dat>\n"
            "  SilksongTrainerCLI storetest <输入.dat> <测试目录>\n"
            "  SilksongTrainerCLI unlockmap <输入.dat> <输出.dat> [--with-markers]\n"
            "  SilksongTrainerCLI teleport <输入.dat> <输出.dat> <安全点 ID>\n"
            "  SilksongTrainerCLI unlockabilities <输入.dat> <输出.dat> [--with-silk-skills]\n"
            "  SilksongTrainerCLI setmaterials <输入.dat> <输出.dat> [--tool-metal N] [--materium N] [--pale-oil N] [--great-shard N] [--common-spine N]\n"
            "  SilksongTrainerCLI unlocktools <输入.dat> <输出.dat>\n"
            "  SilksongTrainerCLI unlockcrests <输入.dat> <输出.dat>\n"
            "  SilksongTrainerCLI listbosses\n"
            "  SilksongTrainerCLI practiceboss <输入.dat> <输出.dat> <Boss ID>\n"
            "  SilksongTrainerCLI set <输入.dat> <输出.dat> [--geo N] [--shards N] [--health N] [--max-health N] [--silk N] [--max-silk N]\n");
    exit(64);
}

static void SSPrintSummary(NSDictionary *document, NSString *path) {
    printf("%s\n", path.UTF8String);
    NSArray<NSArray<NSString *> *> *fields = @[
        @[@"念珠 (geo)", @"geo"],
        @[@"甲壳碎片 (ShellShards)", @"ShellShards"],
        @[@"当前生命 (health)", @"health"],
        @[@"最大生命 (maxHealth)", @"maxHealth"],
        @[@"基础最大生命 (maxHealthBase)", @"maxHealthBase"],
        @[@"当前丝 (silk)", @"silk"],
        @[@"最大丝 (silkMax)", @"silkMax"]
    ];
    for (NSArray<NSString *> *field in fields) {
        printf("  %s: %ld\n", field[0].UTF8String,
               (long)SSIntegerField(document, field[1], 0));
    }
}

static NSMutableDictionary *SSReadPath(NSString *path, NSError **error) {
    NSData *data = [NSData dataWithContentsOfFile:path options:0 error:error];
    return data ? [SSSaveCodec decodeSaveData:data error:error] : nil;
}

static BOOL SSWriteDocument(NSDictionary *document, NSString *output, NSError **error) {
    NSData *encoded = [SSSaveCodec encodeSaveDictionary:document error:error];
    NSMutableDictionary *verified = encoded ? [SSSaveCodec decodeSaveData:encoded error:error] : nil;
    return verified && SSJSONEquivalent(document, verified) &&
        [encoded writeToFile:output options:NSDataWritingAtomic error:error];
}

static NSString *SSFirstDifference(id left, id right, NSString *path) {
    if ([left isKindOfClass:[NSNumber class]] && [right isKindOfClass:[NSNumber class]] &&
        SSJSONEquivalent(left, right)) return nil;
    if ([left isKindOfClass:[NSDictionary class]] && [right isKindOfClass:[NSDictionary class]]) {
        NSDictionary *leftDictionary = left;
        NSDictionary *rightDictionary = right;
        if (leftDictionary.count != rightDictionary.count) {
            return [NSString stringWithFormat:@"%@：键数量 %lu != %lu", path,
                    (unsigned long)leftDictionary.count, (unsigned long)rightDictionary.count];
        }
        for (NSString *key in leftDictionary) {
            if (!rightDictionary[key]) return [NSString stringWithFormat:@"%@.%@：右侧缺少键", path, key];
            NSString *difference = SSFirstDifference(leftDictionary[key], rightDictionary[key],
                                                     [path stringByAppendingFormat:@".%@", key]);
            if (difference) return difference;
        }
        return nil;
    }
    if ([left isKindOfClass:[NSArray class]] && [right isKindOfClass:[NSArray class]]) {
        NSArray *leftArray = left;
        NSArray *rightArray = right;
        if (leftArray.count != rightArray.count) {
            return [NSString stringWithFormat:@"%@：数组长度 %lu != %lu", path,
                    (unsigned long)leftArray.count, (unsigned long)rightArray.count];
        }
        for (NSUInteger index = 0; index < leftArray.count; index++) {
            NSString *difference = SSFirstDifference(leftArray[index], rightArray[index],
                                                     [path stringByAppendingFormat:@"[%lu]", (unsigned long)index]);
            if (difference) return difference;
        }
        return nil;
    }
    if (![left isEqual:right]) {
        return [NSString stringWithFormat:@"%@：%@ (%@) != %@ (%@)", path,
                left, NSStringFromClass([left class]), right, NSStringFromClass([right class])];
    }
    return nil;
}

static BOOL SSSelfTest(NSError **error) {
    SSSetEnglishLanguage(NO);
    if (![SSL(@"中文", @"English") isEqualToString:@"中文"]) return NO;
    SSSetEnglishLanguage(YES);
    if (![SSL(@"中文", @"English") isEqualToString:@"English"]) return NO;
    for (NSDictionary *destination in SSSafeTeleportDestinations()) {
        if (![destination[@"titleEN"] length]) return NO;
    }
    for (NSDictionary *crest in SSCrestDefinitions()) {
        if (![crest[@"titleEN"] length]) return NO;
    }
    SSSetEnglishLanguage(NO);

    NSMutableDictionary *playerData = [@{
        @"geo": @321, @"ShellShards": @77, @"health": @5,
        @"maxHealth": @5, @"maxHealthBase": @5,
        @"silk": @9, @"silkMax": @9, @"name": @"黄蜂", @"flag": @YES,
        @"hasQuill": @NO, @"permadeathMode": @0,
        @"act2Started": @NO, @"blackThreadWorld": @NO, @"atBench": @NO,
        @"CollectedToolMetal": @NO, @"CollectedCommonSpine": @NO,
        @"HasSeenShellShards": @NO,
        @"Collectables": @{@"savedData": @[]},
        @"Tools": @{@"savedData": @[]},
        @"ToolEquips": @{@"savedData": @[]},
        @"UnlockedExtraYellowSlot": @NO, @"UnlockedExtraBlueSlot": @NO,
        @"CurrentCrestID": @"Hunter",
        @"respawnScene": @"Test", @"respawnMarkerName": @"OldMarker",
        @"respawnType": @0, @"mapZone": @1, @"extraRestZone": @0
    } mutableCopy];

    for (NSString *field in SSAllMapFieldNames()) playerData[field] = @NO;
    for (NSString *field in SSAllMapPinFieldNames()) playerData[field] = @NO;
    for (NSString *field in SSAllMapMarkerFieldNames()) playerData[field] = @NO;
    for (NSString *field in SSTraversalAbilityFieldNames()) playerData[field] = @NO;
    for (NSString *field in SSSilkSkillFieldNames()) playerData[field] = @NO;
    for (NSDictionary *boss in SSBossPracticeDefinitions()) {
        NSString *field = boss[@"defeatField"];
        if (field.length) playerData[field] = @NO;
    }

    NSDictionary *source = @{
        @"playerData": playerData,
        @"sceneData": @{@"sceneName": @"Test"}
    };
    NSData *encoded = [SSSaveCodec encodeSaveDictionary:source error:error];
    if (!encoded) return NO;
    NSMutableDictionary *decoded = [SSSaveCodec decodeSaveData:encoded error:error];
    if (!decoded || ![decoded isEqualToDictionary:source]) return NO;

    if (!SSUnlockAllMaps(decoded, YES, error) ||
        !SSBooleanField(decoded, @"mapAllRooms", NO) ||
        !SSBooleanField(decoded, @"HasAbyssMap", NO) ||
        !SSBooleanField(decoded, @"hasPinCocoon", NO) ||
        !SSBooleanField(decoded, @"hasMarker_e", NO) ||
        !SSBooleanField(decoded, @"hasQuill", NO)) return NO;

    NSUInteger changed = 0;
    NSUInteger addedTools = 0;
    if (!SSUnlockAbilities(decoded, YES, &changed, &addedTools, error) ||
        changed != SSTraversalAbilityFieldNames().count + SSSilkSkillFieldNames().count ||
        addedTools != SSSilkSkillFieldNames().count) return NO;
    for (NSString *field in SSTraversalAbilityFieldNames()) {
        if (!SSBooleanField(decoded, field, NO)) return NO;
    }
    for (NSString *field in SSSilkSkillFieldNames()) {
        if (!SSBooleanField(decoded, field, NO)) return NO;
    }

    if (!SSSetCollectableAmount(decoded, @"Tool Metal", 99, error) ||
        !SSSetCollectableAmount(decoded, @"Materium", 88, error) ||
        !SSSetCollectableAmount(decoded, @"Pale_Oil", 7, error) ||
        !SSSetCollectableAmount(decoded, @"Great Shard", 10, error) ||
        !SSSetCollectableAmount(decoded, @"Common Spine", 66, error) ||
        SSCollectableAmount(decoded, @"Tool Metal", -1) != 99 ||
        SSCollectableAmount(decoded, @"Materium", -1) != 88 ||
        SSCollectableAmount(decoded, @"Pale_Oil", -1) != 7 ||
        SSCollectableAmount(decoded, @"Great Shard", -1) != 10 ||
        SSCollectableAmount(decoded, @"Common Spine", -1) != 66) return NO;
    if (!SSUnlockPermanentTools(decoded, &changed, &addedTools, error) || addedTools == 0) return NO;
    NSUInteger addedCrests = 0;
    if (!SSUnlockAllCrests(decoded, &changed, &addedCrests, error) ||
        addedCrests != SSCrestDefinitions().count ||
        ![decoded[@"playerData"][@"UnlockedExtraYellowSlot"] boolValue] ||
        ![decoded[@"playerData"][@"UnlockedExtraBlueSlot"] boolValue] ||
        ![decoded[@"playerData"][@"CurrentCrestID"] isEqualToString:@"Hunter"]) return NO;
    for (NSDictionary *definition in SSCrestDefinitions()) {
        NSPredicate *matchingName = [NSPredicate predicateWithFormat:@"Name == %@", definition[@"name"]];
        NSArray *matches = [decoded[@"playerData"][@"ToolEquips"][@"savedData"]
            filteredArrayUsingPredicate:matchingName];
        if (matches.count != 1 || ![matches.firstObject[@"Data"][@"IsUnlocked"] boolValue] ||
            [matches.firstObject[@"Data"][@"Slots"] count] != [definition[@"slots"] count]) return NO;
        for (NSDictionary *slot in matches.firstObject[@"Data"][@"Slots"]) {
            if (![slot[@"IsUnlocked"] boolValue]) return NO;
        }
    }

    NSArray<NSDictionary *> *bosses = SSBossPracticeDefinitions();
    if (bosses.count < 45) return NO;
    NSMutableSet<NSString *> *bossIDs = [NSMutableSet set];
    NSMutableSet<NSString *> *runtimeBosses = [NSMutableSet set];
    NSMutableSet<NSString *> *navigationOnlyBosses = [NSMutableSet set];
    NSMutableSet<NSString *> *destinationIDs = [NSMutableSet set];
    NSMutableDictionary<NSString *, NSDictionary *> *destinationsByID =
        [NSMutableDictionary dictionary];
    for (NSDictionary *destination in SSSafeTeleportDestinations()) {
        [destinationIDs addObject:destination[@"id"]];
        destinationsByID[destination[@"id"]] = destination;
    }
    for (NSDictionary *boss in bosses) {
        NSString *bossID = boss[@"id"];
        if (!bossID.length || ![boss[@"imageTitle"] length] || [bossIDs containsObject:bossID] ||
            ![destinationIDs containsObject:boss[@"destination"]] ||
            [boss[@"act"] integerValue] < 1 || [boss[@"act"] integerValue] > 3) return NO;
        [bossIDs addObject:bossID];
        NSString *runtimeBoss = boss[@"runtimeBoss"];
        if (runtimeBoss.length) {
            if ([runtimeBosses containsObject:runtimeBoss]) return NO;
            [runtimeBosses addObject:runtimeBoss];
        } else {
            [navigationOnlyBosses addObject:bossID];
        }
        if (!SSPrepareBossPractice(decoded, bossID, error)) return NO;
        NSDictionary *preparedPlayerData = decoded[@"playerData"];
        NSDictionary *destination = destinationsByID[boss[@"destination"]];
        if (![preparedPlayerData[@"respawnScene"] isEqualToString:destination[@"scene"]] ||
            ![preparedPlayerData[@"respawnMarkerName"] isEqualToString:@"RestBench"] ||
            [preparedPlayerData[@"respawnType"] integerValue] != 1 ||
            [preparedPlayerData[@"mapZone"] integerValue] != [destination[@"mapZone"] integerValue] ||
            [preparedPlayerData[@"extraRestZone"] integerValue] !=
                [destination[@"extraRestZone"] integerValue] ||
            ![preparedPlayerData[@"atBench"] boolValue]) return NO;
    }
    if (runtimeBosses.count != 45 ||
        ![navigationOnlyBosses isEqualToSet:[NSSet setWithArray:@[
            @"summoned_saviour", @"plasmified_zango"
        ]]]) return NO;
    if (![decoded[@"playerData"][@"respawnMarkerName"] isEqualToString:@"RestBench"]) return NO;

    if (!SSTeleportToDestination(decoded, @"abyss", error) ||
        ![decoded[@"playerData"][@"respawnScene"] isEqualToString:@"Abyss_12"] ||
        [decoded[@"playerData"][@"mapZone"] integerValue] != 37) return NO;

    NSData *roundTrip = [SSSaveCodec encodeSaveDictionary:decoded error:error];
    NSMutableDictionary *verified = roundTrip ? [SSSaveCodec decodeSaveData:roundTrip error:error] : nil;
    if (!verified || !SSJSONEquivalent(decoded, verified)) return NO;
    const uint8_t *bytes = roundTrip.bytes;
    return roundTrip.length > 23 && bytes[0] == 0 &&
        bytes[17] == 6 && bytes[roundTrip.length - 1] == 11;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 2) SSUsage();
        NSString *command = [NSString stringWithUTF8String:argv[1]];
        NSError *error = nil;
        BOOL success = YES;

        if ([command isEqualToString:@"selftest"]) {
            if (argc != 2) SSUsage();
            success = SSSelfTest(&error);
            if (success) puts("自测通过：AES、BinaryFormatter 封装和 JSON 往返一致。");
        } else if ([command isEqualToString:@"discover"]) {
            if (argc != 2) SSUsage();
            NSArray<NSDictionary *> *slots = [SSSaveStore discoverSlots:&error];
            success = slots.count > 0;
            for (NSDictionary *slot in slots) {
                printf("%s\t%s\n", [slot[@"displayName"] UTF8String],
                       [((NSURL *)slot[@"url"]).path UTF8String]);
            }
        } else if ([command isEqualToString:@"inspect"] || [command isEqualToString:@"verify"] ||
                   [command isEqualToString:@"dumpjson"]) {
            if (argc != 3) SSUsage();
            NSString *path = [NSString stringWithUTF8String:argv[2]];
            NSMutableDictionary *document = SSReadPath(path, &error);
            success = document != nil;
            if (success && [command isEqualToString:@"inspect"]) SSPrintSummary(document, path);
            if (success && [command isEqualToString:@"verify"]) printf("有效：%s\n", path.UTF8String);
            if (success && [command isEqualToString:@"dumpjson"]) {
                NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
                success = json != nil;
                if (success) printf("%s\n", json.UTF8String);
            }
        } else if ([command isEqualToString:@"roundtrip"]) {
            if (argc != 4) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSData *encoded = document ? [SSSaveCodec encodeSaveDictionary:document error:&error] : nil;
            NSMutableDictionary *verified = encoded ? [SSSaveCodec decodeSaveData:encoded error:&error] : nil;
            NSString *difference = verified ? SSFirstDifference(document, verified, @"$") : @"无法回读";
            if (difference) fprintf(stderr, "首个差异：%s\n", difference.UTF8String);
            success = verified && SSJSONEquivalent(document, verified) && !difference &&
                [encoded writeToFile:output options:NSDataWritingAtomic error:&error];
            if (success) printf("往返校验通过：%s\n", output.UTF8String);
        } else if ([command isEqualToString:@"storetest"]) {
            if (argc != 4) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSURL *root = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[3]] isDirectory:YES];
            NSURL *directory = [root URLByAppendingPathComponent:[NSString stringWithFormat:@"storetest-%@", NSUUID.UUID.UUIDString]
                                                      isDirectory:YES];
            NSURL *copy = [directory URLByAppendingPathComponent:@"user1.dat"];
            NSFileManager *manager = NSFileManager.defaultManager;
            success = [manager createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:&error] &&
                [manager copyItemAtURL:[NSURL fileURLWithPath:input] toURL:copy error:&error];
            NSDictionary *slot = @{@"url": copy, @"slot": @1, @"account": @"测试", @"displayName": @"测试存档"};
            NSMutableDictionary *document = success ? [SSSaveStore readSlot:slot error:&error] : nil;
            NSInteger expectedGeo = SSIntegerField(document, @"geo", 0) + 1;
            success = document && SSSetIntegerField(document, @"geo", expectedGeo, &error);
            NSURL *backup = success ? [SSSaveStore writeDictionary:document toSlot:slot error:&error] : nil;
            NSMutableDictionary *verified = backup ? [SSSaveStore readSlot:slot error:&error] : nil;
            success = backup && verified && SSIntegerField(verified, @"geo", -1) == expectedGeo &&
                [manager fileExistsAtPath:backup.path];
            if (success) printf("备份、原子替换与回读校验通过：%s\n", directory.path.UTF8String);
        } else if ([command isEqualToString:@"unlockmap"]) {
            if (argc != 4 && argc != 5) SSUsage();
            BOOL withMarkers = argc == 5 && strcmp(argv[4], "--with-markers") == 0;
            if (argc == 5 && !withMarkers) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            success = document && SSUnlockAllMaps(document, withMarkers, &error);
            NSData *encoded = success ? [SSSaveCodec encodeSaveDictionary:document error:&error] : nil;
            NSMutableDictionary *verified = encoded ? [SSSaveCodec decodeSaveData:encoded error:&error] : nil;
            success = verified && SSJSONEquivalent(document, verified) &&
                [encoded writeToFile:output options:NSDataWritingAtomic error:&error];
            if (success) {
                printf("全地图已写入测试副本%s：%s\n",
                       withMarkers ? "（含图钉与标记）" : "", output.UTF8String);
            }
        } else if ([command isEqualToString:@"teleport"]) {
            if (argc != 5) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSString *destination = [NSString stringWithUTF8String:argv[4]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            success = document && SSTeleportToDestination(document, destination, &error) &&
                SSWriteDocument(document, output, &error);
            if (success) printf("安全传送点已写入测试副本：%s\n", output.UTF8String);
        } else if ([command isEqualToString:@"unlockabilities"]) {
            if (argc != 4 && argc != 5) SSUsage();
            BOOL withSilkSkills = argc == 5 && strcmp(argv[4], "--with-silk-skills") == 0;
            if (argc == 5 && !withSilkSkills) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSUInteger changed = 0;
            NSUInteger added = 0;
            success = document && SSUnlockAbilities(document, withSilkSkills, &changed, &added, &error) &&
                SSWriteDocument(document, output, &error);
            if (success) {
                printf("能力已写入测试副本：更新 %lu 项，新增 %lu 条工具记录：%s\n",
                       (unsigned long)changed, (unsigned long)added, output.UTF8String);
            }
        } else if ([command isEqualToString:@"setmaterials"]) {
            if (argc < 6 || argc % 2 != 0) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSDictionary<NSString *, NSDictionary *> *mapping = @{
                @"--tool-metal": @{@"name": @"Tool Metal", @"max": @999},
                @"--materium": @{@"name": @"Materium", @"max": @999},
                @"--pale-oil": @{@"name": @"Pale_Oil", @"max": @99},
                @"--great-shard": @{@"name": @"Great Shard", @"max": @10},
                @"--common-spine": @{@"name": @"Common Spine", @"max": @999}
            };
            success = document != nil;
            for (int index = 4; success && index < argc; index += 2) {
                NSString *flag = [NSString stringWithUTF8String:argv[index]];
                NSDictionary *definition = mapping[flag];
                NSString *rawValue = [NSString stringWithUTF8String:argv[index + 1]];
                NSScanner *scanner = [NSScanner scannerWithString:rawValue];
                NSInteger value = 0;
                if (!definition || ![scanner scanInteger:&value] || !scanner.isAtEnd ||
                    value < 0 || value > [definition[@"max"] integerValue]) {
                    error = [NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
                        NSLocalizedDescriptionKey: [NSString stringWithFormat:@"材料参数无效：%@ %@。",
                                                     flag, rawValue]
                    }];
                    success = NO;
                    break;
                }
                success = SSSetCollectableAmount(document, definition[@"name"], value, &error);
            }
            if (success) success = SSWriteDocument(document, output, &error);
            if (success) printf("材料数量已写入测试副本：%s\n", output.UTF8String);
        } else if ([command isEqualToString:@"unlocktools"]) {
            if (argc != 4) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSUInteger changed = 0;
            NSUInteger added = 0;
            success = document && SSUnlockPermanentTools(document, &changed, &added, &error) &&
                SSWriteDocument(document, output, &error);
            if (success) {
                printf("常驻工具已写入测试副本：更新 %lu 项，新增 %lu 项：%s\n",
                       (unsigned long)changed, (unsigned long)added, output.UTF8String);
            }
        } else if ([command isEqualToString:@"unlockcrests"]) {
            if (argc != 4) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSUInteger changed = 0;
            NSUInteger added = 0;
            success = document && SSUnlockAllCrests(document, &changed, &added, &error) &&
                SSWriteDocument(document, output, &error);
            if (success) {
                printf("纹章与全部槽位已全面解锁：更新 %lu 项，新增 %lu 项：%s\n",
                       (unsigned long)changed, (unsigned long)added, output.UTF8String);
            }
        } else if ([command isEqualToString:@"listbosses"]) {
            if (argc != 2) SSUsage();
            for (NSDictionary *boss in SSBossPracticeDefinitions()) {
                NSString *runtimeBoss = boss[@"runtimeBoss"];
                printf("%s\t第%ld幕\t%s\t%s%s\n",
                       [boss[@"id"] UTF8String], (long)[boss[@"act"] integerValue],
                       [boss[@"title"] UTF8String],
                       runtimeBoss.length ? "独立直达：" : "安全长椅",
                       runtimeBoss.length ? runtimeBoss.UTF8String : "\t仅导航");
            }
        } else if ([command isEqualToString:@"practiceboss"]) {
            if (argc != 5) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSString *boss = [NSString stringWithUTF8String:argv[4]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            success = document && SSPrepareBossPractice(document, boss, &error) &&
                SSWriteDocument(document, output, &error);
            if (success) printf("Boss 练习出生点已写入测试副本：%s\n", output.UTF8String);
        } else if ([command isEqualToString:@"set"]) {
            if (argc < 4) SSUsage();
            NSString *input = [NSString stringWithUTF8String:argv[2]];
            NSString *output = [NSString stringWithUTF8String:argv[3]];
            NSMutableDictionary *document = SSReadPath(input, &error);
            NSDictionary<NSString *, NSString *> *mapping = @{
                @"--geo": @"geo", @"--shards": @"ShellShards", @"--health": @"health",
                @"--max-health": @"maxHealthBase", @"--silk": @"silk", @"--max-silk": @"silkMax"
            };
            for (int index = 4; document && index < argc; index += 2) {
                if (index + 1 >= argc) SSUsage();
                NSString *flag = [NSString stringWithUTF8String:argv[index]];
                NSString *key = mapping[flag];
                if (!key) SSUsage();
                NSInteger value = [[NSString stringWithUTF8String:argv[index + 1]] integerValue];
                if (!SSSetIntegerField(document, key, value, &error)) break;
                if ([key isEqualToString:@"maxHealthBase"]) SSSetIntegerField(document, @"maxHealth", value, &error);
            }
            NSData *encoded = document ? [SSSaveCodec encodeSaveDictionary:document error:&error] : nil;
            success = encoded && [encoded writeToFile:output options:NSDataWritingAtomic error:&error];
            if (success) SSPrintSummary(document, output);
        } else {
            SSUsage();
        }

        if (!success) {
            fprintf(stderr, "错误：%s\n", (error.localizedDescription ?: @"自测结果不一致").UTF8String);
            return 1;
        }
    }
    return 0;
}
