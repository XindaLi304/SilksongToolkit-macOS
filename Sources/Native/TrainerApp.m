#import <Cocoa/Cocoa.h>
#import "SilksongCore.h"
#import <math.h>

static NSString * const SSCustomGameRootDefaultsKey = @"CustomGameRoot";
static NSString * const SSManualSavePathDefaultsKey = @"ManualSavePath";
static NSString * const SSUILanguageDefaultsKey = @"UILanguage";

@interface SSAppDelegate : NSObject <NSApplicationDelegate>
@property NSWindow *window;
@property NSPopUpButton *languagePopup;
@property NSPopUpButton *slotPopup;
@property NSTextField *geoField;
@property NSTextField *shardsField;
@property NSTextField *healthField;
@property NSTextField *maxHealthField;
@property NSTextField *silkField;
@property NSTextField *maxSilkField;
@property NSTextField *toolMetalField;
@property NSTextField *materiumField;
@property NSTextField *paleOilField;
@property NSTextField *greatShardField;
@property NSTextField *commonSpineField;
@property NSPopUpButton *teleportPopup;
@property NSPopUpButton *bossPracticePopup;
@property NSImageView *bossImageView;
@property NSTextField *bossImageStatusLabel;
@property NSTextField *bossRouteStatusLabel;
@property NSButton *bossDirectButton;
@property NSButton *bossNavigationButton;
@property NSCache<NSString *, NSImage *> *bossImageCache;
@property NSUInteger bossImageRequestGeneration;
@property NSTextView *jsonView;
@property NSTextField *statusLabel;
@property NSTextField *warningLabel;
@property NSButton *writeButton;
@property NSButton *restoreButton;
@property NSButton *installFlightButton;
@property NSButton *launchFlightButton;
@property NSButton *uninstallFlightButton;
@property NSTextField *flightStatusLabel;
@property NSTextField *damageMultiplierField;
@property NSTextField *damageStatusLabel;
@property NSButton *launchDamageButton;
@property BOOL damageMultiplierInitialized;
@property NSTextField *gamePathLabel;
@property NSTask *flightOperationTask;
@property NSArray<NSDictionary *> *slots;
@property NSDictionary *selectedSlot;
@property NSMutableDictionary *document;
- (NSString *)localizedTitleForDefinition:(NSDictionary *)definition;
@end

static NSTextField *SSLabel(NSString *text, CGFloat size, NSFontWeight weight) {
    NSTextField *label = [NSTextField labelWithString:text];
    label.font = [NSFont systemFontOfSize:size weight:weight];
    label.lineBreakMode = NSLineBreakByWordWrapping;
    label.maximumNumberOfLines = 0;
    return label;
}

static NSButton *SSButton(NSString *title, id target, SEL action) {
    NSButton *button = [NSButton buttonWithTitle:title target:target action:action];
    button.bezelStyle = NSBezelStyleRounded;
    return button;
}

@implementation SSAppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSString *language = [NSUserDefaults.standardUserDefaults stringForKey:SSUILanguageDefaultsKey];
    if (language.length == 0) {
        NSString *preferredLanguage = NSLocale.preferredLanguages.firstObject ?: @"zh-Hans";
        language = [preferredLanguage hasPrefix:@"zh"] ? @"zh-Hans" : @"en";
    }
    SSSetEnglishLanguage([language isEqualToString:@"en"]);
    [self buildMenu];
    [self buildWindow];
    [self refreshSlots:nil];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }

- (void)buildMenu {
    NSMenu *mainMenu = [[NSMenu alloc] init];
    NSMenuItem *appItem = [[NSMenuItem alloc] init];
    [mainMenu addItem:appItem];
    NSMenu *appMenu = [[NSMenu alloc] init];
    [appMenu addItemWithTitle:SSL(@"关于丝之歌修改器", @"About Silksong Toolkit")
                       action:@selector(orderFrontStandardAboutPanel:)
                keyEquivalent:@""];
    [appMenu addItemWithTitle:SSL(@"使用说明", @"User Guide")
                       action:@selector(showUserGuide:)
                keyEquivalent:@"?"];
    [appMenu addItem:[NSMenuItem separatorItem]];
    [appMenu addItemWithTitle:SSL(@"退出丝之歌修改器", @"Quit Silksong Toolkit")
                       action:@selector(terminate:)
                keyEquivalent:@"q"];
    appItem.submenu = appMenu;
    NSApp.mainMenu = mainMenu;
}

- (void)showUserGuide:(id)sender {
    (void)sender;
    NSURL *guide = [NSBundle.mainBundle
        URLForResource:(SSIsEnglishLanguage() ? @"UserGuide" : @"使用说明")
         withExtension:@"md"];
    if (guide) {
        [NSWorkspace.sharedWorkspace openURL:guide];
    } else {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: SSL(@"应用包中缺少使用说明。", @"The user guide is missing from the app bundle.")
        }]];
    }
}

- (void)languageChanged:(NSPopUpButton *)sender {
    NSString *requestedLanguage = sender.selectedItem.representedObject;
    BOOL requestedEnglish = [requestedLanguage isEqualToString:@"en"];
    if (requestedEnglish == SSIsEnglishLanguage()) return;

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"切换界面语言？", @"Switch interface language?");
    alert.informativeText = SSL(
        @"界面会立即重新载入。尚未点击“写入修改”的输入内容将被当前存档重新覆盖。",
        @"The interface will reload immediately. Any input that has not been written will be replaced with the current save data.");
    [alert addButtonWithTitle:SSL(@"切换", @"Switch")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) {
        [sender selectItemAtIndex:(SSIsEnglishLanguage() ? 1 : 0)];
        return;
    }

    NSString *selectedPath = [((NSURL *)self.selectedSlot[@"url"]) path];
    NSWindow *oldWindow = self.window;
    SSSetEnglishLanguage(requestedEnglish);
    [NSUserDefaults.standardUserDefaults setObject:(requestedEnglish ? @"en" : @"zh-Hans")
                                            forKey:SSUILanguageDefaultsKey];
    self.damageMultiplierInitialized = NO;
    self.bossImageRequestGeneration++;
    [self buildMenu];
    [self buildWindow];
    [self refreshSlots:nil];

    if (selectedPath.length) {
        for (NSUInteger index = 0; index < self.slots.count; index++) {
            NSURL *slotURL = self.slots[index][@"url"];
            if ([slotURL.path isEqualToString:selectedPath]) {
                [self.slotPopup selectItemAtIndex:(NSInteger)index];
                self.selectedSlot = self.slots[index];
                [self loadSelected];
                [self updateGameState];
                break;
            }
        }
    }
    [self.window makeKeyAndOrderFront:nil];
    [oldWindow close];
}

