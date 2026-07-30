# 运行时增强模块第三方组件

飞行功能会安装以下固定版本的开源组件：

- BepInExPack Silksong 5.4.2304，来源：<https://thunderstore.io/c/hollow-knight-silksong/p/BepInEx/BepInExPack_Silksong/>
- HKS NoClip 0.2.23，来源：<https://github.com/T2PeNBiX99wcoxKv3A4g/HKS-NoClip>
- BepInExUtils 1.0.0，来源：<https://github.com/T2PeNBiX99wcoxKv3A4g/BepinEx-Utils>

以上组件及其上游依赖均保留原作者名称与版本信息。BepInEx、HKS NoClip 和 BepInExUtils 以 MIT License 发布；相关发布包中的许可证文件会一并放入应用的 `FlightPayload/Licenses` 目录。

攻击倍率功能使用 IncreasePlayerDamage 1.0.0：

- 作者：stebars / Stephen Barnes
- 来源：<https://github.com/StephenBarnes/Silksong-DoubleDamage>
- 发布包：<https://thunderstore.io/c/hollow-knight-silksong/p/stebars/IncreasePlayerDamage/>

上游发布包未附带独立许可证文件；应用会保留其原始 README、作者、版本和来源信息。该组件仅用于此用户本机的单机游戏增强。

## 独立 Boss 训练

Boss 直达功能兼容 Pantheon of Pharloom 1.3.2：

- 作者：momochi003
- 官方发布页：<https://thunderstore.io/c/hollow-knight-silksong/p/momochi003/Pantheon_Of_Pharloom/>
- 固定下载版本：1.3.2

应用分发包不包含 `PantheonOfPharloom.dll`。用户首次点击 Boss 直达时，安装脚本会从上面的官方 Thunderstore 发布地址下载该版本，并在复制到游戏目录前校验发布包和 DLL 的 SHA-256。上游发布包未附带许可证文件，因此本项目不对其进行再分发。

`SilksongTrainerBossPractice.dll` 是本项目自己的桥接组件，负责读取首次训练请求、调用 Pantheon of Pharloom 的 Boss 序列接口，并在每场安全返回后显示连续选择菜单；它不会嵌入上游 DLL 或游戏资源。

## Boss 图片预览

Boss 预览图由应用在运行时从独立运营的
[Hollow Knight Wiki](https://hollowknight.wiki/) 请求；分发包不嵌入或再分发这些图片。
图片与角色权利归各自权利人所有，包括 Team Cherry。

MIT License

Copyright (c) 2018 Bepis

Copyright (c) 2025 yukiyosanako / ゆきよさなこ

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
