# Win11Debloat 中文增强版

[Win11Debloat](https://github.com/Raphire/Win11Debloat) 的增强分支。上游是一个轻量、免安装的 PowerShell 脚本，用来清理 Windows 预装应用、关闭遥测、移除烦人的界面元素。

这个仓库在上游基础上做两件事：**全链路中文**（不只界面，控制台与日志也一起）、**彻底移除 Microsoft Defender**（上游不做的功能）。其余部分尽量贴着上游走，功能跟进以官方 Release 为准。

| | 上游 Win11Debloat | 本仓库 |
|---|---|---|
| **界面语言** | 14 套语言包，含简体中文 | 简体中文 + 英文两套（其余语种不打包），中文包补齐 Defender、设置窗口与新增功能键 |
| **控制台与日志** | 有 `Console.json` 机制，但没有任何数据，全英文 | 中文（356 条），按「当前语言 → 英文 → 原文」三级回退 |
| **移除 Defender** | 不提供 | 独立模块：服务 / 驱动 / 注册表 / COM / 防火墙 / 计划任务 / 目录，另有残留自检 |

> 基于上游 **2026.12.09** 版本整合，当前发布版 `v0.1.5.6`。

<img src="/Assets/Images/home.png" alt="Win11Debloat 首页" width="100%">

## 这个仓库做了什么

### 一、彻底移除 Microsoft Defender

上游只做「优化项」，从来不碰卸载。这一整块是从零写的：服务注册（含新版才有的 `MsSecCore` / `MsSecFlt` / `MsSecWfp` 平台驱动）、过滤与早期启动驱动、策略与配置键、Shell / COM / WinRT 注册、`WebThreatDefense` 主机组、开机启动项、防火墙规则、计划任务、程序目录一起删，另配残留检测与只读自查。

入口是主窗口独立的「Windows Defender」页，或命令行 `-RemoveWindowsDefender`。**不可撤销**，细节见 [下面的章节](#彻底移除-microsoft-defender危险操作)。

### 二、全链路中文

上游自 2026.10 起自带简体中文界面包，但只到界面为止——控制台菜单、参数校验、执行进度、错误提示、写进 `Logs/` 的日志仍然是英文。本版补上了这一层：以英文原文为键的 `Console.json`（356 条），按「当前语言 → 英文 → 原文」三级回退，缺译不会冒出键名。

界面直接采用上游的简体中文包（措辞与上游保持一致，同步时不产生分歧），并在其上补齐 Defender、设置窗口相关键以及每次上游新增功能的条目。功能项、应用说明、分类标题全部可读，不需要边看边猜。

## 界面预览

#### 应用移除
<img src="/Assets/Images/apps.png" alt="Win11Debloat 应用移除" width="100%">

162 个预装应用（含 HP / Dell / Lenovo 等 OEM 应用）都配了名称与说明，按「推荐 / 可选 / 不推荐」三档标注移除风险，支持搜索、排序与快速预设。

#### 系统优化
<img src="/Assets/Images/tweaks.png" alt="Win11Debloat 系统优化" width="100%">

12 个分类共 97 项优化，鼠标悬停即看详细解释。另有 9 项不归入任何分类、不在这个列表里展示（强制卸载 Edge、替换开始菜单布局、彻底移除 Defender 等）。

#### 部署设置
<img src="/Assets/Images/deploy.png" alt="Win11Debloat 部署设置" width="100%">

指定更改应用到哪个用户，可选创建注册表备份与系统还原点，应用前可先预览全部变更。

## 系统要求

- Windows 10 / 11
- **Windows PowerShell 5.1**（系统自带）。不支持 PowerShell 7（pwsh）——应用移除与还原点依赖的模块在 pwsh 下不可用，脚本会直接提示退出。
- 需要**管理员权限**。脚本会自动弹 UAC 请求提权，无需手动操作（UAC 弹窗是系统安全机制，无法跳过）。

## 使用方法

> **懒得看文档？** 把下面这段话原样丢给任意 AI（ChatGPT、Claude、DeepSeek、豆包都行），让它按你的机器情况带你做：
>
> ```
> 帮我用 Win11Debloat 中文版清理这台 Windows 电脑，仓库：https://github.com/Swipa5fox/Win11Debloat-zh
> 先看 README 告诉我它现在支持哪些功能，再问我三个问题：系统是 Win10 还是 Win11、想清掉哪些预装应用、
> 要不要动 Windows Defender。然后给我一条能直接粘进 PowerShell 的命令，并说明这条命令会改什么、怎么还原。
> ```
>
> 它会自己去读文档，你不用逐个参数对照。

### 方法一：一键运行（推荐）

打开 PowerShell 或终端，粘贴以下命令：

```PowerShell
& ([scriptblock]::Create((irm "https://github.com/Swipa5fox/Win11Debloat-zh/releases/latest/download/Get.ps1")))
```

脚本会自动下载到临时目录并启动，接受 UAC 提示即可。

> **这条命令取的是「最新发布版」里的 `Get.ps1`，不是 `master` 分支上的开发代码。** 只有发布过的版本才会被这条命令执行，`master` 上未发布的提交不会因为有人推送就自动跑到用户机器上。
>
> 接着脚本会下载同一个 Release 的 `Win11Debloat.zip`，并用同批发布的 `SHA256SUMS` 校验；想拿开发中的代码，改用方法二下载后 `git pull`。
>
> 若 `github.com` 无法访问，改用方法二。

**下载完整性怎么自查。** `SHA256SUMS` 与 ZIP 来自同一个 Release，它能防传输损坏，但防不了发布账号被接管。想确认 ZIP 确实由本仓库的发布流程构建，可以用 GitHub CLI 验证构建溯源：

```PowerShell
gh release download --repo Swipa5fox/Win11Debloat-zh --pattern Win11Debloat.zip --dir .
gh attestation verify Win11Debloat.zip --repo Swipa5fox/Win11Debloat-zh
```

验证通过会输出该 ZIP 的构建来源（workflow 文件、提交 SHA、触发方式）。没有 `gh` 的话，方法二下载后对一下 `SHA256SUMS` 也能排除下载过程中的篡改。

### 方法二：手动下载

1. 到 [Releases](https://github.com/Swipa5fox/Win11Debloat-zh/releases/latest) 下载 `Win11Debloat.zip`（同页有 `SHA256SUMS` 可用于校验），解压到任意目录。
2. 进入解压后的文件夹。
3. 双击 **`Run.bat`** 启动，接受 UAC 提示。
4. 按屏幕提示操作。

### 方法三：命令行直接运行（进阶）

1. 同上，从 [Releases](https://github.com/Swipa5fox/Win11Debloat-zh/releases/latest) 下载 ZIP 包并解压。
2. 以管理员身份打开 PowerShell，临时放行脚本执行：

   ```PowerShell
   Set-ExecutionPolicy Bypass -Scope Process -Force
   ```

3. 切换到解压目录并运行：

   ```PowerShell
   .\Win11Debloat.ps1
   ```

支持命令行参数自定义行为。常用参数：

| 参数 | 作用 |
|---|---|
| `-RunDefaults` | 不显示菜单，直接套用推荐设置 |
| `-RunDefaultsLite` | 同上，但跳过较难还原的更改 |
| `-RunSavedSettings` | 按上次会话保存的设置重新执行 |
| `-CLI` | 进入命令行模式，不启动图形界面 |
| `-Silent` | 静默执行，全程无交互（需配合具体功能参数） |
| `-RemoveApps` | 移除预装应用；不指定 `-Apps` 时使用默认列表 |
| `-Apps <列表>` | 自定义要移除的应用 ID，逗号分隔 |
| `-CreateRestorePoint` | 更改前先创建系统还原点 |
| `-Language zh-CN` | 强制指定语言，不跟随系统 |
| `-Sysprep` | 把更改写入 Windows 默认配置文件，新用户自动生效（进阶） |
| `-RemoveWindowsDefender` | **彻底移除** Microsoft Defender（不可撤销，见下节） |
| `-AcceptDefenderRemovalRisk` | 无人值守（`-Silent`）时确认移除 Defender 的风险 |
| `-VerifyDefenderRemoval` | 只读检查 Defender 是否还有残留，不改动任何东西 |

每一项优化都有对应的开关（如 `-DisableChromeAI`、`-DisableDriverUpdates`），完整列表用 `.\Win11Debloat.ps1 -?` 查看，或直接看 `Config/Features.json` 的 `Features` 段。

## 彻底移除 Microsoft Defender（危险操作）

图形界面里有一个独立的「Windows Defender」页，命令行是 `-RemoveWindowsDefender`。**它删组件，不是关开关**：服务注册（`WinDefend`、`WdNisSvc`、`Sense`、`SecurityHealthService`，以及新版才有的 `MsSecCore` / `MsSecFlt` / `MsSecWfp` 平台驱动）、文件系统过滤与早期启动驱动（`WdFilter`、`WdNisDrv`、`WdBoot`）、策略与配置键、Shell/COM/WinRT 注册、`WebThreatDefense` 主机组、开机启动项、防火墙规则、计划任务、程序目录一并删除。

### 界面里的 Defender 模块

主窗口从「系统优化」往后翻一页就是，分三块：

| 区块 | 作用 |
|---|---|
| **当前状态** | 显示「已安装 / 仅剩残留 / 未安装」，以及篡改保护是否开启、有没有第三方杀毒软件。残留会给出具体条目数 |
| **彻底移除** | 勾选后随「应用更改」一起执行；执行前仍会弹出确认窗口，要求输入 `REMOVE` |
| **残留检查** | 只读检查，按服务、注册表、启动项、COM、驱动、目录、计划任务、防火墙、一致性分组列出还没清掉的东西，红色是阻塞项、黄色是残留项 |

没有任何 Defender 组件时，「彻底移除」会自动置灰，避免点了也跑不动。

### 执行前必须知道

| 项 | 说明 |
|---|---|
| **不可撤销** | 本工具没有反向操作。恢复只能靠就地升级（保留文件和程序的 Windows 安装）或全新安装 |
| **功能更新会装回来** | Windows 大版本更新会重新安装 Defender，届时需要再执行一次 |
| **篡改保护必须先关** | 微软会拦截对 Defender 的注册表/服务改动。请在「Windows 安全中心 → 病毒和威胁防护 → 管理设置」里关掉篡改保护，脚本无法代劳 |
| **没装第三方杀软等于裸奔** | 脚本会检测 Windows 安全中心注册的杀毒产品；一个都没有时会强警告，并仍要求输入确认词 |
| **需要重启** | 删除驱动和目录的收尾工作要重启后才干净 |

### 确认机制

- 图形界面：弹出专门窗口列清后果，**必须手动输入 `REMOVE`** 才能继续，点错会把输入框标红
- 命令行：同样要求输入 `REMOVE`，直接回车即跳过
- 静默模式（`-Silent`）：不会弹任何提示，**必须同时传 `-AcceptDefenderRemovalRisk`**，否则这个功能会被跳过而不是悄悄执行

### 脚本会先做的保护措施

1. 把 `WinDefend` / `WdFilter` / `WdNisDrv` / `WdBoot` 服务键与 Defender 配置/策略键导出到 `Backups\DefenderRemoval-<时间戳>\*.reg`
2. 尝试创建系统还原点（不保证成功，失败只警告不中止）
3. 按「停服务 → 删计划任务 → 删服务注册 → 删驱动文件 → 删配置与外壳注册 → 删开机启动项 → 删防火墙规则 → 删目录」的顺序执行，避免留下指向已删文件的开机驱动
4. 逐项报告没删掉的条目。Defender 的配置键和 `SecurityHealthService` 服务键的属主是 TrustedInstaller，**SYSTEM 权限也删不掉**，脚本会先把属主改成 Administrators、授予完全控制再删；这之后仍失败的才走 SYSTEM 权限的一次性计划任务重试

### 移除后自查

重启后可以跑一次只读检查，它不会改动任何东西：

```PowerShell
.\Win11Debloat.ps1 -VerifyDefenderRemoval
```

输出按「服务与驱动注册 / 注册表项 / 开机启动项 / COM 组件注册 / 驱动文件 / 程序目录 / 计划任务 / 防火墙规则 / 一致性检查」分组，末尾给出「正常 / 警告 / 失败」计数；有阻塞项时退出码为 1，方便写进自动化脚本。图形界面里的「残留检查」块是同一个数据源。

### 删到一半中断了怎么办

再跑一次就行。脚本会判断「主服务是否还在」和「还有没有残留」两件事：

- 主服务已不在但仍有残留：进入**残留清理模式**，只处理剩下的条目，不会因为「Defender 不存在」而拒绝
- 已经完全干净：明确报告「系统中不存在 Microsoft Defender 杀毒组件」并跳过，不会空转

服务管理器可能在重启前一直显示一个 `StartType` 为空的 `SecurityHealthService` 残影，那是内存缓存，不是没删干净。

### 命令行示例

```PowerShell
.\Win11Debloat.ps1 -RemoveWindowsDefender
# 无人值守（机器重装脚本里用），跳过交互：
.\Win11Debloat.ps1 -RemoveWindowsDefender -Silent -AcceptDefenderRemovalRisk
```

想先看它到底会删什么、不实际执行：

```PowerShell
.\Win11Debloat.ps1 -RemoveWindowsDefender -WhatIf
```

> 命令行模式下脚本跑完会停在「按任意键退出」，这是一层防窗口闪退的保护。写进自动化脚本时记得加 `-Silent`，否则会一直等你按键。

> 微软不支持客户端系统卸载 Defender，出问题别指望官方支持。这个功能只写给「清楚自己在干什么」的人。

## 性能

`v0.1.5.1` 实测（Build 26300，同一台机器冷启动，从双击到窗口可交互）。`v0.1.5.2` 之后各版都没碰启动路径（`v0.1.5.4` / `v0.1.5.5` 只动了打包脚本与发布脚本，`v0.1.5.6` 跟进上游 2026.12.09），数据沿用：

| 指标 | 上一版 | 现在 |
|---|---|---|
| 首帧可交互 | 4.7 秒 | **3.7 秒** |
| 应用列表就绪 | 4.8 秒 | **4.2 秒** |

主要的四处改动：

- **Defender 状态不在启动时扫了**，改为首次打开「Windows Defender」页才查。机器上 Defender 已被移除时，那一次扫描要跑满 5 秒，而启动时根本没人看那一页
- **全部功能项的当前状态与预设状态改为首帧之后再读**，不再按住启动画面
- **语言资源改为一次遍历建表**，不再每个键都重走一遍回退链
- **应用列表名称列的共享宽度改为整表一次设置**，避免边加行边重算

剩下这 3.7 秒花在哪：约 1 秒是 84 个脚本被逐个加载，约 1.5 秒是 WPF 解析界面文件，其余是窗口事件挂载与 100 多个功能项控件的创建。这是「纯脚本 + WPF」方案的固定成本，除非改成编译型程序，否则压不下去。

## 语言与主题

- **默认自动跟随系统**：系统界面语言为中文（`zh-*`）时自动加载中文，其他语言回退英文。
- **主窗口可随时切换**：右上角「设置」里改主题（自动 / 浅色 / 深色）与语言，改完立即生效，选择会记在 `%LOCALAPPDATA%\Win11Debloat\Preferences.json`。
- **强制指定语言**：加 `-Language` 参数，例如 `.\Win11Debloat.ps1 -Language zh-CN`，优先级高于已保存的偏好。
- **发行包只带简体中文与英文两套界面**，语言选择里也只有这两项。原因是控制台与日志的中文化同样只有这两套，其他语种只会得到「当地语言界面 + 英文控制台」的半吊子组合，不如不做。
- 仓库源码里保留了上游全部 14 套语言包（德 / 英 / 西 / 法 / 意 / 日 / 韩 / 荷 / 葡 / 俄 / 土 / 越 / 繁中 / 简中），为的是同步上游时不产生冲突；`Build-Release.ps1` 打包时只复制 `en-US` 与 `zh-CN`。想临时用别的语言，从源码目录直接跑即可。
- `Run.bat` 读注册表的 `LocaleName` 判断中文区域，PowerShell 内部用的是系统界面语言（`CurrentUICulture`）。绝大多数机器两者一致；若你把界面语言和区域格式设成不同（如英文界面 + 中文区域），两处提示可能语言不同，属正常现象。
- 语言文件位于 `Config/Languages/<语言代码>/`，想改措辞直接编辑对应 JSON 即可，无需动脚本。新增语言时缺键会自动回退英文，不会报错。

## 与上游的差异

| 改动 | 说明 |
|---|---|
| **彻底移除 Microsoft Defender** | 上游没有的功能：删除服务注册（含 `MsSec*` 平台驱动）、过滤与早期启动驱动、策略与配置键、Shell/COM/WinRT 注册、`WebThreatDefense` 主机组、开机启动项、防火墙规则、任务与目录，不可撤销。入口是主窗口独立的「Windows Defender」页与 `-RemoveWindowsDefender`，带 `REMOVE` 输入确认；另有只读的 `-VerifyDefenderRemoval` 自查入口 |
| **控制台与日志中文包** | 上游的 `Console.json` 机制没有任何数据文件，控制台与日志全是英文。本仓库补了 `zh-CN/Console.json`（356 条）与 `en-US/Console.json` 基线，按「英文原文 → 译文」映射，缺译回退原文 |
| 启动路径微调 | 首帧 4.7 秒 → 3.7 秒，应用列表 4.8 秒 → 4.2 秒（延迟 Defender 扫描、延迟状态读取、语言资源一次建表、列表列宽整表设置）。剩下的开销是「纯脚本 + WPF」的固定成本，不作为卖点 |
| 中文包补充 | 直接采用上游简体中文包的措辞（跟随上游重写，避免每次同步都产生文案冲突），并补齐 Defender、设置窗口相关键与上游新增功能的条目 |
| 非管理员自动提权 | 不再询问 `y/n`，直接请求 UAC（上游需手动确认） |
| 一键脚本下载本仓库发布版 | `Scripts/Get.ps1` 默认取本仓库最新 Release 的 `Win11Debloat.zip`，并用同批发布的 `SHA256SUMS` 校验；`-Dev` 仍指向上游开发分支 |
| `Run.bat` 中英文分流 | 按 `LocaleName` 判断，中文系统显示中文提示 |
| 反馈入口指向本仓库 | `Run.bat` 的 issue 提示、主窗口「反馈问题」菜单、应用失败时的上报按钮，均指向本仓库 issues（上游 Wiki 链接保留，因为说明文档仍在上游） |
| 彻底移除不写入预设 | `LastUsedSettings.json` 会排除 Defender 移除，「使用上次设置」不会重放这个不可逆操作 |
| 保留上游完整历史 | 本仓库带上游提交历史一起发布，与上一次跟进的上游 Release 有共同祖先，可以直接 `git merge upstream/master`。同步方式见下一节 |

## 同步上游更新

本仓库保留了上游的提交历史，与上一次跟进的上游 Release（`ba69448`，2026.12.09）有共同祖先，正常合并即可：

```PowerShell
git remote add upstream https://github.com/Raphire/Win11Debloat.git
git fetch upstream --no-tags
git merge upstream/master
```

`--no-tags` 是必要的：本仓库只保留自己的版本标签（`v0.1.x`），加上它上游那几十个日期标签才不会被顺手拉进来。

冲突集中在两类文件：

1. **本仓库独有的文件**：Defender 相关脚本、`Config/Languages/*/Console.json`、`Assets/Images/*.png`。上游不碰它们，冲突时保留本地内容；`Assets/Images/` 万一被上游整目录覆盖，同步后要重拍预览图
2. **两边都改过的文件**：以上游为骨架逐块重放本地改动，不要整份覆盖（范围用 `git diff --stat ba69448 HEAD` 查）

**语言包以上游为准**，只把 `Console.json` 与 Defender 相关键补回去。

合并完跑 `.\Tools\Run-Tests.ps1`，全绿再提交推送。注意 `Import-LanguageFile.ps1` 一旦整份换成上游版，本仓库追加的 `Get-ConsoleText` 会一起消失，控制台前几百行输出会报「找不到命令」。

## Q&A

**Q：双击 `Win11Debloat.ps1`，弹出来一个记事本，是脚本坏了吗？**

A：没坏。Windows 默认把 `.ps1` 交给编辑器打开，不是给你运行的。双击 **`Run.bat`** 就对了，或者按方法三从 PowerShell 里跑。

**Q：界面或者控制台出现几个乱码字，怎么处理？**

A：八成是你手动改过 `Config/Languages/` 里的 JSON。这些文件必须是 **UTF-8 无 BOM**，Windows 记事本有时候会自作多情加上 BOM。用 VS Code 打开，右下角编码改成「UTF-8」再存一次即可。

**Q：改完后悔了，能还原吗？**

A：能。绝大多数改动都有反向开关，预装应用也能从 Microsoft Store 装回来，具体步骤看[上游 Wiki 的还原说明](https://github.com/Raphire/Win11Debloat/wiki/Reverting-Changes)。**唯一的例外是「彻底移除 Defender」**——那个删完就回不来了，只能就地升级或重装系统。

**Q：我装的是 PowerShell 7，能用吗？**

A：不能。`pwsh` 里 Appx 模块直接报错，应用移除会静默失败，所以脚本检测到 pwsh 会主动退出。用开始菜单里那个蓝色的 Windows PowerShell 5.1。

**Q：Defender 删掉之后，Windows 更新会偷偷装回来吗？**

A：**功能更新（大版本升级）会**，累积更新一般不会。所以每次大版本更新后跑一次 `.\Win11Debloat.ps1 -VerifyDefenderRemoval` 看一眼，装回来了就再执行一次移除。

**Q：Defender 删除后，安全中心一直红着报警怎么办？**

A：装一个第三方杀软（Kaspersky、Bitdefender、火绒都行），安全中心会把它认成主防，红条自己就没了。要是一个杀软都不想装，那就是主动选择裸奔——这个功能本来就只写给「清楚自己在干什么」的人。

**Q：这脚本会收集我的数据吗？**

A：不会。整个东西就是本地跑的 PowerShell + WPF，没有遥测、没有回传。联网只发生在两处：一键脚本下载发布包、以及通过 winget 读取应用列表。

**Q：既然上游也支持中文，这个仓库和上游到底差在哪？**

A：两处：**上游没有的 Defender 移除模块**、**覆盖控制台与日志的中文包**（上游有机制、零数据）。启动路径也调过一轮（首帧 4.7 秒 → 3.7 秒），但剩下的是 WPF 方案的固定成本，不拿它当卖点。逐条对照在上面「与上游的差异」表里。

## 致谢

**地基是上游的。** 清理规则、注册表项、应用清单、界面骨架，都是 [@Raphire](https://github.com/Raphire) 的 [Win11Debloat](https://github.com/Raphire/Win11Debloat) 和它[所有贡献者](https://github.com/Raphire/Win11Debloat/graphs/contributors)几年攒下来的。没有那几百个提交，这里一个字也写不出来。

这个仓库在上面加的楼层：

- **彻底移除 Microsoft Defender**——从服务注册、`MsSec*` 平台驱动、过滤与早期启动驱动，到 Shell / COM / WinRT 注册、`WebThreatDefense` 主机组、防火墙规则、计划任务、程序目录，加上残留检测和只读自查 `-VerifyDefenderRemoval`。连「删到一半中断了怎么补刀」「属主是 TrustedInstaller 时怎么夺权」都是自己踩出来的
- **控制台与日志中文包**（356 条）——上游有 `Console.json` 的机制，却一条数据都没写
- 一键脚本、自动提权、反馈入口这些适配

用得顺手的话，Star 给[上游仓库](https://github.com/Raphire/Win11Debloat)——真正干活的是他们；觉得 Defender 模块和中文输出有用，也欢迎给[这个仓库](https://github.com/Swipa5fox/Win11Debloat-zh)点一个。

本项目遵循 [MIT 许可证](./LICENSE)，与上游一致。

## Star History

<a href="https://www.star-history.com/?repos=swipa5fox%2Fwin11debloat-zh&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=swipa5fox/win11debloat-zh&type=date&theme=dark&legend=top-left" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=swipa5fox/win11debloat-zh&type=date&legend=top-left" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=swipa5fox/win11debloat-zh&type=date&legend=top-left" />
 </picture>
</a>