- (void)buildWindow {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 920, 820)
                                              styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable |
                                                        NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = SSL(@"丝之歌修改器", @"Silksong Toolkit");
    self.window.minSize = NSMakeSize(780, 680);
    [self.window center];

    NSScrollView *pageScroll = [[NSScrollView alloc] init];
    pageScroll.hasVerticalScroller = YES;
    pageScroll.drawsBackground = NO;
    pageScroll.translatesAutoresizingMaskIntoConstraints = NO;

    NSView *page = [[NSView alloc] init];
    page.translatesAutoresizingMaskIntoConstraints = NO;
    pageScroll.documentView = page;
    self.window.contentView = pageScroll;

    NSStackView *stack = [[NSStackView alloc] init];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 16;
    stack.edgeInsets = NSEdgeInsetsMake(22, 24, 24, 24);
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [page addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [page.widthAnchor constraintEqualToAnchor:pageScroll.contentView.widthAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:page.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:page.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:page.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:page.bottomAnchor],
        [stack.widthAnchor constraintGreaterThanOrEqualToConstant:700]
    ]];

    NSStackView *header = [NSStackView stackViewWithViews:@[]];
    header.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    header.spacing = 14;
    NSTextField *icon = SSLabel(@"🪡", 34, NSFontWeightRegular);
    NSStackView *titles = [NSStackView stackViewWithViews:@[
        SSLabel(SSL(@"丝之歌修改器", @"Silksong Toolkit"), 28, NSFontWeightBold),
        SSLabel(SSL(@"macOS 通用版 · 自动备份 · 修改前预览 · 无需 sudo",
                    @"Universal macOS app · Automatic backups · Preview before writing · No sudo"),
                13,
                NSFontWeightRegular)
    ]];
    titles.orientation = NSUserInterfaceLayoutOrientationVertical;
    titles.alignment = NSLayoutAttributeLeading;
    titles.spacing = 3;
    [header addArrangedSubview:icon];
    [header addArrangedSubview:titles];
    [header addArrangedSubview:[NSView new]];
    self.languagePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [self.languagePopup addItemWithTitle:@"简体中文"];
    self.languagePopup.lastItem.representedObject = @"zh-Hans";
    [self.languagePopup addItemWithTitle:@"English"];
    self.languagePopup.lastItem.representedObject = @"en";
    [self.languagePopup selectItemAtIndex:(SSIsEnglishLanguage() ? 1 : 0)];
    self.languagePopup.target = self;
    self.languagePopup.action = @selector(languageChanged:);
    self.languagePopup.toolTip = SSL(@"切换界面语言", @"Switch interface language");
    [self.languagePopup.widthAnchor constraintEqualToConstant:126].active = YES;
    [header addArrangedSubview:self.languagePopup];
    [header.widthAnchor constraintEqualToAnchor:stack.widthAnchor constant:-48].active = YES;
    [stack addArrangedSubview:header];

    NSBox *saveBox = [self boxWithTitle:SSL(@"本机存档", @"Local Save")];
    NSStackView *saveRow = [NSStackView stackViewWithViews:@[]];
    saveRow.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    saveRow.spacing = 10;
    saveRow.translatesAutoresizingMaskIntoConstraints = NO;
    self.slotPopup = [[NSPopUpButton alloc] init];
    self.slotPopup.target = self;
    self.slotPopup.action = @selector(slotChanged:);
    [self.slotPopup.widthAnchor constraintGreaterThanOrEqualToConstant:380].active = YES;
    [saveRow addArrangedSubview:self.slotPopup];
    [saveRow addArrangedSubview:SSButton(SSL(@"刷新", @"Refresh"), self, @selector(refreshSlots:))];
    [saveRow addArrangedSubview:SSButton(SSL(@"手动选择存档…", @"Choose Save File…"), self, @selector(chooseSaveFile:))];
    [saveRow addArrangedSubview:SSButton(SSL(@"在访达中显示", @"Show in Finder"), self, @selector(showInFinder:))];
    [self setContent:saveRow forBox:saveBox];
    [stack addArrangedSubview:saveBox];

    self.warningLabel = SSLabel(@"", 13, NSFontWeightMedium);
    self.warningLabel.textColor = NSColor.systemOrangeColor;
    self.warningLabel.hidden = YES;
    [stack addArrangedSubview:self.warningLabel];

    NSStackView *basicTabStack = [self featureStack];
    NSStackView *routeTabStack = [self featureStack];
    NSStackView *runtimeTabStack = [self featureStack];
    NSStackView *advancedTabStack = [self featureStack];
    NSTabView *featureTabs = [[NSTabView alloc] init];
    featureTabs.translatesAutoresizingMaskIntoConstraints = NO;
    NSArray<NSString *> *tabTitles = @[
        SSL(@"资源与探索", @"Resources & Exploration"),
        SSL(@"Boss 练习", @"Boss Practice"),
        SSL(@"运行时增强", @"Runtime Enhancements"),
        SSL(@"高级", @"Advanced")
    ];
    NSArray<NSStackView *> *tabStacks = @[basicTabStack, routeTabStack, runtimeTabStack, advancedTabStack];
    for (NSUInteger index = 0; index < tabTitles.count; index++) {
        NSTabViewItem *item = [[NSTabViewItem alloc] initWithIdentifier:tabTitles[index]];
        item.label = tabTitles[index];
        item.view = [self scrollViewForFeatureStack:tabStacks[index]];
        [featureTabs addTabViewItem:item];
    }
    [featureTabs.heightAnchor constraintEqualToConstant:590].active = YES;

    NSBox *valueBox = [self boxWithTitle:SSL(@"常用数值", @"Common Values")];
    self.geoField = [self numberField];
    self.shardsField = [self numberField];
    self.healthField = [self numberField];
    self.maxHealthField = [self numberField];
    self.silkField = [self numberField];
    self.maxSilkField = [self numberField];
    self.damageMultiplierField = [NSTextField textFieldWithString:@"1"];
    self.damageMultiplierField.alignment = NSTextAlignmentRight;
    NSGridView *grid = [NSGridView gridViewWithViews:@[
        @[[self fieldLabel:SSL(@"念珠", @"Rosaries") detail:@"playerData.geo"], self.geoField,
          [self fieldLabel:SSL(@"甲壳碎片", @"Shell Shards") detail:@"playerData.ShellShards"], self.shardsField],
        @[[self fieldLabel:SSL(@"当前生命", @"Current Health") detail:@"playerData.health"], self.healthField,
          [self fieldLabel:SSL(@"最大生命", @"Maximum Health") detail:SSL(@"maxHealth / maxHealthBase（1–999）", @"maxHealth / maxHealthBase (1–999)")], self.maxHealthField],
        @[[self fieldLabel:SSL(@"当前丝", @"Current Silk") detail:@"playerData.silk"], self.silkField,
          [self fieldLabel:SSL(@"最大丝", @"Maximum Silk") detail:@"playerData.silkMax"], self.maxSilkField],
        @[[self fieldLabel:SSL(@"攻击倍率", @"Damage Multiplier") detail:SSL(@"运行时增强（1–100）", @"Runtime enhancement (1–100)")], self.damageMultiplierField,
          [NSView new], [NSView new]]
    ]];
    grid.rowSpacing = 12;
    grid.columnSpacing = 12;
    [grid columnAtIndex:1].width = 110;
    [grid columnAtIndex:3].width = 110;
    NSStackView *valueStack = [NSStackView stackViewWithViews:@[
        grid,
        SSLabel(SSL(@"攻击倍率与其他数值一起点击顶部“写入修改”；1 倍会关闭攻击插件。倍率只在“攻击增强启动游戏”时生效，不写入 userN.dat。",
                    @"Apply the damage multiplier together with other values using “Write Changes” above. A value of 1 disables the damage plugin. It only applies when launching with “Launch with Damage Boost” and is not written to userN.dat."),
                11,
                NSFontWeightRegular)
    ]];
    valueStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    valueStack.alignment = NSLayoutAttributeLeading;
    valueStack.spacing = 9;
    [self setContent:valueStack forBox:valueBox];
    [basicTabStack addArrangedSubview:valueBox];

    NSStackView *actions = [NSStackView stackViewWithViews:@[]];
    actions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    actions.spacing = 10;
    [actions addArrangedSubview:SSButton(SSL(@"资源预设", @"Resource Preset"), self, @selector(maxResources:))];
    [actions addArrangedSubview:SSButton(SSL(@"补满生命与丝", @"Refill Health & Silk"), self, @selector(refillVitals:))];
    [actions addArrangedSubview:SSButton(SSL(@"超高生命 999", @"Extreme Health 999"), self, @selector(maximumHealthPreset:))];
    [actions addArrangedSubview:[NSView new]];
    self.restoreButton = SSButton(SSL(@"还原最近备份", @"Restore Latest Backup"), self, @selector(restoreLatest:));
    self.writeButton = SSButton(SSL(@"写入修改", @"Write Changes"), self, @selector(applyChanges:));
    self.writeButton.keyEquivalent = @"\r";
    [actions addArrangedSubview:self.restoreButton];
    [actions addArrangedSubview:self.writeButton];
    [stack addArrangedSubview:actions];

    self.statusLabel = SSLabel(SSL(@"正在查找本机存档…", @"Looking for local saves…"), 12, NSFontWeightRegular);
    self.statusLabel.textColor = NSColor.secondaryLabelColor;
    self.statusLabel.selectable = YES;
    [stack addArrangedSubview:self.statusLabel];
    [stack addArrangedSubview:featureTabs];

    NSBox *teleportBox = [self boxWithTitle:SSL(@"安全传送（修改下次载入位置）", @"Safe Teleport (Next Load Position)")];
    NSStackView *teleportStack = [NSStackView stackViewWithViews:@[]];
    teleportStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    teleportStack.alignment = NSLayoutAttributeLeading;
    teleportStack.spacing = 9;
    [teleportStack addArrangedSubview:SSLabel(SSL(@"选择一个已核对过长椅对象的场景，把下次载入点改到该长椅；不会解锁任务或切换当前幕。",
                                                   @"Choose a verified bench scene for the next load. This does not unlock quests or change the current act."),
                                               13,
                                               NSFontWeightRegular)];
    [teleportStack addArrangedSubview:SSLabel(SSL(@"后期地点可能造成区域剧透。预设只会写入编辑器，仍需点击上方“写入修改”。",
                                                   @"Late-game destinations may contain location spoilers. The preset only updates the editor until you click “Write Changes”."),
                                               12,
                                               NSFontWeightRegular)];
    NSStackView *teleportActions = [NSStackView stackViewWithViews:@[]];
    teleportActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    teleportActions.spacing = 10;
    self.teleportPopup = [[NSPopUpButton alloc] init];
    [self.teleportPopup.widthAnchor constraintGreaterThanOrEqualToConstant:310].active = YES;
    for (NSDictionary *destination in SSSafeTeleportDestinations()) {
        [self.teleportPopup addItemWithTitle:[self localizedTitleForDefinition:destination]];
        self.teleportPopup.lastItem.representedObject = destination[@"id"];
    }
    [teleportActions addArrangedSubview:self.teleportPopup];
    [teleportActions addArrangedSubview:SSButton(SSL(@"填入安全传送", @"Prepare Safe Teleport"), self, @selector(prepareSafeTeleport:))];
    [teleportStack addArrangedSubview:teleportActions];
    [self setContent:teleportStack forBox:teleportBox];
    [basicTabStack addArrangedSubview:teleportBox];

    NSBox *abilityBox = [self boxWithTitle:SSL(@"能力解锁（修改存档）", @"Ability Unlocks (Save Edit)")];
    NSStackView *abilityStack = [NSStackView stackViewWithViews:@[]];
    abilityStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    abilityStack.alignment = NSLayoutAttributeLeading;
    abilityStack.spacing = 9;
    [abilityStack addArrangedSubview:SSLabel(SSL(@"可解锁冲刺、漂浮、蹬墙、织音针、飞针冲刺、二段跳与超级跳等移动能力。",
                                                  @"Unlock movement abilities including dash, float, wall jump, Needolin, needle dash, double jump, and super jump."),
                                              13,
                                              NSFontWeightRegular)];
    [abilityStack addArrangedSubview:SSLabel(SSL(@"“移动能力 + 全部丝技”还会补齐六种丝技及对应工具记录；不会完成取得能力的剧情或任务。",
                                                  @"“Movement + All Silk Skills” also adds all six Silk Skills and their tool records. It does not complete their story or quest events."),
                                              12,
                                              NSFontWeightRegular)];
    NSStackView *abilityActions = [NSStackView stackViewWithViews:@[]];
    abilityActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    abilityActions.spacing = 10;
    [abilityActions addArrangedSubview:SSButton(SSL(@"解锁全部移动能力", @"Unlock All Movement"), self, @selector(unlockTraversalAbilities:))];
    [abilityActions addArrangedSubview:SSButton(SSL(@"移动能力 + 全部丝技", @"Movement + All Silk Skills"), self, @selector(unlockAllAbilities:))];
    [abilityStack addArrangedSubview:abilityActions];
    [self setContent:abilityStack forBox:abilityBox];
    [basicTabStack insertArrangedSubview:abilityBox atIndex:1];

    NSBox *materialBox = [self boxWithTitle:SSL(@"材料、工具与纹章（修改存档）", @"Materials, Tools & Crests (Save Edit)")];
    NSStackView *materialStack = [NSStackView stackViewWithViews:@[]];
    materialStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    materialStack.alignment = NSLayoutAttributeLeading;
    materialStack.spacing = 10;
    [materialStack addArrangedSubview:SSLabel(SSL(@"修改五种常用制作/升级材料；也可独立解锁常驻工具、全部纹章与蜕形槽位。",
                                                   @"Edit five common crafting and upgrade materials, or unlock permanent tools, every crest, and all Architect slots."),
                                               13,
                                               NSFontWeightRegular)];
    self.toolMetalField = [self numberField];
    self.materiumField = [self numberField];
    self.paleOilField = [self numberField];
    self.greatShardField = [self numberField];
    self.commonSpineField = [self numberField];
    NSGridView *materialGrid = [NSGridView gridViewWithViews:@[
        @[[self fieldLabel:SSL(@"工具金属", @"Tool Metal") detail:SSL(@"Tool Metal（0–999）", @"Tool Metal (0–999)")], self.toolMetalField,
          [self fieldLabel:SSL(@"材料质", @"Materium") detail:SSL(@"Materium（0–999）", @"Materium (0–999)")], self.materiumField],
        @[[self fieldLabel:SSL(@"苍白油", @"Pale Oil") detail:SSL(@"Pale_Oil（0–99）", @"Pale_Oil (0–99)")], self.paleOilField,
          [self fieldLabel:SSL(@"巨型碎片", @"Great Shard") detail:SSL(@"Great Shard（0–10）", @"Great Shard (0–10)")], self.greatShardField],
        @[[self fieldLabel:SSL(@"普通棘刺", @"Common Spine") detail:SSL(@"Common Spine（0–999）", @"Common Spine (0–999)")], self.commonSpineField,
          [NSView new], [NSView new]]
    ]];
    materialGrid.rowSpacing = 12;
    materialGrid.columnSpacing = 12;
    [materialGrid columnAtIndex:1].width = 110;
    [materialGrid columnAtIndex:3].width = 110;
    [materialStack addArrangedSubview:materialGrid];
    NSStackView *materialActions = [NSStackView stackViewWithViews:@[]];
    materialActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    materialActions.spacing = 10;
    [materialActions addArrangedSubview:SSButton(SSL(@"材料预设", @"Material Preset"), self, @selector(maxMaterials:))];
    [materialActions addArrangedSubview:SSButton(SSL(@"解锁常驻工具 + 补基础弹药", @"Unlock Permanent Tools + Ammo"), self, @selector(unlockPermanentTools:))];
    [materialActions addArrangedSubview:SSButton(SSL(@"全面解锁纹章 + 全部槽位", @"Unlock All Crests + Slots"), self, @selector(unlockAllCrests:))];
    [materialStack addArrangedSubview:materialActions];
    [self setContent:materialStack forBox:materialBox];
    [basicTabStack insertArrangedSubview:materialBox atIndex:1];

    NSBox *bossBox = [self boxWithTitle:SSL(@"独立 Boss 训练", @"Standalone Boss Practice")];
    NSStackView *bossStack = [NSStackView stackViewWithViews:@[]];
    bossStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    bossStack.alignment = NSLayoutAttributeLeading;
    bossStack.spacing = 9;
    [bossStack addArrangedSubview:SSLabel(SSL(@"45 场战斗可绕过幕数、任务和击败状态，自动载入所选存档后直接进入独立 Boss 实例。",
                                              @"Forty-five fights bypass act, quest, and defeat requirements, then load the selected save directly into a standalone Boss instance."),
                                          13,
                                          NSFontWeightRegular)];
    [bossStack addArrangedSubview:SSLabel(SSL(@"胜利或死亡并安全返回后会自动弹出“下一场 Boss”菜单，不必退出游戏；支持鼠标、键盘和手柄，F7 可关闭或重新打开。训练期间屏蔽存档写入，并在每场结束后恢复原场景与角色状态。",
                                              @"After a win or death returns you safely, the next-Boss menu opens automatically—no restart required. Mouse, keyboard, and controller are supported; press F7 to hide or reopen it. Save writes are blocked during practice, and your original scene and character state are restored after each fight."),
                                          12,
                                          NSFontWeightRegular)];
    [bossStack addArrangedSubview:SSLabel(SSL(@"首次使用会从 Thunderstore 下载并校验 Pantheon of Pharloom 1.3.2；连续菜单仍可选择未完成剧情或未击败的 Boss。",
                                              @"On first use, Pantheon of Pharloom 1.3.2 is downloaded from Thunderstore and verified. The continuous menu can still select Bosses whose story or defeat state is incomplete."),
                                          12,
                                          NSFontWeightRegular)];
    [bossStack addArrangedSubview:SSLabel(SSL(@"受召救主和质化赞戈暂时没有可验证的独立实例，只保留安全长椅导航；不会伪造任务链。",
                                              @"The Summoned Saviour and Verdant Zango currently have no verified standalone instance, so only safe-bench navigation is available. Quest chains are never fabricated."),
                                          12,
                                          NSFontWeightRegular)];
    NSTextField *bossRecoveryLabel = SSLabel(SSL(@"若曾使用 v2.2.0 或 v2.3.0 的“近场”版本并出现无法移动或技能失效，请完全退出游戏后点击“修复旧版异常落点”。",
                                                  @"If a v2.2.0 or v2.3.0 “nearby spawn” build left movement or skills disabled, fully quit the game and click “Repair Legacy Spawn”."),
                                              12,
                                              NSFontWeightSemibold);
    bossRecoveryLabel.textColor = NSColor.systemOrangeColor;
    [bossStack addArrangedSubview:bossRecoveryLabel];
    self.bossImageCache = [[NSCache alloc] init];
    self.bossImageCache.countLimit = 20;
    self.bossImageView = [[NSImageView alloc] init];
    self.bossImageView.imageScaling = NSImageScaleProportionallyUpOrDown;
    self.bossImageView.imageAlignment = NSImageAlignCenter;
    self.bossImageView.imageFrameStyle = NSImageFramePhoto;
    self.bossImageView.image = [NSImage imageWithSystemSymbolName:@"photo"
                                         accessibilityDescription:SSL(@"Boss 图片", @"Boss image")];
    [self.bossImageView.widthAnchor constraintEqualToConstant:520].active = YES;
    [self.bossImageView.heightAnchor constraintEqualToConstant:250].active = YES;
    [bossStack addArrangedSubview:self.bossImageView];
    self.bossImageStatusLabel = SSLabel(SSL(@"正在准备 Boss 图片…", @"Preparing Boss image…"), 11, NSFontWeightRegular);
    self.bossImageStatusLabel.textColor = NSColor.secondaryLabelColor;
    [bossStack addArrangedSubview:self.bossImageStatusLabel];
    self.bossRouteStatusLabel = SSLabel(SSL(@"正在准备 Boss 路线…", @"Preparing Boss route…"), 12, NSFontWeightSemibold);
    self.bossRouteStatusLabel.textColor = NSColor.systemBlueColor;
    [bossStack addArrangedSubview:self.bossRouteStatusLabel];
    self.bossPracticePopup = [[NSPopUpButton alloc] init];
    self.bossPracticePopup.target = self;
    self.bossPracticePopup.action = @selector(bossSelectionChanged:);
    [self.bossPracticePopup.widthAnchor constraintGreaterThanOrEqualToConstant:520].active = YES;
    for (NSDictionary *boss in SSBossPracticeDefinitions()) {
        NSString *suffix = [boss[@"runtimeBoss"] length]
            ? @""
            : SSL(@" · 仅导航", @" · Navigation only");
        NSString *title = [NSString stringWithFormat:SSL(@"第%@幕 · %@%@", @"Act %@ · %@%@"),
                           boss[@"act"], [self localizedTitleForDefinition:boss], suffix];
        [self.bossPracticePopup addItemWithTitle:title];
        self.bossPracticePopup.lastItem.representedObject = boss[@"id"];
    }
    [bossStack addArrangedSubview:self.bossPracticePopup];
    NSStackView *bossActions = [NSStackView stackViewWithViews:@[]];
    bossActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    bossActions.spacing = 10;
    self.bossDirectButton =
        SSButton(SSL(@"直达 Boss 并启动", @"Launch Direct Boss Fight"), self, @selector(prepareBossPractice:));
    self.bossNavigationButton =
        SSButton(SSL(@"安全长椅导航", @"Safe Bench Navigation"), self, @selector(prepareBossNavigation:));
    [bossActions addArrangedSubview:self.bossDirectButton];
    [bossActions addArrangedSubview:self.bossNavigationButton];
    [bossActions addArrangedSubview:
        SSButton(SSL(@"修复旧版异常落点", @"Repair Legacy Spawn"), self, @selector(repairBossPracticeSpawn:))];
    [bossStack addArrangedSubview:bossActions];
    [self setContent:bossStack forBox:bossBox];
    [routeTabStack addArrangedSubview:bossBox];
    [self bossSelectionChanged:nil];

    NSBox *mapBox = [self boxWithTitle:SSL(@"全游戏地图解锁（修改存档）", @"Full Map Unlock (Save Edit)")];
    NSStackView *mapStack = [NSStackView stackViewWithViews:@[]];
    mapStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    mapStack.alignment = NSLayoutAttributeLeading;
    mapStack.spacing = 9;
    [mapStack addArrangedSubview:SSLabel(SSL(@"解锁全部 28 个区域地图与羽毛笔，包括后期区域；不改任务进度、场景状态或传送点。",
                                             @"Unlock all 28 area maps and the quill, including late-game areas, without changing quests, scene state, or respawn points."),
                                         13,
                                         NSFontWeightRegular)];
    [mapStack addArrangedSubview:SSLabel(SSL(@"第二个预设还会解锁商店、长椅、茧、跳蚤等图钉类别，以及全部彩色标记。两种预设都要再点击上方“写入修改”才会保存。",
                                             @"The second preset also unlocks pin categories for shops, benches, cocoons, fleas, and more, plus every colored marker. Both presets require “Write Changes” to save."),
                                         12,
                                         NSFontWeightRegular)];
    NSStackView *mapActions = [NSStackView stackViewWithViews:@[]];
    mapActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    mapActions.spacing = 10;
    [mapActions addArrangedSubview:SSButton(SSL(@"解锁全部区域地图", @"Unlock All Area Maps"), self, @selector(unlockAllMapAreas:))];
    [mapActions addArrangedSubview:SSButton(SSL(@"地图 + 全部图钉/标记", @"Maps + All Pins/Markers"), self, @selector(unlockAllMapMarkers:))];
    [mapStack addArrangedSubview:mapActions];
    [self setContent:mapStack forBox:mapBox];
    [basicTabStack insertArrangedSubview:mapBox atIndex:3];

    NSBox *gameBox = [self boxWithTitle:SSL(@"游戏安装位置", @"Game Installation")];
    NSStackView *gameStack = [NSStackView stackViewWithViews:@[]];
    gameStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    gameStack.alignment = NSLayoutAttributeLeading;
    gameStack.spacing = 9;
    [gameStack addArrangedSubview:SSLabel(SSL(@"修改器会扫描默认目录与 Steam 的 libraryfolders.vdf；只有飞行和攻击倍率需要定位游戏，存档修改不受影响。",
                                              @"The toolkit scans the default folder and Steam’s libraryfolders.vdf. Only flight and damage multiplier features need the game location; save editing is unaffected."),
                                          13,
                                          NSFontWeightRegular)];
    self.gamePathLabel = SSLabel(SSL(@"正在查找游戏…", @"Looking for the game…"), 12, NSFontWeightMedium);
    self.gamePathLabel.textColor = NSColor.secondaryLabelColor;
    self.gamePathLabel.selectable = YES;
    [gameStack addArrangedSubview:self.gamePathLabel];
    NSStackView *gameActions = [NSStackView stackViewWithViews:@[]];
    gameActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    gameActions.spacing = 10;
    [gameActions addArrangedSubview:SSButton(SSL(@"选择游戏目录…", @"Choose Game Folder…"), self, @selector(chooseGameDirectory:))];
    [gameActions addArrangedSubview:SSButton(SSL(@"恢复自动查找", @"Restore Auto-Detect"), self, @selector(useAutomaticGameDirectory:))];
    [gameActions addArrangedSubview:SSButton(SSL(@"在访达中显示", @"Show in Finder"), self, @selector(showGameInFinder:))];
    [gameStack addArrangedSubview:gameActions];
    [self setContent:gameStack forBox:gameBox];
    [runtimeTabStack addArrangedSubview:gameBox];

    NSBox *damageBox = [self boxWithTitle:SSL(@"攻击增强状态", @"Damage Boost Status")];
    NSStackView *damageStack = [NSStackView stackViewWithViews:@[]];
    damageStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    damageStack.alignment = NSLayoutAttributeLeading;
    damageStack.spacing = 9;
    [damageStack addArrangedSubview:SSLabel(SSL(@"攻击倍率已移到“资源与探索 → 常用数值”，与存档数值统一通过顶部“写入修改”应用。",
                                                @"The damage multiplier is under “Resources & Exploration → Common Values” and is applied with save values using “Write Changes” above."),
                                            13,
                                            NSFontWeightRegular)];
    [damageStack addArrangedSubview:SSLabel(SSL(@"倍率作用于针、丝技和工具，敌人伤害不变；从这里启动时只载入攻击增强，不会同时载入飞行模块。",
                                                @"The multiplier affects needle attacks, Silk Skills, and tools; enemy damage is unchanged. Launching here loads only the damage boost, not flight."),
                                            12,
                                            NSFontWeightRegular)];

    self.damageStatusLabel = SSLabel(SSL(@"正在检查攻击增强模块…", @"Checking the damage boost module…"), 12, NSFontWeightMedium);
    self.damageStatusLabel.textColor = NSColor.secondaryLabelColor;
    self.damageStatusLabel.selectable = YES;
    [damageStack addArrangedSubview:self.damageStatusLabel];

    NSStackView *damageActions = [NSStackView stackViewWithViews:@[]];
    damageActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    damageActions.spacing = 10;
    self.launchDamageButton = SSButton(SSL(@"攻击增强启动游戏", @"Launch with Damage Boost"), self, @selector(launchDamage:));
    [damageActions addArrangedSubview:self.launchDamageButton];
    [damageActions addArrangedSubview:SSButton(SSL(@"查看加载日志", @"View Loader Log"), self, @selector(showFlightLog:))];
    [damageStack addArrangedSubview:damageActions];
    [self setContent:damageStack forBox:damageBox];
    [runtimeTabStack addArrangedSubview:damageBox];

    NSBox *flightBox = [self boxWithTitle:SSL(@"飞行 / 穿墙模式（不修改存档）", @"Flight / Noclip Mode (No Save Edit)")];
    NSStackView *flightStack = [NSStackView stackViewWithViews:@[]];
    flightStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    flightStack.alignment = NSLayoutAttributeLeading;
    flightStack.spacing = 9;
    [flightStack addArrangedSubview:SSLabel(SSL(@"飞行模式通过 BepInEx 在游戏运行时控制角色物理。键盘按 F6 切换，方向键 / WASD 移动，按住冲刺键加速。",
                                                @"Flight mode uses BepInEx to control character physics at runtime. Press F6 to toggle, move with the arrow keys or WASD, and hold Dash to accelerate."),
                                            13,
                                            NSFontWeightRegular)];
    [flightStack addArrangedSubview:SSLabel(SSL(@"手柄：同时按住“上 + 跳跃”2 秒开启；按住“跳跃”2 秒关闭。从这里启动时只载入飞行，不会同时载入攻击增强。",
                                                @"Controller: hold Up + Jump for 2 seconds to enable; hold Jump for 2 seconds to disable. Launching here loads only flight, not the damage boost."),
                                            12,
                                            NSFontWeightRegular)];

    self.flightStatusLabel = SSLabel(SSL(@"正在检查游戏与飞行模块…", @"Checking the game and flight module…"), 12, NSFontWeightMedium);
    self.flightStatusLabel.textColor = NSColor.secondaryLabelColor;
    self.flightStatusLabel.selectable = YES;
    [flightStack addArrangedSubview:self.flightStatusLabel];

    NSStackView *flightActions = [NSStackView stackViewWithViews:@[]];
    flightActions.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    flightActions.spacing = 10;
    self.installFlightButton = SSButton(SSL(@"安装飞行模块", @"Install Flight Module"), self, @selector(installFlight:));
    self.launchFlightButton = SSButton(SSL(@"飞行模式启动游戏", @"Launch in Flight Mode"), self, @selector(launchFlight:));
    self.uninstallFlightButton = SSButton(SSL(@"卸载飞行插件", @"Uninstall Flight Plugin"), self, @selector(uninstallFlight:));
    [flightActions addArrangedSubview:self.installFlightButton];
    [flightActions addArrangedSubview:self.launchFlightButton];
    [flightActions addArrangedSubview:self.uninstallFlightButton];
    [flightActions addArrangedSubview:SSButton(SSL(@"查看加载日志", @"View Loader Log"), self, @selector(showFlightLog:))];
    [flightStack addArrangedSubview:flightActions];
    [self setContent:flightStack forBox:flightBox];
    [runtimeTabStack addArrangedSubview:flightBox];

    NSBox *advancedBox = [self boxWithTitle:SSL(@"高级：完整 JSON（常用数值在写入时优先）", @"Advanced: Full JSON (Common Values Take Priority)")];
    NSStackView *advancedStack = [NSStackView stackViewWithViews:@[]];
    advancedStack.orientation = NSUserInterfaceLayoutOrientationVertical;
    advancedStack.alignment = NSLayoutAttributeTrailing;
    advancedStack.spacing = 8;
    NSScrollView *jsonScroll = [[NSScrollView alloc] init];
    jsonScroll.hasVerticalScroller = YES;
    jsonScroll.hasHorizontalScroller = YES;
    jsonScroll.borderType = NSBezelBorder;
    self.jsonView = [[NSTextView alloc] init];
    self.jsonView.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
    self.jsonView.automaticQuoteSubstitutionEnabled = NO;
    self.jsonView.automaticDashSubstitutionEnabled = NO;
    jsonScroll.documentView = self.jsonView;
    [jsonScroll.heightAnchor constraintEqualToConstant:230].active = YES;
    [jsonScroll.widthAnchor constraintGreaterThanOrEqualToConstant:650].active = YES;
    [advancedStack addArrangedSubview:jsonScroll];
    [advancedStack addArrangedSubview:SSButton(SSL(@"校验并格式化 JSON", @"Validate & Format JSON"), self, @selector(formatJSON:))];
    [self setContent:advancedStack forBox:advancedBox];
    [advancedTabStack addArrangedSubview:advancedBox];

    NSTextField *footer = SSLabel(SSL(@"支持 macOS 13 及以上版本。仅用于本地单机存档；每次写入都会自动备份并回读校验。",
                                       @"Requires macOS 13 or later. For local single-player saves only; every write is automatically backed up and verified by reading it back."),
                                   11,
                                   NSFontWeightRegular);
    footer.textColor = NSColor.tertiaryLabelColor;
    [stack addArrangedSubview:footer];

    for (NSView *view in stack.arrangedSubviews) {
        [view.widthAnchor constraintEqualToAnchor:stack.widthAnchor constant:-48].active = YES;
    }
    for (NSStackView *tabStack in tabStacks) {
        for (NSView *view in tabStack.arrangedSubviews) {
            [view.widthAnchor constraintEqualToAnchor:tabStack.widthAnchor].active = YES;
        }
    }
}

