# SilksongToolkit-macOS（丝之歌修改器）

这是一个可分发的原生 Cocoa Silksong 修改器，（做这个修改器的原因是在macos上用手柄玩丝之歌的时候太过于折磨，导致手指疼，没发现有现成的修改器，故进行开发）应用本体为 Universal 2，同时支持 Apple 芯片和 Intel Mac。存档格式、Boss 状态字段和场景映射已针对游戏版本 `1.0.30000` 验证，并提供独立 Boss 训练、飞行/穿墙与攻击倍率模式。

[English user guide](Resources/UserGuide.md)

与最初参考的 [Silkware issue #10](https://github.com/stepbrotrip/Silkware-SilksongCheat/issues/10) 不同，本项目不使用尚未映射的 Windows 内存地址，也不要求 `sudo`、`task_for_pid` 或关闭 SIP。它会解密游戏存档、修改字段、重新加密，并在替换前自动备份和回读校验。

## 项目声明与免责声明

- 本项目是由玩家独立开发的非官方工具，与 Team Cherry、Hollow Knight、Hollow Knight: Silksong、Steam 或相关权利方不存在隶属、授权、赞助或背书关系。
- `Hollow Knight`、`Hollow Knight: Silksong`、游戏角色、名称、美术、音频和其他游戏内容的权利归其各自权利人所有。本仓库不包含游戏本体、付费内容、游戏托管程序集、存档样本或游戏原画。
- 本工具仅面向用户自己拥有的 macOS Steam 版游戏，用于本地单机存档管理、无障碍探索、调试和个人练习。它不提供 DRM 绕过、盗版游戏、在线作弊、反作弊规避或对其他玩家产生影响的功能。
- 修改存档和加载第三方模组始终存在兼容性与数据风险。请完全退出游戏、确认 Steam Cloud 已同步，并保留自动备份。使用者应自行判断风险并对自己的存档和游戏环境负责。
- 本项目按“现状”提供，不承诺适用于所有游戏版本、模组组合或系统配置；作者和贡献者不对存档损坏、进度丢失、云存档冲突、游戏崩溃或第三方组件行为作保证。
- 本项目自有代码目前未附单独的开源许可证；除第三方组件各自许可证明确允许的部分外，未明确授权的内容保留所有权利。公开复用、再分发或商用前请先取得许可。

## 隐私与联网行为

- 存档的发现、解密、编辑、备份和校验均在本机完成，应用不会上传 `userN.dat`、存档 JSON、Steam 账户目录或游戏进度。
- Boss 图片预览会向 `hollowknight.wiki` 的 MediaWiki API 及其受信任图片域名发送普通 HTTPS 请求。
- 首次使用独立 Boss 训练时，安装脚本会从 Thunderstore 下载固定版本的 Pantheon of Pharloom，并在载入前校验压缩包及 DLL 的 SHA-256。
- 构建应用时，脚本会从 Thunderstore 获取固定版本的 BepInEx、飞行和攻击增强组件；下载文件会先经过固定 SHA-256 校验。
- 修改器会读取本机 Steam 的库目录配置和连接日志，用于寻找游戏以及确认 Steam 是否已经登录；这些信息不会由本项目上传。

## 系统要求与兼容性

- macOS 13 或更高版本
- Steam 版 Hollow Knight: Silksong，并且至少创建过一个存档
- Apple 芯片或 Intel Mac；Apple 芯片使用运行时增强时需要 Rosetta 2
- 首次使用 Boss 直达需要联网下载约 334 KB 的 Pantheon of Pharloom 运行时
- 已验证游戏版本为 `1.0.30000`

地图、传送、能力、工具、材料、纹章和 Boss 导航功能会检查其依赖的主要字段与数据类型，但这不等同于对未来存档格式的完整兼容保证。若后续游戏版本改变字段、场景、Boss 运行时接口或保存流程，请停止写入并等待适配版本。飞行、攻击倍率和独立 Boss 训练依赖固定版本的第三方 BepInEx 组件。

如果电脑上存在多个 Steam 账户，请确保修改器中选择的存档属于当前登录 Steam 的账户。独立 Boss 训练当前按 `userN.dat` 的槽号请求游戏自动载入；手动选择的存档、其他账户目录中的同槽位存档或非标准位置存档，建议在游戏标题界面手动确认目标存档后再进入训练。

## 已支持

- 应用内可随时切换“简体中文 / English”，首次启动跟随系统语言，之后会记住选择
- 自动发现 `~/Library/Application Support/unity.Team-Cherry.Silksong/` 下的存档
- 支持手动选择任意位置的 `userN.dat`，并记住最近一次手动选择
- 自动扫描 Steam 默认目录和 `libraryfolders.vdf` 中的其他游戏库，可手动指定游戏位置
- 修改念珠、甲壳碎片、当前/最大生命、当前/最大丝
- 31 个已核对 `RestBench` 对象的安全传送点
- 一键解锁七项移动能力，可选同时解锁六种丝技
- 修改工具金属、材料质、苍白油、巨型碎片与普通棘刺
- 解锁常驻工具并补到基础携带量
- 按三幕收录 47 场 Boss 与重复遭遇；45 场支持无前置条件直达，另 2 场提供安全长椅导航
- 一键解锁全部 28 个区域地图与羽毛笔，可选解锁全部图钉类别和彩色标记
- “常用数值”内可调 1–100 倍攻击力，与存档数值统一通过“写入修改”应用
- 最大生命可调至 999，提供一键“超高生命 999”实验性预设
- 完整 JSON 高级编辑
- 写入前检测游戏是否仍在运行
- 每次写入自动备份，支持一键还原最近备份
- AES-256-ECB、PKCS#7、BinaryFormatter 字符串封装的本地编解码
- 一键安装飞行/穿墙模块，不修改存档
- 飞行、攻击增强和 Boss 训练使用互相隔离的启动模式；Steam 普通启动仍保持原版
- 键盘和手柄均可开关飞行，支持方向控制、冲刺加速和碰撞关闭

## 使用

1. 完全退出 Silksong。
2. 打开“丝之歌修改器.app”。未经过 Apple 公证的分发包首次打开时，请在访达中按住 Control 点击应用，选择“打开”并确认。
3. 右上角可切换“简体中文 / English”；切换会重新载入当前存档，尚未写入的输入会先提示确认。
4. 在顶部选择存档；未自动找到时点击“手动选择存档…”。
5. 在四个分页中使用需要的功能：
   - “资源与探索”：常用数值、攻击倍率、材料、能力、地图和安全传送
   - “Boss 练习”：查看 Boss 图片、跨幕选择，并一键进入隔离的独立战斗
   - “运行时增强”：游戏路径、独立攻击增强启动和独立飞行启动
   - “高级”：完整 JSON
6. 普通预设只会先进入编辑器，确认后点击顶部“写入修改”；该按钮会一次完成存档备份/写入和攻击倍率应用。Boss 直达会备份存档、准备一次性训练请求并以独立 Boss 模式启动游戏。
7. 启动游戏检查结果。

备份保存在原存档旁的 `SilksongTrainerBackups` 文件夹。

“最大生命”与“当前生命”可填写 `1–999`，也可以点击“超高生命 999”一键填入。游戏原生最多为 10 个面具，超过 99 属于实验性数值，可能让血量 HUD 重叠；写入前修改器会再次提醒并自动备份。

## 安全传送

- 提供覆盖骸骨洞窟、深坞、灰沼、甲木林、圣堡、石牢、珊瑚区、远野、深渊等区域的 31 个地点。
- 每个目标都使用本机 `1.0.30000` 场景中实际存在的 `RestBench` 对象，并同步写入场景、地图区域、额外休息区域和长椅状态。
- 它只改变下次载入位置，不会自动解锁该区域的任务或剧情。选择后仍需点击“写入修改”。

## 能力解锁

- “解锁全部移动能力”会打开冲刺、漂浮、蹬墙、织音针、飞针冲刺、二段跳和超级跳。
- “移动能力 + 全部丝技”还会打开投针、丝球、格挡、蓄丝、丝弹和 Boss 针，并补齐对应工具记录。
- 该功能不会模拟获得能力时的剧情或完成相关任务，因此建议在需要跳过探索门槛时使用，并保留自动备份。

## 材料、常驻工具与纹章

- 可独立修改 `Tool Metal`、`Materium`、`Pale_Oil`、`Great Shard` 与 `Common Spine` 数量；工具金属、普通棘刺和巨型碎片还会同步其游戏原生“已取得/已见过”标记。
- “解锁常驻工具 + 补基础弹药”会加入永久工具、解除隐藏，并把消耗型工具补到游戏资源定义的基础携带量。
- 临时任务工具和已被升级版取代的低阶版本不会被新建，以降低任务链和重复升级风险。
- “全面解锁纹章 + 全部槽位”会解锁猎人纹章三级、收割者、漫游者、野兽、女巫、建筑师和萨满纹章，打开这些纹章的全部 58 个工具槽，并打开蜕形纹章的蓝/黄额外槽。
- 新增纹章使用游戏 `1.0.30000` 资源中的原生槽位数量；现有纹章的工具配装会保留，当前装备中的纹章不会被更换，也不会扣除记忆挂坠。全槽位状态不会被工具单独回退，需要时请恢复写入前自动生成的存档备份。

## Boss 练习

- “Boss 练习”页按三幕列出 47 场 Boss 与重复遭遇，覆盖钟兽、第四合唱团、蕾丝、最后的裁决者、齿轮舞者、丝之祖母、古之心 Boss、迷失的蕾丝等游戏 Boss 名单。
- 幕数只用于菜单分类，不限制当前存档。45 场已映射战斗使用独立运行时建立原生场景、临时触发条件和专用出生点，因此不要求先完成任务、进入对应幕或保留 Boss 未击败状态。
- “直达 Boss 并启动”会先备份存档，再准备一次性请求。游戏启动后会自动载入所选 `userN.dat`，角色就绪后立即切换到所选战斗；手动选择且无法识别槽号的存档需要在标题界面手动载入一次。
- 每场胜利或死亡后，桥接模块会等待角色安全返回训练前场景，再自动弹出包含全部 45 场独立战斗的“下一场 Boss”菜单；从这里可立即重战当前 Boss 或切换其他 Boss，无需退出游戏，也不受存档的正常击败记录限制。
- 连续菜单支持鼠标，也会读取游戏自己的键盘/手柄菜单映射：方向键选择、跳跃键确认、取消键关闭。按 `F7` 可暂时关闭或重新打开；选择“结束连续训练”后即可留在当前存档继续正常游玩。上游 Pantheon 自带的 `B` 菜单仍可使用，但它会按正常击败记录限制单 Boss 选择，因此修改器连续菜单使用独立的 `F7` 入口。
- 战斗运行时会暂时拦截保存流程。死亡或战斗结束后会恢复进入训练前的场景、角色装备与出生信息，Boss 的任务、奖励和击败状态不会写回正式存档。
- 首次直达会从 [Pantheon of Pharloom 1.3.2](https://thunderstore.io/c/hollow-knight-silksong/p/momochi003/Pantheon_Of_Pharloom/) 官方 Thunderstore 发布地址下载 DLL，并同时校验发布包与 DLL 的固定 SHA-256；应用分发包不再分发该第三方 DLL。
- 当前运行时没有“受召救主”和“质化赞戈”的可验证独立条目，这两项会在菜单中明确显示“仅导航”，直达按钮也会禁用。其余 45 场均使用运行时的准确内部名称映射。
- 菜单上方会从 [Hollow Knight Wiki](https://hollowknight.wiki/) 联网取得所选 Boss 的缩略图，并使用系统网络缓存；图片载入失败不会影响存档功能，分发包不内置游戏原画。
- “安全长椅导航”作为兼容回退保留。它只写入本机游戏资源中已验证存在的 `RestBench`，不会使用普通门、死亡/中继重生点、陷阱复位点或未经验证的坐标，也不会补齐任务触发。
- v2.2.0 与 v2.3.0 曾尝试对 9 个条目直接载入原生死亡/中继重生点；实际从主菜单载入时可能缺少正常死亡流程建立的控制状态，导致角色无法移动或技能失效。v2.3.1 已完全撤回该方案。
- 若存档曾被旧版近场方案影响：完全退出游戏，在 v2.3.1 或更高版本点击“修复旧版异常落点”。修改器会先备份，再把重生位置恢复为骸骨底镇的已验证 `RestBench` 并启动游戏。
- 修改器不会伪造任意 Boss 地图图钉：游戏存档中的彩色标记需要内部地图坐标与完整对象结构，盲写容易产生错位或损坏存档。当前版本以安全长椅导航替代。
- 安全长椅回退仍会验证可核对的击败字段；已经完成且不可自然重战的条目会被拒绝，不会冒险只翻转一个布尔值。独立直达不依赖该限制。

## 全地图解锁

- “解锁全部区域地图”会打开全部 28 个区域地图、总地图和羽毛笔，不改任务、场景状态或传送点。
- “地图 + 全部图钉/标记”还会打开长椅、商店、茧、跳蚤等 12 类图钉，以及 6 类彩色标记。
- 两个按钮都只会先把预设填进编辑器；确认后仍需点击“写入修改”，写入时会自动备份并回读校验。

该功能会提前显示后期区域，存在地图剧透。字段已对照本机 `1.0.30000` 存档和开源 [MapUnlocker](https://github.com/AZander48/MapUnlocker) 实现核对；修改器只离线编辑本机存档，不会安装 MapUnlocker。

## 飞行模式

1. 完全退出游戏，打开修改器，点击“安装飞行模块”。
2. 点击“飞行模式启动游戏”。修改器会先自动启动并等待 Steam 账号登录，再只加载飞行插件；即使攻击增强已安装，也不会同时载入。
3. 进入存档后，键盘按 `F6` 切换飞行，方向键或 `WASD` 移动，按住冲刺键加速。`B` 保留给独立 Boss 训练运行时的菜单，避免两个模块互相冲突。
4. 手柄同时按住“上 + 跳跃”2 秒开启；按住“跳跃”2 秒关闭。

飞行时会关闭角色碰撞并临时防伤。若飞出地图，先关闭飞行再落回安全位置；无法恢复时退出游戏，从 Steam 正常启动即可。飞行状态不会写入 `userN.dat`。

Apple 芯片上的 BepInEx 加载器使用 x86_64 架构，因此运行时模式会自动通过 Rosetta 2 启动；Intel Mac 会直接使用 x86_64 运行库。

## 攻击力倍率

1. 完全退出游戏，在“资源与探索 → 常用数值”中输入攻击倍率；`1` 是原版，建议先使用 `2`。
2. 与念珠、生命、丝等数值一样，点击顶部“写入修改”。修改器会先备份并写入存档，然后自动安装或更新攻击倍率。
3. 倍率大于 `1` 时，到“运行时增强 → 攻击增强状态”点击“攻击增强启动游戏”，等待 Steam 登录完成后进入存档。

攻击倍率作用于角色造成的针、丝技和工具伤害，敌人对角色的伤害不变。它在伤害结算时应用，不写入 `userN.dat`，也不会干扰剧情中的针升级。填写 `1` 并点击“写入修改”会自动关闭攻击插件、恢复原版伤害；不再需要单独安装、应用或卸载。“攻击增强启动游戏”只载入伤害插件，不会同时载入飞行。

## 构建与验证

本地构建需要 Xcode Command Line Tools、一份已安装的 macOS 版游戏以及项目构建目录中的便携式 .NET SDK。游戏程序集只作为本机编译引用，不会被复制进应用或提交到仓库。

```bash
./scripts/test.sh
./scripts/build_app.sh
./scripts/package_release.sh
./dist/SilksongTrainerCLI discover
./dist/SilksongTrainerCLI inspect "/path/to/user1.dat"
./dist/SilksongTrainerCLI unlockmap "/path/to/user1.dat" "/tmp/user1-map.dat" --with-markers
./dist/SilksongTrainerCLI teleport "/path/to/user1.dat" "/tmp/user1-teleport.dat" song_enclave
./dist/SilksongTrainerCLI unlockabilities "/path/to/user1.dat" "/tmp/user1-abilities.dat" --with-silk-skills
./dist/SilksongTrainerCLI setmaterials "/path/to/user1.dat" "/tmp/user1-materials.dat" --tool-metal 99 --materium 99 --pale-oil 9 --great-shard 10 --common-spine 99
./dist/SilksongTrainerCLI unlocktools "/path/to/user1.dat" "/tmp/user1-tools.dat"
./dist/SilksongTrainerCLI unlockcrests "/path/to/user1.dat" "/tmp/user1-crests.dat"
./dist/SilksongTrainerCLI listbosses
./dist/SilksongTrainerCLI practiceboss "/path/to/user1.dat" "/tmp/user1-khann-practice.dat" khann
```

`package_release.sh` 会生成：

- `dist/SilksongTrainer-<版本>-macOS-universal.zip`
- 同名 `.sha256` 校验文件

压缩包内包含应用、首次使用说明、完整 README 和第三方组件声明。当前构建采用 ad-hoc 本地签名并经过 `codesign --verify --deep --strict` 校验，但没有 Apple Developer ID 公证；公开分发时应明确提示首次使用 Control-点击“打开”。若要消除该提示，需要发布者自行使用 Developer ID 签名并提交 Apple notarization。

## 第三方组件与许可说明

本仓库不会提交 `.build/`、`dist/`、游戏程序集、用户存档或从 Thunderstore 下载的第三方 DLL。构建脚本使用固定版本与 SHA-256 获取以下组件：

| 组件 | 用途 | 来源与许可状态 |
|---|---|---|
| BepInExPack Silksong 5.4.2304 | macOS 运行时模组加载 | [Thunderstore](https://thunderstore.io/c/hollow-knight-silksong/p/BepInEx/BepInExPack_Silksong/)；MIT 组件的许可证会复制到构建产物 |
| HKS NoClip 0.2.23 | 飞行与穿墙 | [GitHub](https://github.com/T2PeNBiX99wcoxKv3A4g/HKS-NoClip)；MIT |
| BepInExUtils 1.0.0 | HKS NoClip 依赖 | [GitHub](https://github.com/T2PeNBiX99wcoxKv3A4g/BepinEx-Utils)；MIT |
| IncreasePlayerDamage 1.0.0 | 玩家伤害倍率 | [GitHub](https://github.com/StephenBarnes/Silksong-DoubleDamage)、[Thunderstore](https://thunderstore.io/c/hollow-knight-silksong/p/stebars/IncreasePlayerDamage/)；上游仓库和发布包目前未见明确许可证 |
| Pantheon of Pharloom 1.3.2 | 独立 Boss 战运行时 | [Thunderstore](https://thunderstore.io/c/hollow-knight-silksong/p/momochi003/Pantheon_Of_Pharloom/)；不随仓库或应用分发，由用户首次使用时下载 |

`IncreasePlayerDamage` 没有明确许可证，因此源码仓库不提交其 DLL。任何准备公开分发、镜像或商业提供包含该 DLL 的二进制包的发布者，都应先向上游作者确认再分发授权，或改为由最终用户首次使用时自行下载。

完整第三方声明见 [Resources/THIRD_PARTY_NOTICES.md](Resources/THIRD_PARTY_NOTICES.md)。第三方组件由其各自作者维护，本项目对其功能、更新和兼容性不作保证。

## 参考资料

- [Silkware-SilksongCheat issue #10](https://github.com/stepbrotrip/Silkware-SilksongCheat/issues/10)：项目最初的功能讨论参考；本项目没有沿用其中未验证的 Windows 内存地址方案。
- [MapUnlocker](https://github.com/AZander48/MapUnlocker)：用于交叉核对地图解锁字段；本项目不安装或分发 MapUnlocker。
- [BepInExPack for Silksong](https://thunderstore.io/c/hollow-knight-silksong/p/BepInEx/BepInExPack_Silksong/)：运行时插件加载环境。
- [HKS NoClip](https://github.com/T2PeNBiX99wcoxKv3A4g/HKS-NoClip) 与 [BepInExUtils](https://github.com/T2PeNBiX99wcoxKv3A4g/BepinEx-Utils)：飞行模式及其依赖。
- [IncreasePlayerDamage](https://github.com/StephenBarnes/Silksong-DoubleDamage)：攻击倍率功能的上游实现。
- [Pantheon of Pharloom](https://thunderstore.io/c/hollow-knight-silksong/p/momochi003/Pantheon_Of_Pharloom/)：独立 Boss 训练所调用的上游运行时。
- [Hollow Knight Wiki](https://hollowknight.wiki/)：Boss 图片预览的运行时数据来源。

## 范围说明

存档数值仍采用离线、安全备份方案；飞行、攻击倍率与独立 Boss 训练通过 BepInEx 在运行时实现，不使用 issue #10 中未映射的硬编码内存地址，也不需要 `sudo` 或关闭 SIP。第三方运行时组件固定版本与 SHA-256 会在构建或首次下载时校验。攻击模块使用 IncreasePlayerDamage 1.0.0，其实现与说明见 [源码仓库](https://github.com/StephenBarnes/Silksong-DoubleDamage) 和 [Thunderstore 页面](https://thunderstore.io/c/hollow-knight-silksong/p/stebars/IncreasePlayerDamage/)。仅用于你自己的本地单机游戏。
