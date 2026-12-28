<div align="center">

<img src="Preview/桌宠动作.gif" width="196" alt="高松灯版凑企鹅挥翅、飞踢，随后被飞碟接走">

# 问薪无愧

**今天，我们把发薪周期缩短到了 60 秒。**

仅限视觉上。财务部没有参与本次研发。

[下载 macOS 版](https://github.com/zaynwong981/wenxinwukui/releases/latest/download/WenXinWuKui-macOS-arm64.zip)　·　[下载 Windows 版](https://github.com/zaynwong981/wenxinwukui/releases/latest/download/WenXinWuKui-Windows-x64.zip)　·　[安装说明](#让它入职)　·　[听听原声](Preview/贴边与原声演示.mp4)　·　[查看全部表情](Preview/表情与动作.png)

</div>

---

人类很早就学会了按月发工资，却始终坚持按分钟等下班。

这两种时间尺度之间的矛盾，在每周一下午的例会上尤为突出。

15:00，你被邀请参加一场「简单对齐一下」的会议。<br>
15:23，大家终于对齐了下一次开会的时间。

过去，很难说清这 23 分钟里究竟发生了什么。

**现在，至少有一件事可以确定。你挣了 46 元。**

<p align="center">
  <img src="Preview/悬浮与计薪.png" width="600" alt="下午三点二十三分，今日累计 646 元，每分钟 2 元，距下班 157 分钟">
</p>

今天，我们发布「问薪无愧」。这只住在屏幕角落的凑企鹅叫凑凑。你给它一个月薪和一张作息表，它就负责把工资一分一分地数给你看。

**现已支持 macOS 和 Windows。** 两端共用高松灯版凑企鹅的六种表情和 19 个动作。换电脑可以，换同事不行。

<details>
<summary>同一天，同一场会，看看 Windows 上的凑凑</summary>

<p align="center">
  <img src="Preview/Windows.png" width="600" alt="Windows 版实际控件，演示班次同为 15 点 23 分，累计收入 646 元">
</p>

</details>

## 我们重新定义了「稍等一分钟」

鼠标放到它身上，小黑条会显示正常时薪和距离下班的时间。点一下小黑条，展开今天的收入、实际时薪和距离发薪日的天数。

在 Mac 上打开「设置 → 桌宠」，Windows 上打开「设置 → 桌宠与声音」。**悬浮金额**可选每小时、每分钟。**倒计时**可选小时、分钟、秒、时分或时分秒。想知道还有几秒下班，可以选「时分秒」。收入仍按完整计薪分钟累计。

把它拖到屏幕边缘，它会侧着身子躲进去。我们曾考虑过让它完全隐身。后来发现，**露出半张脸，更像一个在等你下班的同事。**

<p align="center">
  <img src="Preview/紧凑悬浮.png" width="280" alt="凑凑从屏幕右侧探出半张脸，头顶一行显示时薪和剩余分钟">
  <img src="Preview/时分秒.png" width="280" alt="选用时分秒后，时薪旁边显示实时倒计时">
</p>

## 晚上七点，实验出现了转折

假设月薪 20,880 元，每月计薪 21.75 天，每天工作 8 小时。早九晚六，午休一小时。今天的固定日薪是 960 元。

| 时间 | 观测事件 | 今日累计 | 时薪 |
| --- | --- | ---: | ---: |
| 09:01 | 第一个完整的计薪分钟过去了 | 2 元 | 120 元 |
| 12:00 | 去吃饭，暂停计薪 | 360 元 | 120 元 |
| 15:00 | 会议开始 | 600 元 | 120 元 |
| 15:23 | 会议取得阶段性成果 | 646 元 | 120 元 |
| 18:00 | 凑凑拎包下班 | 960 元 | 120 元 |
| 19:00 | 你还在公司 | 960 元 | **106.67 元** |

多坐了一个小时，每小时少了 13.33 元。**这是本产品唯一希望你永远用不到的功能。**

右键选「今天要加班」，到下班点自动开始计时。每满一小时，凑凑会[汇报一次时薪变化](Preview/加班提醒.png)。离开时点「结束加班」。

<details>
<summary>展开计算过程，供同行评议</summary>

- 日薪 = 固定月薪 ÷ 月计薪天数。月计薪天数可自行修改。
- 分钟单价 = 日薪 ÷ 每日计薪分钟数。按完整分钟累计，最后才将金额四舍五入到分。午休是否扣除由你决定。
- 加班后的实际时薪 = 固定日薪 ÷（正常工时 + 已计加班工时）。以当天收入不随加班增加为前提，另有加班费时请以工资单为准。
- 跨夜班次归上班当天。调休可在右键菜单单独改。当月没有约定的发薪日时，提前到月底提醒。
- 上表和截图均为演示数据。应用不计奖金、个税和社保，不接入银行，也没有催款权限。

</details>

## 一些未能写进岗位说明书的能力

| 你做了什么 | 凑凑做了什么 |
| --- | --- |
| 单击凑凑 | 盯着你愣了一下，歪歪头。「Hey?」 |
| 双击凑凑 | 「额啊！」弹起来，认定为工伤。 |
| 鼠标在它身上停稳 3 秒 | 仰天长啸「咕咕嘎嘎！」。不挪鼠标，只叫一次。 |
| 快速连点三下 | 哭。证鹅就是它自己。 |
| 在它头上左右来回摸 | 眯眼。短时间再摸一次，笑出声。 |
| 右键选「来个绝活」 | 仰天长啸、飞踢，接受点播。 |
| 你什么也没做 | 每隔 15 到 20 分钟，随机摸鱼、倒立、喝咖啡，偶尔被飞碟接走。 |
| 你准备共享屏幕 | 右键开启安静模式，金额、声音、自动提醒和随机动作一起收起。也可以暂时隐藏整只企鹅。 |

## 凑凑发表了简短讲话

> 咕咕嘎嘎！

这是它在两种操作系统上发表的同一份声明。右键点凑凑，选「来个绝活 → 仰天长啸」，就能听到全文。

macOS 和 Windows 内置同一套 8 段凑企鹅原声，离线可用。单击后，凑凑最多等 220 毫秒，看你会不会点第二下。双击后最多等 165 毫秒，给第三下留点时间。超过这段时间再点，就算新的一轮。

[听听「Hey?」](Resources/Voice/hey.wav) · [20 秒带声音演示](Preview/贴边与原声演示.mp4) · [声音出处和动作对照表](Tools/语音包.md)

macOS 还可以在[桌宠设置](Preview/桌宠设置.png)换上自己的图片，在[声音设置](Preview/声音设置.png)为 13 个场景分别导入录音。想换回凑企鹅原声，关闭「优先播放我的录音」即可。

## 让它入职

| 你的电脑 | 下载 | 打开方式 |
| --- | --- | --- |
| Apple 芯片，macOS 14 及以上 | [下载 macOS 版](https://github.com/zaynwong981/wenxinwukui/releases/latest/download/WenXinWuKui-macOS-arm64.zip) | 解压，将「问薪无愧」拖入「应用程序」并打开。 |
| 64 位 Windows 10 22H2 或 Windows 11，x64 | [下载 Windows 版](https://github.com/zaynwong981/wenxinwukui/releases/latest/download/WenXinWuKui-Windows-x64.zip) | 解压后双击 `WenXinWuKui.exe`，无需安装。系统需有 .NET Framework 4.8 或更高版本。 |

macOS 版采用本地签名，尚未经过 Apple 公证。Windows 版没有代码签名。系统可能提示来源未知，可在[发布页](https://github.com/zaynwong981/wenxinwukui/releases/latest)核对文件校验值，或自行编译。

1. 右键点企鹅，打开「设置」，填入月薪、发薪日和上下班时间。月薪留空也能看倒计时。
2. 在「提醒」里选择整点报收入、下班、发薪日和加班提醒。想换个工位，直接拖走。拖到左右边缘，半只企鹅就藏进了屏幕。
3. 找不到凑凑时，去 Mac 菜单栏找 ¥，或在 Windows 任务栏的通知区域找到企鹅，右键选择「重新显示桌宠」。

**工资只告诉这台电脑。** 应用离线运行，无需账号。macOS 的设置和录音在 `~/Library/Application Support/问薪无愧/`，Windows 的设置在 `%LOCALAPPDATA%\问薪无愧\settings.json`。月薪在本机明文保存。隐藏金额只影响界面显示，两台电脑之间不会自动同步。

<details>
<summary>从源码构建</summary>

**macOS** 安装 Xcode 命令行工具后，在终端执行以下命令。

```sh
git clone https://github.com/zaynwong981/wenxinwukui.git
cd wenxinwukui
bash Tools/build.sh
open .build/Release/问薪无愧.app
```

**Windows** 安装 .NET SDK 和 .NET Framework 4.8 目标包，在 PowerShell 执行以下命令。仓库已附带动作帧，编译无需 Mac。

```powershell
git clone https://github.com/zaynwong981/wenxinwukui.git
cd wenxinwukui
dotnet build Windows/WenXinWuKui.csproj -c Release -o Windows/bin/release-app
.\Windows\bin\release-app\WenXinWuKui.exe
```

macOS 使用 Swift、AppKit 和 SwiftUI，Windows 使用 C# 和 WPF。修改动作后，在 Mac 上运行 `bash Tools/art.sh --windows` 可为 Windows 重新导出图标、表情动作帧和台词。

| 想改什么 | 从这里开始 |
| --- | --- |
| 计薪口径、跨天与调休 | [计薪逻辑](Sources/PayClock.swift) · [计薪测试](Tests/ClockTests.swift) |
| 凑凑的嘴和脾气 | [台词、提醒和连击反应](Sources/Personality.swift) |
| 表情和动作 | [企鹅绘制](Sources/Penguin.swift) · [动作](Sources/Mascot.swift) |
| 桌面布局与浮窗 | [位置计算](Sources/DockLayout.swift) · [界面](Sources/Widget.swift) |
| Windows 版 | [桌宠与交互](Windows/Desktop.cs) · [计薪](Windows/Payroll.cs) · [自动验收](.github/workflows/windows.yml) |
| 核对原声 | [片段清单](Tools/voice-sources.json) · 在仓库根目录运行 `python3 Tools/check_voice.py` |

运行 `bash Tools/test.sh` 测试计薪。在登录桌面的 Mac 上运行 `bash Tools/test-desktop.sh` 检查交互并重绘模拟数据截图。运行 `bash Tools/art.sh --demo` 可重新生成图标和演示动图。安装 FFmpeg 或 imageio-ffmpeg 后，运行 `python3 Tools/demo.py` 可重新生成带声音的演示视频。

</details>

本项目为非官方同人作品。程序代码采用 [MIT 许可证](LICENSE)。高松灯角色及相关第三方权益归原权利人所有，MIT 许可不涵盖角色、衍生图像和第三方录音。音频来源及片段时间见[原声说明](Tools/语音包.md)。

欢迎改代码、提建议，或者[报告一次异常出勤](https://github.com/zaynwong981/wenxinwukui/issues)。提交截图前请遮住工资。

---

**至于这场会能不能改成一封邮件，我们将把它留给下一代科学家。**