- (NSStackView *)featureStack {
    NSStackView *stack = [[NSStackView alloc] init];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 14;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    return stack;
}

- (NSScrollView *)scrollViewForFeatureStack:(NSStackView *)stack {
    NSScrollView *scroll = [[NSScrollView alloc] init];
    scroll.hasVerticalScroller = YES;
    scroll.drawsBackground = NO;
    NSView *page = [[NSView alloc] init];
    page.translatesAutoresizingMaskIntoConstraints = NO;
    [page addSubview:stack];
    scroll.documentView = page;
    [NSLayoutConstraint activateConstraints:@[
        [page.widthAnchor constraintEqualToAnchor:scroll.contentView.widthAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:page.leadingAnchor constant:14],
        [stack.trailingAnchor constraintEqualToAnchor:page.trailingAnchor constant:-14],
        [stack.topAnchor constraintEqualToAnchor:page.topAnchor constant:14],
        [stack.bottomAnchor constraintEqualToAnchor:page.bottomAnchor constant:-14]
    ]];
    return scroll;
}

- (NSBox *)boxWithTitle:(NSString *)title {
    NSBox *box = [[NSBox alloc] init];
    box.title = title;
    box.boxType = NSBoxPrimary;
    return box;
}

- (void)setContent:(NSView *)content forBox:(NSBox *)box {
    NSView *container = [[NSView alloc] init];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [container addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:10],
        [content.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-10],
        [content.topAnchor constraintEqualToAnchor:container.topAnchor constant:10],
        [content.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-10]
    ]];
    box.contentView = container;
}

