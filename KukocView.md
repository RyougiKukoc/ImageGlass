# KukocView · Windows 10 x64

KukocView 是基于 [ImageGlass](https://github.com/d2phap/ImageGlass) 的非官方 Windows x64 分支，由 RyougiKukoc 于 2026 年 12 月 27 日修改。上游版本为 10.1.0.1221，基准提交为 a16ab3cff1344c87c183ea4437375071706bb91d。

## 使用

两个版本都面向 Windows 10 x64 1809（内部版本 17763）及以上，采用自包含的 Native AOT 编译，无需另装 .NET 运行时。程序和安装包均未签名。

| 版本 | 如何使用 | 设置和缓存 |
| --- | --- | --- |
| 安装版 MSI | 双击安装，仅为当前用户安装到 `%LOCALAPPDATA%\Programs\KukocView`，从开始菜单启动。可勾选桌面快捷方式。 | `%LOCALAPPDATA%\KukocView` |
| 便携版 ZIP | 完整解压到可写目录，保留 `.igportable` 文件，运行 `KukocView.exe`。 | 程序所在目录 |

安装程序不更改默认图片查看器。安装版和便携版分别保存设置，请勿将便携版覆盖到安装目录。需要卸载时，先退出程序，再到 Windows「设置 → 应用 → 应用和功能」中卸载 KukocView。卸载保留个人设置和缓存。如果曾在应用内注册文件关联，可以先在应用内取消注册。

- **设置 → 查看器 → 移动**。默认开启「切换同尺寸图片时保持缩放比例和画面中心」。手动放大、平移后切换上一张或下一张，若两张图片宽高相同，就继续查看相同区域。不同尺寸沿用原有缩放规则。已启用的锁定缩放模式优先。
- **设置 → 查看器 → 外观**。在「降低显示色深时的抖动算法」中选择 Bayer 8 × 8、交错梯度噪声（IGN）或白噪声，默认关闭。仅在源图和解码后像素的通道精度都高于 8 位或 10 位渲染表面时应用。系统后续合成和显示器面板位深不在此检测范围内。抖动只作用于显示，不写入原图。
- 已移除购买和升级推广入口，保留上游的授权校验及功能限制。
- 本分支使用独立的应用名称和图标。默认关闭上游自动更新检查。手动检查更新仍查询上游，获取定制版请访问 [本分支的发布页](https://github.com/RyougiKukoc/ImageGlass/releases)。

## 对应源码和构建

两个版本使用相同的 [程序源码](https://github.com/RyougiKukoc/ImageGlass/tree/v10.1.0.1221-win10-x64.1) 和可执行文件。安装包脚本后续加入 [win10-viewer 分支](https://github.com/RyougiKukoc/ImageGlass/tree/win10-viewer)。在该分支的仓库根目录使用 PowerShell 7 构建便携版。

~~~powershell
pwsh -NoProfile -File .\Build-Win10-x64.ps1 -Proxy http://127.0.0.1:7890
~~~

如无需代理可省略 -Proxy。构建使用 .NET SDK 11.0.101 x64、Visual Studio 2022 Build Tools、MSVC v143 14.34.31933 和 Windows SDK 10.0.26100.0。可用 -DotnetRoot、-VsRoot、-Toolset、-WindowsSdk 指定本机目录或版本。默认输出到 source\__artifacts\bundle，可通过 -OutputDir 选择空目录。构建过程使用独立临时目录，不覆盖同名 ZIP。

### 构建安装版

先完成上面的 ZIP 构建，或准备从本仓库发布页下载并校验过的同版本 ZIP。以下命令使用 WiX 5.0.2 和同版本的 UI 扩展。请在仓库根目录执行，安装工具和添加扩展的两条命令只需运行一次。

~~~powershell
$env:DOTNET_ROLL_FORWARD = 'Major'
dotnet tool install wix --tool-path .\.wix\tools --version 5.0.2
.\.wix\tools\wix.exe extension add WixToolset.UI.wixext/5.0.2
.\Build-MSI-Win10-x64.ps1 -Wix .\.wix\tools\wix.exe
~~~

如果使用下载的 ZIP，给打包脚本加上 `-ZipPath .\KukocView_10.1.0.1221_win-x64.zip`。脚本沿用 ZIP 中的程序、依赖和资源，去掉便携模式标记，更新随包说明。生成的 MSI 通过 Windows Installer 校验后写入 `source\__artifacts\bundle`，可用 `-OutputDir` 指定其他目录。

## 授权和致谢

原项目版权归 Dương Diệu Pháp 及相关贡献者所有。本修改版按 GNU GPL v3 发布，不提供任何担保。完整许可见随包 LICENSE，第三方组件许可见 _credits。ImageGlass 名称及标志属于原作者，本文中的原项目名称用于说明来源和兼容性。