- (NSTextField *)numberField {
    NSTextField *field = [NSTextField textFieldWithString:@"0"];
    field.alignment = NSTextAlignmentRight;
    return field;
}

- (NSView *)fieldLabel:(NSString *)title detail:(NSString *)detail {
    NSStackView *labels = [NSStackView stackViewWithViews:@[
        SSLabel(title, 14, NSFontWeightSemibold),
        SSLabel(detail, 10, NSFontWeightRegular)
    ]];
    labels.orientation = NSUserInterfaceLayoutOrientationVertical;
    labels.alignment = NSLayoutAttributeLeading;
    labels.spacing = 1;
    return labels;
}

- (NSString *)localizedTitleForDefinition:(NSDictionary *)definition {
    if (!SSIsEnglishLanguage()) return definition[@"title"] ?: @"";
    NSString *english = definition[@"titleEN"];
    if (!english.length) english = definition[@"imageTitle"];
    return english.length ? english : (definition[@"title"] ?: @"");
}

- (BOOL)isGameRunning {
    for (NSRunningApplication *application in NSWorkspace.sharedWorkspace.runningApplications) {
        if ([application.bundleIdentifier isEqualToString:@"unity.Team-Cherry.Silksong"] ||
            [application.localizedName rangeOfString:@"Hollow Knight Silksong"
                                             options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    }
    return NO;
}

- (void)updateGameState {
    BOOL running = [self isGameRunning];
    BOOL busy = self.flightOperationTask && self.flightOperationTask.isRunning;
    self.warningLabel.hidden = !running;
    self.warningLabel.stringValue = running
        ? SSL(@"⚠︎ 游戏正在运行。为避免退出或云存档覆盖修改，写入与还原已禁用。",
              @"⚠︎ The game is running. Writing and restoring are disabled to prevent the game or cloud saves from overwriting changes.")
        : @"";
    self.writeButton.enabled = !running && !busy && self.selectedSlot != nil;
    self.restoreButton.enabled = !running && !busy && self.selectedSlot &&
        [SSSaveStore backupsForSlot:self.selectedSlot].count > 0;
    [self updateRuntimeModuleStates];
}

- (NSURL *)normalizedGameRootURL:(NSURL *)candidate {
    if (!candidate) return nil;
    NSMutableArray<NSURL *> *roots = [NSMutableArray array];
    if ([candidate.lastPathComponent isEqualToString:@"Hollow Knight Silksong.app"]) {
        [roots addObject:candidate.URLByDeletingLastPathComponent];
    } else {
        [roots addObject:candidate];
        [roots addObject:[candidate URLByAppendingPathComponent:@"Hollow Knight Silksong" isDirectory:YES]];
        [roots addObject:[candidate URLByAppendingPathComponent:
            @"steamapps/common/Hollow Knight Silksong" isDirectory:YES]];
    }
    for (NSURL *root in roots) {
        NSURL *game = [root URLByAppendingPathComponent:@"Hollow Knight Silksong.app" isDirectory:YES];
        if ([NSFileManager.defaultManager fileExistsAtPath:game.path]) {
            return root.URLByStandardizingPath;
        }
    }
    return nil;
}

- (NSArray<NSURL *> *)automaticGameRootCandidates {
    NSString *steamSupport = [NSHomeDirectory()
        stringByAppendingPathComponent:@"Library/Application Support/Steam"];
    NSMutableArray<NSURL *> *candidates = [NSMutableArray arrayWithObject:
        [NSURL fileURLWithPath:[steamSupport
            stringByAppendingPathComponent:@"steamapps/common/Hollow Knight Silksong"]
                    isDirectory:YES]];
    NSString *vdfPath = [steamSupport stringByAppendingPathComponent:@"steamapps/libraryfolders.vdf"];
    NSString *vdf = [NSString stringWithContentsOfFile:vdfPath encoding:NSUTF8StringEncoding error:nil];
    if (vdf.length) {
        NSRegularExpression *pattern = [NSRegularExpression
            regularExpressionWithPattern:@"\"path\"\\s+\"([^\"]+)\"" options:0 error:nil];
        for (NSTextCheckingResult *match in
             [pattern matchesInString:vdf options:0 range:NSMakeRange(0, vdf.length)]) {
            if (match.numberOfRanges < 2) continue;
            NSString *path = [vdf substringWithRange:[match rangeAtIndex:1]];
            path = [path stringByReplacingOccurrencesOfString:@"\\\\" withString:@"\\"];
            [candidates addObject:[NSURL fileURLWithPath:
                [path stringByAppendingPathComponent:@"steamapps/common/Hollow Knight Silksong"]
                                           isDirectory:YES]];
        }
    }
    return candidates;
}

- (NSURL *)gameRootURL {
    NSString *customPath = [NSUserDefaults.standardUserDefaults
        stringForKey:SSCustomGameRootDefaultsKey];
    NSURL *custom = customPath.length
        ? [self normalizedGameRootURL:[NSURL fileURLWithPath:customPath isDirectory:YES]]
        : nil;
    if (custom) return custom;
    for (NSURL *candidate in [self automaticGameRootCandidates]) {
        NSURL *root = [self normalizedGameRootURL:candidate];
        if (root) return root;
    }
    return nil;
}

- (NSString *)gameVersionAtRoot:(NSURL *)root {
    NSURL *plistURL = [[root URLByAppendingPathComponent:@"Hollow Knight Silksong.app"
                                             isDirectory:YES]
                       URLByAppendingPathComponent:@"Contents/Info.plist"];
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:plistURL];
    return [info[@"CFBundleShortVersionString"] isKindOfClass:[NSString class]]
        ? info[@"CFBundleShortVersionString"] : nil;
}

- (void)updateGamePathState {
    NSURL *root = [self gameRootURL];
    if (!root) {
        self.gamePathLabel.stringValue =
            SSL(@"未找到游戏。请点击“选择游戏目录…”，可选择游戏文件夹或 Hollow Knight Silksong.app。",
                @"Game not found. Click “Choose Game Folder…” and select the game folder or Hollow Knight Silksong.app.");
        self.gamePathLabel.textColor = NSColor.systemRedColor;
        return;
    }
    NSString *version = [self gameVersionAtRoot:root];
    NSString *customPath = [NSUserDefaults.standardUserDefaults
        stringForKey:SSCustomGameRootDefaultsKey];
    NSURL *customRoot = customPath.length
        ? [self normalizedGameRootURL:[NSURL fileURLWithPath:customPath isDirectory:YES]]
        : nil;
    BOOL usingCustomRoot = customRoot && [customRoot.path isEqualToString:root.path];
    self.gamePathLabel.stringValue = [NSString stringWithFormat:
        SSL(@"✓ %@找到游戏 %@：%@", @"✓ Game %@ %@: %@"),
        usingCustomRoot ? SSL(@"已手动", @"selected manually") : SSL(@"已自动", @"auto-detected"),
        version.length ? [NSString stringWithFormat:@"v%@", version] : @"",
        root.path];
    self.gamePathLabel.textColor = NSColor.systemGreenColor;
}

- (void)chooseGameDirectory:(id)sender {
    (void)sender;
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = SSL(@"选择 Hollow Knight Silksong", @"Choose Hollow Knight Silksong");
    panel.message = SSL(@"可选择 Hollow Knight Silksong.app、它所在的游戏文件夹，或 Steam 库目录。",
                        @"Select Hollow Knight Silksong.app, its game folder, or a Steam library folder.");
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = YES;
    panel.allowsMultipleSelection = NO;
    panel.resolvesAliases = YES;
    if ([panel runModal] != NSModalResponseOK) return;
    NSURL *root = [self normalizedGameRootURL:panel.URL];
    if (!root) {
        [self showFlightError:SSL(@"所选位置没有找到 Hollow Knight Silksong.app。",
                                  @"Hollow Knight Silksong.app was not found at the selected location.")];
        return;
    }
    [NSUserDefaults.standardUserDefaults setObject:root.path forKey:SSCustomGameRootDefaultsKey];
    self.damageMultiplierInitialized = NO;
    [self updateRuntimeModuleStates];
}

- (void)useAutomaticGameDirectory:(id)sender {
    (void)sender;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:SSCustomGameRootDefaultsKey];
    self.damageMultiplierInitialized = NO;
    [self updateRuntimeModuleStates];
}

- (void)showGameInFinder:(id)sender {
    (void)sender;
    NSURL *root = [self gameRootURL];
    NSURL *game = [root URLByAppendingPathComponent:@"Hollow Knight Silksong.app"];
    if (root) {
        [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[game]];
    } else {
        [self showFlightError:SSL(@"尚未找到游戏安装位置。", @"The game installation has not been found.")];
    }
}

- (BOOL)isFlightInstalledAtRoot:(NSURL *)root {
    if (!root) return NO;
    NSURL *plugin = [root URLByAppendingPathComponent:@"BepInEx/plugins/SilksongTrainerFlight/HKS-NoClip.dll"];
    NSURL *dependency = [root URLByAppendingPathComponent:@"BepInEx/plugins/SilksongTrainerFlight/BepInExUtils.dll"];
    NSURL *loader = [root URLByAppendingPathComponent:@"BepInEx/core/BepInEx.dll"];
    return [self runtimePluginExistsAtURL:plugin] &&
        [self runtimePluginExistsAtURL:dependency] &&
        [NSFileManager.defaultManager fileExistsAtPath:loader.path];
}

- (BOOL)runtimePluginExistsAtURL:(NSURL *)plugin {
    if ([NSFileManager.defaultManager fileExistsAtPath:plugin.path]) return YES;
    NSString *disabledPath =
        [plugin.path stringByAppendingString:@".silksongtrainer-disabled"];
    return [NSFileManager.defaultManager fileExistsAtPath:disabledPath];
}

- (BOOL)isDamageInstalledAtRoot:(NSURL *)root {
    if (!root) return NO;
    NSURL *plugin = [root URLByAppendingPathComponent:@"BepInEx/plugins/SilksongTrainerDamage/DoubleDamage.dll"];
    NSURL *loader = [root URLByAppendingPathComponent:@"BepInEx/core/BepInEx.dll"];
    return [self runtimePluginExistsAtURL:plugin] &&
        [NSFileManager.defaultManager fileExistsAtPath:loader.path];
}

- (BOOL)isBossPracticeInstalledAtRoot:(NSURL *)root {
    if (!root) return NO;
    NSURL *plugin = [root URLByAppendingPathComponent:
        @"BepInEx/plugins/SilksongTrainerBossPractice/PantheonOfPharloom.dll"];
    NSURL *bridge = [root URLByAppendingPathComponent:
        @"BepInEx/plugins/SilksongTrainerBossPractice/SilksongTrainerBossPractice.dll"];
    NSURL *loader = [root URLByAppendingPathComponent:@"BepInEx/core/BepInEx.dll"];
    return [self runtimePluginExistsAtURL:plugin] &&
        [self runtimePluginExistsAtURL:bridge] &&
        [NSFileManager.defaultManager fileExistsAtPath:loader.path];
}

- (NSString *)configuredDamageMultiplierAtRoot:(NSURL *)root {
    if (!root) return nil;
    NSURL *config = [root URLByAppendingPathComponent:@"BepInEx/config/stebars.silksong.double-damage.cfg"];
    NSString *contents = [NSString stringWithContentsOfURL:config encoding:NSUTF8StringEncoding error:nil];
    for (NSString *line in [contents componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSRange separator = [line rangeOfString:@"="];
        if (separator.location == NSNotFound) continue;
        NSString *key = [[line substringToIndex:separator.location]
            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (![key isEqualToString:@"PlayerDamageMultiplier"]) continue;
        return [[line substringFromIndex:separator.location + 1]
            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    }
    return nil;
}

- (void)updateRuntimeModuleStates {
    [self updateGamePathState];
    [self updateFlightState];
    [self updateDamageState];
}

- (void)updateFlightState {
    NSURL *root = [self gameRootURL];
    BOOL installed = [self isFlightInstalledAtRoot:root];
    BOOL busy = self.flightOperationTask && self.flightOperationTask.isRunning;
    BOOL running = [self isGameRunning];

    if (!root) {
        self.flightStatusLabel.stringValue = SSL(@"未找到游戏；请先在本页选择游戏目录。",
                                                  @"Game not found. Choose the game folder on this page first.");
        self.flightStatusLabel.textColor = NSColor.systemRedColor;
    } else if (busy) {
        self.flightStatusLabel.stringValue = SSL(@"独立运行模式正在启动或运行…",
                                                  @"A standalone runtime mode is starting or running…");
        self.flightStatusLabel.textColor = NSColor.systemOrangeColor;
    } else if (installed) {
        self.flightStatusLabel.stringValue = SSL(@"✓ 飞行模块已安装。请从这里启动游戏，Steam 的普通启动仍是原版模式。",
                                                  @"✓ The flight module is installed. Launch from here; a normal Steam launch remains unmodified.");
        self.flightStatusLabel.textColor = NSColor.systemGreenColor;
    } else {
        self.flightStatusLabel.stringValue = SSL(@"飞行模块尚未安装；安装不会改动 userN.dat 存档。",
                                                  @"The flight module is not installed. Installing it does not edit userN.dat.");
        self.flightStatusLabel.textColor = NSColor.secondaryLabelColor;
    }

    self.installFlightButton.enabled = root && !running && !busy;
    self.launchFlightButton.enabled = root && installed && !running && !busy;
    self.uninstallFlightButton.enabled = root && installed && !running && !busy;
}

- (void)updateDamageState {
    NSURL *root = [self gameRootURL];
    BOOL installed = [self isDamageInstalledAtRoot:root];
    BOOL busy = self.flightOperationTask && self.flightOperationTask.isRunning;
    BOOL running = [self isGameRunning];
    NSString *configured = [self configuredDamageMultiplierAtRoot:root];
    if (!self.damageMultiplierInitialized && self.damageMultiplierField) {
        self.damageMultiplierField.stringValue =
            installed && configured.length ? configured : @"1";
        self.damageMultiplierInitialized = YES;
    }

    if (!root) {
        self.damageStatusLabel.stringValue = SSL(@"未找到游戏；请先在本页选择游戏目录。",
                                                  @"Game not found. Choose the game folder on this page first.");
        self.damageStatusLabel.textColor = NSColor.systemRedColor;
    } else if (busy) {
        self.damageStatusLabel.stringValue = SSL(@"独立运行模式正在启动或运行…",
                                                  @"A standalone runtime mode is starting or running…");
        self.damageStatusLabel.textColor = NSColor.systemOrangeColor;
    } else if (installed) {
        self.damageStatusLabel.stringValue = [NSString stringWithFormat:
            SSL(@"✓ 攻击增强已安装，当前为 %@ 倍。倍率在“常用数值”中修改。",
                @"✓ Damage boost is installed at %@×. Change it under “Common Values”."),
            configured.length ? configured : SSL(@"未知", @"unknown")];
        self.damageStatusLabel.textColor = NSColor.systemGreenColor;
    } else {
        self.damageStatusLabel.stringValue = SSL(@"当前为原版攻击力。请在“常用数值”填写倍率并点击顶部“写入修改”。",
                                                  @"Original damage is active. Enter a multiplier under “Common Values” and click “Write Changes”.");
        self.damageStatusLabel.textColor = NSColor.secondaryLabelColor;
    }

    self.launchDamageButton.enabled = root && installed && !running && !busy;
}

- (NSURL *)flightResourceURL:(NSString *)directory name:(NSString *)name {
    NSURL *base = NSBundle.mainBundle.resourceURL;
    if (directory.length) base = [base URLByAppendingPathComponent:directory isDirectory:YES];
    return name.length ? [base URLByAppendingPathComponent:name] : base;
}

- (void)runFlightTool:(NSString *)scriptName
            arguments:(NSArray<NSString *> *)arguments
           completion:(void (^)(BOOL success, NSString *message))completion {
    NSURL *script = [self flightResourceURL:@"FlightTools" name:scriptName];
    if (![NSFileManager.defaultManager fileExistsAtPath:script.path]) {
        completion(NO, [NSString stringWithFormat:SSL(@"应用资源缺失：%@", @"Missing app resource: %@"),
                        scriptName]);
        return;
    }

    NSPipe *pipe = [NSPipe pipe];
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = [@[script.path] arrayByAddingObjectsFromArray:arguments];
    NSMutableDictionary<NSString *, NSString *> *environment =
        [NSProcessInfo.processInfo.environment mutableCopy];
    environment[@"SILKSONG_TRAINER_LANGUAGE"] = SSIsEnglishLanguage() ? @"en" : @"zh-Hans";
    task.environment = environment;
    task.standardOutput = pipe;
    task.standardError = pipe;
    self.flightOperationTask = task;
    __weak typeof(self) weakSelf = self;
    task.terminationHandler = ^(NSTask *finished) {
        NSData *data = [pipe.fileHandleForReading readDataToEndOfFile];
        NSString *output = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        output = [output stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!output.length) {
            output = finished.terminationStatus == 0
                ? SSL(@"操作完成。", @"Operation completed.")
                : SSL(@"操作没有成功。", @"Operation failed.");
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            SSAppDelegate *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.flightOperationTask = nil;
            completion(finished.terminationStatus == 0, output);
            [strongSelf updateRuntimeModuleStates];
        });
    };

    NSError *error = nil;
    if (![task launchAndReturnError:&error]) {
        self.flightOperationTask = nil;
        completion(NO, error.localizedDescription);
    }
    [self updateRuntimeModuleStates];
}

- (void)installFlight:(id)sender {
    (void)sender;
    [self updateRuntimeModuleStates];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    NSURL *root = [self gameRootURL];
    NSURL *payload = [self flightResourceURL:@"FlightPayload" name:nil];
    if (!root || !payload) return;
    self.flightStatusLabel.stringValue = SSL(@"正在安装飞行模块…", @"Installing the flight module…");
    __weak typeof(self) weakSelf = self;
    [self runFlightTool:@"install_flight_mod.sh" arguments:@[root.path, payload.path]
              completion:^(BOOL success, NSString *message) {
        SSAppDelegate *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            strongSelf.flightStatusLabel.stringValue = message;
        } else {
            [strongSelf showFlightError:message];
        }
    }];
}

- (NSString *)validatedDamageMultiplier {
    NSString *value = [self.damageMultiplierField.stringValue
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSRegularExpression *pattern = [NSRegularExpression
        regularExpressionWithPattern:@"^[0-9]+(?:\\.[0-9]+)?$" options:0 error:nil];
    NSUInteger matches = [pattern numberOfMatchesInString:value options:0 range:NSMakeRange(0, value.length)];
    double multiplier = value.doubleValue;
    if (matches != 1 || !isfinite(multiplier) || multiplier < 1.0 || multiplier > 100.0) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"“攻击倍率”必须是 1–100 之间的数字，例如 1、1.5、2 或 10。",
                    @"“Damage Multiplier” must be a number from 1 to 100, such as 1, 1.5, 2, or 10.")
        }]];
        return nil;
    }
    return [NSString stringWithFormat:@"%.6g", multiplier];
}

- (void)applyDamageMultiplier:(NSString *)multiplier
                  afterBackup:(NSURL *)backup {
    NSURL *root = [self gameRootURL];
    self.damageMultiplierField.stringValue = multiplier;
    if (!root) {
        self.statusLabel.stringValue = [NSString stringWithFormat:
            SSL(@"写入成功并已回读校验；攻击倍率为原版 1 倍。备份：%@",
                @"Changes written and verified; original 1× damage is active. Backup: %@"),
            backup.lastPathComponent];
        [self updateGameState];
        return;
    }

    BOOL restoreOriginalDamage = multiplier.doubleValue == 1.0;
    NSString *script = restoreOriginalDamage
        ? @"uninstall_damage_mod.sh" : @"install_damage_mod.sh";
    NSArray<NSString *> *arguments;
    if (restoreOriginalDamage) {
        arguments = @[root.path];
        self.damageStatusLabel.stringValue = SSL(@"存档已写入，正在恢复原版攻击力…",
                                                  @"Save written; restoring original damage…");
    } else {
        NSURL *payload = [self flightResourceURL:@"FlightPayload" name:nil];
        arguments = @[root.path, payload.path, multiplier];
        self.damageStatusLabel.stringValue = SSL(@"存档已写入，正在安装攻击增强并应用倍率…",
                                                  @"Save written; installing the damage boost and applying the multiplier…");
    }
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"存档已写入并备份为 %@；正在统一应用攻击倍率…",
            @"Save written and backed up as %@; applying the damage multiplier…"),
        backup.lastPathComponent];
    self.writeButton.enabled = NO;
    self.restoreButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [self runFlightTool:script arguments:arguments
              completion:^(BOOL success, NSString *message) {
        SSAppDelegate *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            strongSelf.statusLabel.stringValue = [NSString stringWithFormat:
                SSL(@"写入成功并已回读校验；攻击倍率已设为 %@ 倍。备份：%@",
                    @"Changes written and verified; damage multiplier set to %@×. Backup: %@"),
                multiplier, backup.lastPathComponent];
        } else {
            strongSelf.statusLabel.stringValue = [NSString stringWithFormat:
                SSL(@"存档已写入并备份，但攻击倍率应用失败：%@",
                    @"The save was written and backed up, but applying the damage multiplier failed: %@"),
                backup.lastPathComponent];
            [strongSelf showFlightError:message];
        }
        [strongSelf updateGameState];
    }];
}

- (void)launchFlight:(id)sender {
    (void)sender;
    [self launchRuntimeMode:@"flight"];
}

- (void)launchDamage:(id)sender {
    (void)sender;
    [self launchRuntimeMode:@"damage"];
}

- (BOOL)launchRegularGameWithError:(NSError **)error {
    NSURL *root = [self gameRootURL];
    NSURL *game = root
        ? [root URLByAppendingPathComponent:@"Hollow Knight Silksong.app" isDirectory:YES]
        : nil;
    if (!game || ![NSFileManager.defaultManager fileExistsAtPath:game.path]) {
        if (error) {
            *error = [NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
                NSLocalizedDescriptionKey:
                    SSL(@"没有找到 Hollow Knight Silksong.app。请先在“运行时增强”页选择游戏目录。",
                        @"Hollow Knight Silksong.app was not found. Choose the game folder under “Runtime Enhancements” first.")
            }];
        }
        return NO;
    }

    NSWorkspaceOpenConfiguration *configuration =
        [NSWorkspaceOpenConfiguration configuration];
    configuration.activates = YES;
    __weak typeof(self) weakSelf = self;
    [NSWorkspace.sharedWorkspace openApplicationAtURL:game
                                        configuration:configuration
                                    completionHandler:^(NSRunningApplication *application,
                                                        NSError *launchError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SSAppDelegate *strongSelf = weakSelf;
            if (!strongSelf) return;
            if (launchError || !application) {
                [strongSelf showError:launchError ?: [NSError
                    errorWithDomain:SSErrorDomain code:0 userInfo:@{
                        NSLocalizedDescriptionKey: SSL(@"游戏没有成功启动。练习存档已经写入，可手动启动游戏。",
                                                        @"The game did not launch successfully. The practice save is ready; you can launch the game manually.")
                    }]];
                return;
            }
            strongSelf.statusLabel.stringValue =
                SSL(@"练习存档已写入，游戏已经启动。修改器会保留在后台，退出游戏后可还原备份。",
                    @"The practice save is written and the game has launched. The toolkit remains in the background so you can restore the backup after quitting.");
            [strongSelf updateGameState];
            [NSApp hide:nil];
        });
    }];
    return YES;
}

- (void)launchRuntimeMode:(NSString *)mode {
    [self updateRuntimeModuleStates];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    NSURL *root = [self gameRootURL];
    NSURL *script = [self flightResourceURL:@"FlightTools" name:@"launch_flight_game.sh"];
    if (!root || ![NSFileManager.defaultManager fileExistsAtPath:script.path]) return;
    BOOL supportedMode = [mode isEqualToString:@"flight"] ||
        [mode isEqualToString:@"damage"] || [mode isEqualToString:@"boss"];
    if (!supportedMode) {
        [self showFlightError:SSL(@"未知的运行模式。", @"Unknown runtime mode.")];
        return;
    }
    BOOL installed = ([mode isEqualToString:@"flight"] && [self isFlightInstalledAtRoot:root]) ||
        ([mode isEqualToString:@"damage"] && [self isDamageInstalledAtRoot:root]) ||
        ([mode isEqualToString:@"boss"] && [self isBossPracticeInstalledAtRoot:root]);
    if (!installed) {
        NSString *moduleName = [mode isEqualToString:@"flight"] ? SSL(@"飞行", @"flight") :
            ([mode isEqualToString:@"damage"] ? SSL(@"攻击增强", @"damage boost") :
             SSL(@"Boss 训练", @"Boss practice"));
        [self showFlightError:[NSString stringWithFormat:SSL(@"请先安装%@模块。",
                                                             @"Install the %@ module first."),
                              moduleName]];
        return;
    }

    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = @[script.path, root.path, mode];
    NSMutableDictionary<NSString *, NSString *> *environment =
        [NSProcessInfo.processInfo.environment mutableCopy];
    environment[@"SILKSONG_TRAINER_LANGUAGE"] = SSIsEnglishLanguage() ? @"en" : @"zh-Hans";
    task.environment = environment;
    task.standardOutput = NSFileHandle.fileHandleWithNullDevice;
    task.standardError = NSFileHandle.fileHandleWithNullDevice;
    self.flightOperationTask = task;
    __weak typeof(self) weakSelf = self;
    task.terminationHandler = ^(NSTask *finished) {
        dispatch_async(dispatch_get_main_queue(), ^{
            SSAppDelegate *strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.flightOperationTask = nil;
            if (finished.terminationStatus != 0) {
                NSURL *log = [root URLByAppendingPathComponent:@"BepInEx/LogOutput.log"];
                NSURL *status = [root URLByAppendingPathComponent:@"BepInEx/SilksongTrainerLaunchStatus.txt"];
                NSString *detail = [NSString stringWithContentsOfURL:status
                                                             encoding:NSUTF8StringEncoding
                                                                error:nil];
                detail = [detail stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if (!detail.length) {
                    detail = [NSString stringWithFormat:
                        SSL(@"独立运行模式启动失败（退出码 %d）。可查看日志：%@",
                            @"Standalone runtime mode failed to launch (exit code %d). See log: %@"),
                        finished.terminationStatus, log.path];
                }
                [strongSelf showFlightError:detail];
            }
            [strongSelf updateRuntimeModuleStates];
        });
    };
    NSError *error = nil;
    if (![task launchAndReturnError:&error]) {
        self.flightOperationTask = nil;
        [self showFlightError:error.localizedDescription];
        return;
    }
    if ([mode isEqualToString:@"flight"]) {
        self.flightStatusLabel.stringValue = SSL(@"正在启动独立飞行模式…",
                                                  @"Starting standalone flight mode…");
    } else if ([mode isEqualToString:@"damage"]) {
        self.damageStatusLabel.stringValue = SSL(@"正在启动独立攻击增强模式…",
                                                  @"Starting standalone damage boost mode…");
    } else {
        self.bossRouteStatusLabel.stringValue = SSL(@"正在启动独立 Boss 训练模式…",
                                                     @"Starting standalone Boss practice mode…");
    }
    [self updateRuntimeModuleStates];
}

- (void)uninstallFlight:(id)sender {
    (void)sender;
    [self updateRuntimeModuleStates];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"卸载飞行插件？", @"Uninstall the flight plugin?");
    alert.informativeText = SSL(@"只会删除修改器安装的飞行插件；共享的 BepInEx 运行库和配置会保留。",
                                @"Only the flight plugin installed by this toolkit will be removed. The shared BepInEx runtime and configuration will remain.");
    [alert addButtonWithTitle:SSL(@"卸载", @"Uninstall")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSURL *root = [self gameRootURL];
    if (!root) return;
    __weak typeof(self) weakSelf = self;
    [self runFlightTool:@"uninstall_flight_mod.sh" arguments:@[root.path]
              completion:^(BOOL success, NSString *message) {
        SSAppDelegate *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (success) {
            strongSelf.flightStatusLabel.stringValue = message;
        } else {
            [strongSelf showFlightError:message];
        }
    }];
}

- (void)showFlightLog:(id)sender {
    (void)sender;
    NSURL *root = [self gameRootURL];
    NSURL *log = [root URLByAppendingPathComponent:@"BepInEx/LogOutput.log"];
    if (root && [NSFileManager.defaultManager fileExistsAtPath:log.path]) {
        [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[log]];
    } else {
        [self showFlightError:SSL(@"还没有生成 BepInEx/LogOutput.log。请先安装模块并用对应的模式启动一次游戏。",
                                  @"BepInEx/LogOutput.log has not been created yet. Install a module and launch the game once in its matching mode.")];
    }
}

- (void)showFlightError:(NSString *)message {
    self.flightStatusLabel.stringValue = SSL(@"运行时增强模块操作失败", @"Runtime enhancement operation failed");
    self.damageStatusLabel.stringValue = SSL(@"运行时增强模块操作失败", @"Runtime enhancement operation failed");
    NSError *error = [NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
        NSLocalizedDescriptionKey: message ?: SSL(@"未知错误", @"Unknown error")
    }];
    [[NSAlert alertWithError:error] runModal];
}

- (NSDictionary *)manualSlotForURL:(NSURL *)url {
    NSString *base = url.lastPathComponent.stringByDeletingPathExtension;
    NSInteger slotNumber = 0;
    if ([base hasPrefix:@"user"] && base.length > 4) {
        slotNumber = [[base substringFromIndex:4] integerValue];
    }
    return @{
        @"url": url.URLByStandardizingPath,
        @"slot": @(slotNumber),
        @"account": SSL(@"手动选择", @"Manual"),
        @"displayName": [NSString stringWithFormat:SSL(@"手动 · %@", @"Manual · %@"),
                         url.lastPathComponent]
    };
}

- (void)chooseSaveFile:(id)sender {
    (void)sender;
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = SSL(@"选择 Silksong 存档", @"Choose a Silksong Save");
    panel.message = SSL(@"请选择 user1.dat、user2.dat 等 Silksong 存档文件。",
                        @"Choose a Silksong save file such as user1.dat or user2.dat.");
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
    panel.resolvesAliases = YES;
    if ([panel runModal] != NSModalResponseOK) return;
    NSURL *url = panel.URL.URLByStandardizingPath;
    NSError *error = nil;
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:&error];
    if (!data || ![SSSaveCodec decodeSaveData:data error:&error]) {
        [self showError:error ?: [NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: SSL(@"所选文件不是受支持的 Silksong 存档。",
                                            @"The selected file is not a supported Silksong save.")
        }]];
        return;
    }

    NSMutableArray<NSDictionary *> *slots = [self.slots mutableCopy] ?: [NSMutableArray array];
    NSUInteger selectedIndex = NSNotFound;
    for (NSUInteger index = 0; index < slots.count; index++) {
        NSURL *existing = slots[index][@"url"];
        if ([existing.path isEqualToString:url.path]) {
            selectedIndex = index;
            break;
        }
    }
    if (selectedIndex == NSNotFound) {
        [slots addObject:[self manualSlotForURL:url]];
        selectedIndex = slots.count - 1;
    }
    self.slots = slots;
    [NSUserDefaults.standardUserDefaults setObject:url.path forKey:SSManualSavePathDefaultsKey];
    [self.slotPopup removeAllItems];
    for (NSDictionary *slot in self.slots) [self.slotPopup addItemWithTitle:slot[@"displayName"]];
    self.slotPopup.enabled = YES;
    [self.slotPopup selectItemAtIndex:(NSInteger)selectedIndex];
    self.selectedSlot = self.slots[selectedIndex];
    [self loadSelected];
    [self updateGameState];
}

- (void)refreshSlots:(id)sender {
    NSError *error = nil;
    NSArray<NSDictionary *> *discovered = [SSSaveStore discoverSlots:&error];
    NSMutableArray<NSDictionary *> *slots = [discovered mutableCopy] ?: [NSMutableArray array];
    NSString *manualPath = [NSUserDefaults.standardUserDefaults
        stringForKey:SSManualSavePathDefaultsKey];
    if (manualPath.length && [NSFileManager.defaultManager fileExistsAtPath:manualPath]) {
        BOOL duplicate = NO;
        for (NSDictionary *slot in slots) {
            if ([((NSURL *)slot[@"url"]).path isEqualToString:manualPath]) {
                duplicate = YES;
                break;
            }
        }
        if (!duplicate) {
            [slots addObject:[self manualSlotForURL:
                [NSURL fileURLWithPath:manualPath isDirectory:NO]]];
        }
    }
    self.slots = slots;
    [self.slotPopup removeAllItems];
    for (NSDictionary *slot in self.slots) [self.slotPopup addItemWithTitle:slot[@"displayName"]];
    if (self.slots.count) {
        self.slotPopup.enabled = YES;
        self.selectedSlot = self.slots.firstObject;
        [self loadSelected];
    } else {
        self.selectedSlot = nil;
        self.slotPopup.enabled = NO;
        [self.slotPopup addItemWithTitle:SSL(@"未找到存档（可手动选择）",
                                             @"No save found (manual selection available)")];
        self.statusLabel.stringValue = error.localizedDescription ?:
            SSL(@"没有自动找到存档。请点击“手动选择存档…”。",
                @"No save was found automatically. Click “Choose Save File…”.");
    }
    [self updateGameState];
}

- (void)slotChanged:(id)sender {
    NSInteger index = self.slotPopup.indexOfSelectedItem;
    if (index >= 0 && index < (NSInteger)self.slots.count) {
        self.selectedSlot = self.slots[(NSUInteger)index];
        [self loadSelected];
    }
    [self updateGameState];
}

- (void)loadSelected {
    NSError *error = nil;
    self.document = [SSSaveStore readSlot:self.selectedSlot error:&error];
    if (!self.document) { [self showError:error]; return; }
    self.geoField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"geo", 0)];
    self.shardsField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"ShellShards", 0)];
    self.healthField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"health", 0)];
    self.maxHealthField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"maxHealthBase", 5)];
    self.silkField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"silk", 0)];
    self.maxSilkField.stringValue = [NSString stringWithFormat:@"%ld", (long)SSIntegerField(self.document, @"silkMax", 9)];
    self.toolMetalField.stringValue = [NSString stringWithFormat:@"%ld",
        (long)SSCollectableAmount(self.document, @"Tool Metal", 0)];
    self.materiumField.stringValue = [NSString stringWithFormat:@"%ld",
        (long)SSCollectableAmount(self.document, @"Materium", 0)];
    self.paleOilField.stringValue = [NSString stringWithFormat:@"%ld",
        (long)SSCollectableAmount(self.document, @"Pale_Oil", 0)];
    self.greatShardField.stringValue = [NSString stringWithFormat:@"%ld",
        (long)SSCollectableAmount(self.document, @"Great Shard", 0)];
    self.commonSpineField.stringValue = [NSString stringWithFormat:@"%ld",
        (long)SSCollectableAmount(self.document, @"Common Spine", 0)];
    self.jsonView.string = [SSSaveCodec prettyJSONString:self.document error:&error] ?: @"";
    self.statusLabel.stringValue = [NSString stringWithFormat:SSL(@"已载入：%@", @"Loaded: %@"),
                                    ((NSURL *)self.selectedSlot[@"url"]).path];
}

- (BOOL)validateField:(NSTextField *)field name:(NSString *)name min:(NSInteger)minimum max:(NSInteger)maximum value:(NSInteger *)value {
    NSScanner *scanner = [NSScanner scannerWithString:field.stringValue];
    NSInteger parsed = 0;
    if (![scanner scanInteger:&parsed] || !scanner.isAtEnd || parsed < minimum || parsed > maximum) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: [NSString stringWithFormat:
                SSL(@"“%@”必须是 %ld–%ld 的整数。",
                    @"“%@” must be an integer from %ld to %ld."),
                name, (long)minimum, (long)maximum]
        }]];
        return NO;
    }
    *value = parsed;
    return YES;
}

- (void)applyChanges:(id)sender {
    (void)sender;
    [self updateGameState];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    NSString *damageMultiplier = [self validatedDamageMultiplier];
    if (!damageMultiplier) return;
    NSURL *gameRoot = [self gameRootURL];
    if (damageMultiplier.doubleValue > 1.0 && !gameRoot) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"攻击倍率大于 1 时需要先在“运行时增强”页选择游戏安装位置。",
                    @"A damage multiplier above 1 requires a game location under “Runtime Enhancements”.")
        }]];
        return;
    }
    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    if (!document) { [self showError:error]; return; }

    NSInteger geo, shards, health, maxHealth, silk, maxSilk;
    NSInteger toolMetal, materium, paleOil, greatShard, commonSpine;
    if (![self validateField:self.geoField name:SSL(@"念珠", @"Rosaries") min:0 max:999999 value:&geo] ||
        ![self validateField:self.shardsField name:SSL(@"甲壳碎片", @"Shell Shards") min:0 max:99999 value:&shards] ||
        ![self validateField:self.maxHealthField name:SSL(@"最大生命", @"Maximum Health") min:1 max:999 value:&maxHealth] ||
        ![self validateField:self.healthField name:SSL(@"当前生命", @"Current Health") min:0 max:maxHealth value:&health] ||
        ![self validateField:self.maxSilkField name:SSL(@"最大丝", @"Maximum Silk") min:0 max:999 value:&maxSilk] ||
        ![self validateField:self.silkField name:SSL(@"当前丝", @"Current Silk") min:0 max:maxSilk value:&silk] ||
        ![self validateField:self.toolMetalField name:SSL(@"工具金属", @"Tool Metal") min:0 max:999 value:&toolMetal] ||
        ![self validateField:self.materiumField name:SSL(@"材料质", @"Materium") min:0 max:999 value:&materium] ||
        ![self validateField:self.paleOilField name:SSL(@"苍白油", @"Pale Oil") min:0 max:99 value:&paleOil] ||
        ![self validateField:self.greatShardField name:SSL(@"巨型碎片", @"Great Shard") min:0 max:10 value:&greatShard] ||
        ![self validateField:self.commonSpineField name:SSL(@"普通棘刺", @"Common Spine") min:0 max:999 value:&commonSpine]) return;

    if (maxHealth > 99) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = [NSString stringWithFormat:
            SSL(@"写入 %ld 点最大生命？", @"Write %ld maximum health?"),
            (long)maxHealth];
        alert.informativeText = SSL(@"这是实验性超高生命。游戏原生 HUD 只按少量面具设计，可能出现面具重叠或动画异常；存档写入前仍会自动备份。",
                                    @"This is an experimental high-health value. The native HUD is designed for a small number of masks and may overlap or animate incorrectly. A backup is still created before writing.");
        [alert addButtonWithTitle:SSL(@"继续写入", @"Continue")];
        [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
        if ([alert runModal] != NSAlertFirstButtonReturn) return;
    }

    BOOL valid = SSSetIntegerField(document, @"geo", geo, &error) &&
        SSSetIntegerField(document, @"ShellShards", shards, &error) &&
        SSSetIntegerField(document, @"maxHealthBase", maxHealth, &error) &&
        SSSetIntegerField(document, @"maxHealth", maxHealth, &error) &&
        SSSetIntegerField(document, @"health", health, &error) &&
        SSSetIntegerField(document, @"prevHealth", health, &error) &&
        SSSetIntegerField(document, @"silkMax", maxSilk, &error) &&
        SSSetIntegerField(document, @"silk", silk, &error) &&
        SSSetCollectableAmount(document, @"Tool Metal", toolMetal, &error) &&
        SSSetCollectableAmount(document, @"Materium", materium, &error) &&
        SSSetCollectableAmount(document, @"Pale_Oil", paleOil, &error) &&
        SSSetCollectableAmount(document, @"Great Shard", greatShard, &error) &&
        SSSetCollectableAmount(document, @"Common Spine", commonSpine, &error);
    if (!valid) { [self showError:error]; return; }

    NSURL *backup = [SSSaveStore writeDictionary:document toSlot:self.selectedSlot error:&error];
    if (!backup) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = [SSSaveCodec prettyJSONString:document error:nil] ?: self.jsonView.string;
    [self applyDamageMultiplier:damageMultiplier afterBackup:backup];
}

- (void)restoreLatest:(id)sender {
    [self updateGameState];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    NSDictionary *backup = [SSSaveStore backupsForSlot:self.selectedSlot].firstObject;
    if (!backup) return;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"还原最近备份？", @"Restore the latest backup?");
    alert.informativeText = SSL(@"当前存档会先另存一份安全副本，然后再还原。",
                                @"The current save will be copied to a safety backup before restoration.");
    [alert addButtonWithTitle:SSL(@"还原", @"Restore")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;
    NSError *error = nil;
    if (![SSSaveStore restoreBackup:backup toSlot:self.selectedSlot error:&error]) {
        [self showError:error]; return;
    }
    [self loadSelected];
    self.statusLabel.stringValue = [NSString stringWithFormat:SSL(@"已还原：%@", @"Restored: %@"),
                                    ((NSURL *)backup[@"url"]).lastPathComponent];
}

- (void)maxResources:(id)sender {
    self.geoField.stringValue = @"9999";
    self.shardsField.stringValue = @"999";
    self.silkField.stringValue = self.maxSilkField.stringValue;
    self.statusLabel.stringValue = SSL(@"已填写资源预设；点击“写入修改”后才会保存。",
                                        @"Resource preset filled in; click “Write Changes” to save.");
}

- (void)maxMaterials:(id)sender {
    (void)sender;
    self.toolMetalField.stringValue = @"99";
    self.materiumField.stringValue = @"99";
    self.paleOilField.stringValue = @"9";
    self.greatShardField.stringValue = @"10";
    self.commonSpineField.stringValue = @"99";
    self.statusLabel.stringValue = SSL(@"已填写材料预设；点击“写入修改”后才会保存。",
                                        @"Material preset filled in; click “Write Changes” to save.");
}

- (void)refillVitals:(id)sender {
    self.healthField.stringValue = self.maxHealthField.stringValue;
    self.silkField.stringValue = self.maxSilkField.stringValue;
    self.statusLabel.stringValue = SSL(@"生命与丝已补满；点击“写入修改”后才会保存。",
                                        @"Health and Silk refilled; click “Write Changes” to save.");
}

- (void)maximumHealthPreset:(id)sender {
    (void)sender;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"填入 999 点最大生命？", @"Set maximum health to 999?");
    alert.informativeText = SSL(@"游戏原生上限是 10 个面具。999 属于实验性数值，可能让血量 HUD 重叠；只有点击“写入修改”后才会保存。",
                                @"The native limit is 10 masks. A value of 999 is experimental and may overlap the health HUD. It is not saved until you click “Write Changes”.");
    [alert addButtonWithTitle:SSL(@"填入 999", @"Set to 999")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;
    self.maxHealthField.stringValue = @"999";
    self.healthField.stringValue = @"999";
    self.statusLabel.stringValue = SSL(@"已填入 999 点最大生命与当前生命；点击“写入修改”后才会保存。",
                                        @"Maximum and current health set to 999; click “Write Changes” to save.");
}

- (void)prepareSafeTeleport:(id)sender {
    (void)sender;
    NSString *destination = self.teleportPopup.selectedItem.representedObject;
    if (!destination.length) return;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = [NSString stringWithFormat:SSL(@"把下次载入点设为“%@”？",
                                                       @"Set the next load point to “%@”?"),
                         self.teleportPopup.titleOfSelectedItem];
    alert.informativeText = SSL(@"只修改重生场景与长椅标记，不会自动解锁该区域的任务或剧情。载入后若位置异常，可退出游戏并还原最近备份。",
                                @"Only the respawn scene and bench marker are changed; quests and story in that area are not unlocked. If the position is incorrect after loading, quit and restore the latest backup.");
    [alert addButtonWithTitle:SSL(@"填入传送点", @"Prepare Teleport")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    if (!document || !SSTeleportToDestination(document, destination, &error)) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"已把安全传送点设为“%@”；点击“写入修改”后才会保存。",
            @"Safe teleport set to “%@”; click “Write Changes” to save."),
        self.teleportPopup.titleOfSelectedItem];
}

- (void)unlockTraversalAbilities:(id)sender {
    (void)sender;
    [self prepareAbilityUnlockIncludingSilkSkills:NO];
}

- (void)unlockAllAbilities:(id)sender {
    (void)sender;
    [self prepareAbilityUnlockIncludingSilkSkills:YES];
}

- (void)prepareAbilityUnlockIncludingSilkSkills:(BOOL)includeSilkSkills {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = includeSilkSkills
        ? SSL(@"解锁全部移动能力和丝技？", @"Unlock all movement abilities and Silk Skills?")
        : SSL(@"解锁全部移动能力？", @"Unlock all movement abilities?");
    alert.informativeText = includeSilkSkills
        ? SSL(@"会打开七项移动能力和六种丝技，并补齐丝技工具记录；不会完成取得它们的剧情或任务。",
              @"This enables seven movement abilities and six Silk Skills, and adds their tool records. It does not complete the related story or quests.")
        : SSL(@"会打开七项移动能力，但不会完成取得能力的剧情或任务。",
              @"This enables seven movement abilities but does not complete the story or quests that grant them.");
    [alert addButtonWithTitle:SSL(@"填入能力预设", @"Prepare Ability Preset")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    NSUInteger changed = 0;
    NSUInteger added = 0;
    if (!document || !SSUnlockAbilities(document, includeSilkSkills, &changed, &added, &error)) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"已填入能力预设：更新 %lu 项，新增 %lu 条丝技工具记录；点击“写入修改”后才会保存。",
            @"Ability preset prepared: %lu fields updated and %lu Silk Skill tool records added. Click “Write Changes” to save."),
        (unsigned long)changed, (unsigned long)added];
}

- (void)unlockPermanentTools:(id)sender {
    (void)sender;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"解锁全部常驻工具？", @"Unlock all permanent tools?");
    alert.informativeText = SSL(@"会加入永久工具、解除隐藏，并把消耗型工具补到基础携带量；临时任务工具和已被升级版取代的低阶版本不会加入。",
                                @"Permanent tools are added and unhidden, and consumable tools are refilled to their base capacity. Temporary quest tools and obsolete lower-tier versions are excluded.");
    [alert addButtonWithTitle:SSL(@"填入工具预设", @"Prepare Tool Preset")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    NSUInteger changed = 0;
    NSUInteger added = 0;
    if (!document || !SSUnlockPermanentTools(document, &changed, &added, &error)) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"已填入常驻工具预设：更新 %lu 项，新增 %lu 项；点击“写入修改”后才会保存。",
            @"Permanent-tool preset prepared: %lu entries updated and %lu added. Click “Write Changes” to save."),
        (unsigned long)changed, (unsigned long)added];
}

- (void)unlockAllCrests:(id)sender {
    (void)sender;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"全面解锁全部纹章和槽位？", @"Unlock every crest and slot?");
    alert.informativeText = SSL(@"会解锁猎人纹章三级及全部常驻纹章，打开每个纹章的所有工具槽和蜕形纹章蓝/黄槽；不会消耗记忆挂坠、切换当前纹章或清空已装备工具。全槽位状态只能通过备份整体恢复。",
                                @"This unlocks Hunter Crest level 3 and all permanent crests, every tool slot on each crest, and the blue/yellow Architect slots. It does not consume Memory Lockets, switch the active crest, or clear equipped tools. The complete slot state can only be rolled back with a backup.");
    [alert addButtonWithTitle:SSL(@"填入全面解锁预设", @"Prepare Full Unlock")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    NSUInteger changed = 0;
    NSUInteger added = 0;
    if (!document || !SSUnlockAllCrests(document, &changed, &added, &error)) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"已填入纹章全面解锁预设：更新 %lu 项，新增 %lu 条纹章记录；全部槽位已开启，当前装备保持不变，点击“写入修改”后才会保存。",
            @"Full crest unlock prepared: %lu entries updated and %lu crest records added. All slots are open and current equipment is unchanged. Click “Write Changes” to save."),
        (unsigned long)changed, (unsigned long)added];
}

- (NSDictionary *)selectedBossDefinition {
    NSString *bossID = self.bossPracticePopup.selectedItem.representedObject;
    for (NSDictionary *boss in SSBossPracticeDefinitions()) {
        if ([boss[@"id"] isEqualToString:bossID]) return boss;
    }
    return nil;
}

- (NSString *)routeDescriptionForBoss:(NSDictionary *)boss {
    NSString *runtimeBoss = boss[@"runtimeBoss"];
    if (runtimeBoss.length) {
        return [NSString stringWithFormat:
            SSL(@"独立战斗：%@ · 无需剧情前置 · 战后恢复原场景",
                @"Standalone fight: %@ · No story prerequisite · Original scene restored afterward"),
            runtimeBoss];
    }
    NSString *destinationID = boss[@"destination"];
    for (NSDictionary *destination in SSSafeTeleportDestinations()) {
        if ([destination[@"id"] isEqualToString:destinationID]) {
            return [NSString stringWithFormat:
                    SSL(@"暂无独立实例：仅安全长椅导航 · %@",
                        @"No standalone instance: safe bench navigation only · %@"),
                    [self localizedTitleForDefinition:destination]];
        }
    }
    return SSL(@"暂无独立实例：仅安全长椅导航",
               @"No standalone instance: safe bench navigation only");
}

- (void)bossSelectionChanged:(id)sender {
    (void)sender;
    NSDictionary *boss = [self selectedBossDefinition];
    NSString *imageTitle = boss[@"imageTitle"];
    if (!boss || !imageTitle.length) return;
    self.bossRouteStatusLabel.stringValue = [self routeDescriptionForBoss:boss];
    self.bossDirectButton.enabled = [boss[@"runtimeBoss"] length] > 0;
    self.bossNavigationButton.enabled = [boss[@"destination"] length] > 0;

    self.bossImageRequestGeneration++;
    NSUInteger requestGeneration = self.bossImageRequestGeneration;
    NSImage *placeholder = [NSImage imageWithSystemSymbolName:@"photo"
                                     accessibilityDescription:SSL(@"Boss 图片", @"Boss image")];
    NSString *localizedBossTitle = [self localizedTitleForDefinition:boss];
    NSImage *cached = [self.bossImageCache objectForKey:imageTitle];
    if (cached) {
        self.bossImageView.image = cached;
        self.bossImageStatusLabel.stringValue =
            [NSString stringWithFormat:
                SSL(@"%@ · 图片来源：Hollow Knight Wiki（已缓存）",
                    @"%@ · Image: Hollow Knight Wiki (cached)"),
             localizedBossTitle];
        return;
    }

    self.bossImageView.image = placeholder;
    self.bossImageStatusLabel.stringValue =
        [NSString stringWithFormat:SSL(@"正在载入 %@ 的图片…", @"Loading image for %@…"),
         localizedBossTitle];

    NSURLComponents *components = [NSURLComponents
        componentsWithString:@"https://hollowknight.wiki/mw/api.php"];
    components.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"action" value:@"query"],
        [NSURLQueryItem queryItemWithName:@"format" value:@"json"],
        [NSURLQueryItem queryItemWithName:@"redirects" value:@"1"],
        [NSURLQueryItem queryItemWithName:@"prop" value:@"pageimages"],
        [NSURLQueryItem queryItemWithName:@"piprop" value:@"thumbnail"],
        [NSURLQueryItem queryItemWithName:@"pithumbsize" value:@"720"],
        [NSURLQueryItem queryItemWithName:@"titles" value:imageTitle]
    ];
    NSURL *metadataURL = components.URL;
    if (!metadataURL) return;

    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *metadataTask = [NSURLSession.sharedSession
        dataTaskWithURL:metadataURL
      completionHandler:^(NSData *data, NSURLResponse *response, NSError *requestError) {
        (void)response;
        NSDictionary *json = data && !requestError
            ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSDictionary *pages = [json[@"query"][@"pages"] isKindOfClass:[NSDictionary class]]
            ? json[@"query"][@"pages"] : nil;
        NSDictionary *page = [pages.allValues.firstObject isKindOfClass:[NSDictionary class]]
            ? pages.allValues.firstObject : nil;
        NSString *source = [page[@"thumbnail"][@"source"] isKindOfClass:[NSString class]]
            ? page[@"thumbnail"][@"source"] : nil;
        NSURL *imageURL = source.length ? [NSURL URLWithString:source] : nil;
        BOOL trustedHost = [imageURL.scheme isEqualToString:@"https"] &&
            ([imageURL.host hasSuffix:@".wikimg.net"] ||
             [imageURL.host isEqualToString:@"hollowknight.wiki"]);
        if (!trustedHost) {
            dispatch_async(dispatch_get_main_queue(), ^{
                SSAppDelegate *strongSelf = weakSelf;
                if (!strongSelf || strongSelf.bossImageRequestGeneration != requestGeneration) return;
                strongSelf.bossImageStatusLabel.stringValue =
                    [NSString stringWithFormat:
                        SSL(@"%@ · 暂时没有可用图片（不影响练习）",
                            @"%@ · No image is currently available (practice is unaffected)"),
                     localizedBossTitle];
            });
            return;
        }

        NSURLSessionDataTask *imageTask = [NSURLSession.sharedSession
            dataTaskWithURL:imageURL
          completionHandler:^(NSData *imageData, NSURLResponse *imageResponse, NSError *imageError) {
            (void)imageResponse;
            NSImage *image = imageData && !imageError
                ? [[NSImage alloc] initWithData:imageData] : nil;
            dispatch_async(dispatch_get_main_queue(), ^{
                SSAppDelegate *strongSelf = weakSelf;
                if (!strongSelf || strongSelf.bossImageRequestGeneration != requestGeneration) return;
                if (image) {
                    [strongSelf.bossImageCache setObject:image forKey:imageTitle];
                    strongSelf.bossImageView.image = image;
                    strongSelf.bossImageStatusLabel.stringValue =
                        [NSString stringWithFormat:
                            SSL(@"%@ · 图片来源：Hollow Knight Wiki",
                                @"%@ · Image: Hollow Knight Wiki"),
                         localizedBossTitle];
                } else {
                    strongSelf.bossImageStatusLabel.stringValue =
                        [NSString stringWithFormat:
                            SSL(@"%@ · 图片载入失败（不影响练习）",
                                @"%@ · Image failed to load (practice is unaffected)"),
                         localizedBossTitle];
                }
            });
        }];
        [imageTask resume];
    }];
    [metadataTask resume];
}

- (void)prepareBossPractice:(id)sender {
    (void)sender;
    [self updateGameState];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    if (!self.selectedSlot) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: SSL(@"请先选择一个存档。", @"Choose a save first.")
        }]];
        return;
    }
    if (![self gameRootURL]) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"没有找到游戏。请先在“运行时增强”页选择 Hollow Knight Silksong.app。",
                    @"Game not found. Choose Hollow Knight Silksong.app under “Runtime Enhancements” first.")
        }]];
        return;
    }
    NSString *boss = self.bossPracticePopup.selectedItem.representedObject;
    if (!boss.length) return;
    NSDictionary *definition = [self selectedBossDefinition];
    NSString *runtimeBoss = definition[@"runtimeBoss"];
    if (!runtimeBoss.length) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"这个条目暂时没有可验证的独立战斗实例，请使用“安全长椅导航”。",
                    @"This entry does not currently have a verified standalone fight instance. Use “Safe Bench Navigation”.")
        }]];
        return;
    }

    NSInteger slotNumber = [self.selectedSlot[@"slot"] integerValue];
    NSAlert *alert = [[NSAlert alloc] init];
    NSString *localizedBossTitle = [self localizedTitleForDefinition:definition];
    alert.messageText = [NSString stringWithFormat:SSL(@"直达“%@”？",
                                                       @"Launch directly into “%@”?"),
                         localizedBossTitle];
    alert.informativeText = slotNumber > 0
        ? SSL(@"会先备份当前存档，再安装经过哈希校验的独立训练运行时。游戏启动后将自动载入所选槽位并进入 Boss；胜利或死亡返回后会弹出下一场菜单，可连续切换全部独立 Boss。训练期间不会保存剧情变化。",
              @"The current save is backed up before the hash-verified standalone practice runtime is installed. The game then loads the selected slot and enters the Boss fight. After a win or death, the next-fight menu lets you switch between all standalone Bosses. Story changes are not saved during practice.")
        : SSL(@"会先备份当前存档，再安装经过哈希校验的独立训练运行时。手动选择的文件无法确定槽位，游戏启动后请载入该存档；完成首场后会弹出下一场菜单。训练期间不会保存剧情变化。",
              @"The current save is backed up before the hash-verified standalone practice runtime is installed. A manually selected file has no known slot number, so load that save after the game starts. The next-fight menu opens after the first fight. Story changes are not saved during practice.");
    [alert addButtonWithTitle:SSL(@"备份并直达 Boss", @"Back Up & Launch Boss")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *diskDocument =
        [SSSaveStore readSlot:self.selectedSlot error:&error];
    if (!diskDocument) {
        [self showError:error];
        return;
    }
    NSURL *backup =
        [SSSaveStore writeDictionary:diskDocument toSlot:self.selectedSlot error:&error];
    if (!backup) {
        [self showError:error];
        return;
    }

    NSURL *root = [self gameRootURL];
    NSURL *payload = [self flightResourceURL:@"FlightPayload" name:nil];
    NSURL *bridge = [self flightResourceURL:@"BossPracticePayload"
                                       name:@"SilksongTrainerBossPractice.dll"];
    if (!payload || !bridge ||
        ![NSFileManager.defaultManager fileExistsAtPath:bridge.path]) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"应用内缺少 Boss 训练桥接插件，请重新安装修改器。",
                    @"The Boss practice bridge plugin is missing from the app. Reinstall the toolkit.")
        }]];
        return;
    }

    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"已备份 %@；正在准备“%@”的独立战斗运行时…",
            @"Backed up %@; preparing the standalone runtime for “%@”…"),
        backup.lastPathComponent,
        localizedBossTitle];
    self.bossRouteStatusLabel.stringValue =
        SSL(@"正在下载/校验训练运行时并写入一次性启动请求…",
            @"Downloading/verifying the practice runtime and writing a one-time launch request…");
    __weak typeof(self) weakSelf = self;
    [self runFlightTool:@"install_boss_practice_mod.sh"
              arguments:@[
                  root.path,
                  payload.path,
                  bridge.path,
                  runtimeBoss,
                  [NSString stringWithFormat:@"%ld", (long)MAX(0, slotNumber)]
              ]
             completion:^(BOOL success, NSString *message) {
        SSAppDelegate *strongSelf = weakSelf;
        if (!strongSelf) return;
        if (!success) {
            strongSelf.bossRouteStatusLabel.stringValue =
                SSL(@"独立训练模块准备失败；存档备份仍然保留。",
                    @"The standalone practice module could not be prepared; the save backup is still retained.");
            [strongSelf showFlightError:message];
            return;
        }
        strongSelf.statusLabel.stringValue = [NSString stringWithFormat:
            SSL(@"%@ 备份：%@", @"%@ Backup: %@"),
            message,
            backup.lastPathComponent];
        strongSelf.bossRouteStatusLabel.stringValue =
            SSL(@"训练请求已就绪：首场结束后自动弹出下一场菜单；F7 可重新打开。",
                @"Practice request ready: the next-fight menu opens automatically after the first fight; press F7 to reopen it.");
        [strongSelf launchRuntimeMode:@"boss"];
    }];
}

- (void)prepareBossNavigation:(id)sender {
    (void)sender;
    [self updateGameState];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    if (!self.selectedSlot) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: SSL(@"请先选择一个存档。", @"Choose a save first.")
        }]];
        return;
    }
    if (![self gameRootURL]) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"没有找到游戏。请先在“运行时增强”页选择 Hollow Knight Silksong.app。",
                    @"Game not found. Choose Hollow Knight Silksong.app under “Runtime Enhancements” first.")
        }]];
        return;
    }

    NSString *boss = self.bossPracticePopup.selectedItem.representedObject;
    if (!boss.length) return;
    NSDictionary *definition = [self selectedBossDefinition];
    NSAlert *alert = [[NSAlert alloc] init];
    NSString *localizedBossTitle = [self localizedTitleForDefinition:definition];
    alert.messageText = [NSString stringWithFormat:SSL(@"导航到“%@”附近？",
                                                       @"Navigate near “%@”?"),
                         localizedBossTitle];
    alert.informativeText = SSL(@"会立即备份存档并写入附近已验证的 RestBench 长椅，然后启动原版游戏。这个兼容模式只负责导航，不会补齐剧情或任务前置。",
                                @"The save is backed up immediately, a verified nearby RestBench is written, and the unmodified game is launched. This compatibility mode only navigates; it does not complete story or quest prerequisites.");
    [alert addButtonWithTitle:SSL(@"写入导航并启动", @"Write Navigation & Launch")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document =
        [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    if (!document || !SSPrepareBossPractice(document, boss, &error)) {
        [self showError:error];
        return;
    }
    NSURL *backup =
        [SSSaveStore writeDictionary:document toSlot:self.selectedSlot error:&error];
    if (!backup) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"“%@”的安全长椅已写入，备份：%@；正在启动游戏…",
            @"Safe bench for “%@” written. Backup: %@; launching the game…"),
        localizedBossTitle,
        backup.lastPathComponent];
    if (![self launchRegularGameWithError:&error]) [self showError:error];
}

- (void)repairBossPracticeSpawn:(id)sender {
    (void)sender;
    [self updateGameState];
    if ([self isGameRunning]) { [self showRunningError]; return; }
    if (!self.selectedSlot) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey: SSL(@"请先选择一个存档。", @"Choose a save first.")
        }]];
        return;
    }
    if (![self gameRootURL]) {
        [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
            NSLocalizedDescriptionKey:
                SSL(@"没有找到游戏。请先在“运行时增强”页选择 Hollow Knight Silksong.app。",
                    @"Game not found. Choose Hollow Knight Silksong.app under “Runtime Enhancements” first.")
        }]];
        return;
    }

    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = SSL(@"修复旧版 Boss 练习异常落点？",
                            @"Repair a legacy Boss-practice spawn?");
    alert.informativeText = SSL(@"会先备份存档，再把重生场景、标记、区域和长椅状态恢复为骸骨底镇的已验证 RestBench，并直接启动原版游戏。不会修改任务、能力或 Boss 状态。",
                                @"The save is backed up, then the respawn scene, marker, area, and bench state are restored to Bone Bottom’s verified RestBench before the unmodified game is launched. Quests, abilities, and Boss states are unchanged.");
    [alert addButtonWithTitle:SSL(@"修复并启动游戏", @"Repair & Launch Game")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    if (!document || !SSTeleportToDestination(document, @"bonetown", &error)) {
        [self showError:error];
        return;
    }
    NSURL *backup = [SSSaveStore writeDictionary:document toSlot:self.selectedSlot error:&error];
    if (!backup) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = [NSString stringWithFormat:
        SSL(@"异常落点已恢复为骸骨底镇安全长椅，备份：%@；正在启动游戏…",
            @"Spawn restored to the safe bench in Bone Bottom. Backup: %@; launching the game…"),
        backup.lastPathComponent];
    if (![self launchRegularGameWithError:&error]) [self showError:error];
}

- (void)unlockAllMapAreas:(id)sender {
    (void)sender;
    [self prepareMapUnlockIncludingPinsAndMarkers:NO];
}

- (void)unlockAllMapMarkers:(id)sender {
    (void)sender;
    [self prepareMapUnlockIncludingPinsAndMarkers:YES];
}

- (void)prepareMapUnlockIncludingPinsAndMarkers:(BOOL)includePinsAndMarkers {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = includePinsAndMarkers
        ? SSL(@"解锁全部地图、图钉和标记？", @"Unlock all maps, pins, and markers?")
        : SSL(@"解锁全部区域地图？", @"Unlock all area maps?");
    alert.informativeText = includePinsAndMarkers
        ? SSL(@"会提前显示全部区域和后期地图内容，并获得全部图钉类别与彩色标记。不会更改任务或传送点。",
              @"This reveals every area and late-game map, plus all pin categories and colored markers. Quests and respawn points are unchanged.")
        : SSL(@"会提前显示全部 28 个区域（包括后期区域），但不会获得图钉类别，也不会更改任务或传送点。",
              @"This reveals all 28 areas, including late-game areas, without granting pin categories or changing quests and respawn points.");
    [alert addButtonWithTitle:SSL(@"填入预设", @"Prepare Preset")];
    [alert addButtonWithTitle:SSL(@"取消", @"Cancel")];
    if ([alert runModal] != NSAlertFirstButtonReturn) return;

    NSError *error = nil;
    NSMutableDictionary *document = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    if (!document || !SSUnlockAllMaps(document, includePinsAndMarkers, &error)) {
        [self showError:error];
        return;
    }
    NSString *json = [SSSaveCodec prettyJSONString:document error:&error];
    if (!json) { [self showError:error]; return; }
    self.document = document;
    self.jsonView.string = json;
    self.statusLabel.stringValue = includePinsAndMarkers
        ? SSL(@"已填入全地图、图钉与标记预设；点击“写入修改”后才会保存。",
              @"Full map, pin, and marker preset prepared; click “Write Changes” to save.")
        : SSL(@"已填入全区域地图预设；点击“写入修改”后才会保存。",
              @"All-area map preset prepared; click “Write Changes” to save.");
}

- (void)formatJSON:(id)sender {
    NSError *error = nil;
    NSMutableDictionary *dictionary = [SSSaveCodec parseJSONString:self.jsonView.string error:&error];
    NSString *formatted = dictionary ? [SSSaveCodec prettyJSONString:dictionary error:&error] : nil;
    if (!formatted) { [self showError:error]; return; }
    self.jsonView.string = formatted;
    self.statusLabel.stringValue = SSL(@"高级 JSON 有效，已重新排版。",
                                        @"Advanced JSON is valid and has been reformatted.");
}

- (void)showInFinder:(id)sender {
    if (self.selectedSlot) [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[self.selectedSlot[@"url"]]];
}

- (void)showRunningError {
    [self showError:[NSError errorWithDomain:SSErrorDomain code:0 userInfo:@{
        NSLocalizedDescriptionKey: SSL(@"检测到游戏仍在运行。请先完全退出游戏，防止游戏覆盖修改。",
                                        @"The game is still running. Quit it completely first so it cannot overwrite your changes.")
    }]];
}

- (void)showError:(NSError *)error {
    self.statusLabel.stringValue = SSL(@"操作失败", @"Operation failed");
    NSAlert *alert = [NSAlert alertWithError:error];
    [alert runModal];
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        (void)argc;
        (void)argv;
        NSApplication *application = NSApplication.sharedApplication;
        application.activationPolicy = NSApplicationActivationPolicyRegular;
        SSAppDelegate *delegate = [[SSAppDelegate alloc] init];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
