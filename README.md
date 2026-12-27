<p align="center">
  <img src="source/__assets/__app/_themes/Kobe/logo.svg" width="84" height="84" alt="KukocView 图标">
</p>

<h1 align="center">KukocView</h1>

<p align="center">
  面向 Windows 10 x64 的便携看图工具，适合逐张对比同一位置的细节。
</p>

<p align="center">
  <a href="https://github.com/RyougiKukoc/ImageGlass/releases/download/v10.1.0.1221-win10-x64.1/KukocView_10.1.0.1221_win-x64.zip"><strong>下载便携版 ZIP · 10.1.0.1221</strong></a>
  · <a href="https://github.com/RyougiKukoc/ImageGlass/releases">所有版本</a>
  · <a href="https://github.com/RyougiKukoc/ImageGlass/releases/download/v10.1.0.1221-win10-x64.1/SHA256SUMS.txt">SHA-256 校验值</a>
</p>

KukocView 是 [ImageGlass](https://github.com/d2phap/ImageGlass) 的非官方分支。切换同尺寸图片时，**缩放比例和画面中心保持不变**。查看高色深图片时，可以在 **Bayer、IGN 和白噪声** 三种抖动算法之间切换，比较渐变中的色带和颗粒感。

## 切换图片，继续看同一处细节

对比两张 3840 × 2160 的截图时，先把第一张放大到 300%，再把右上方的一行小字拖到窗口中央。切到下一张时，同一位置仍在窗口中央，缩放比例也保持在 300%。切回上一张也一样。

**设置 → 查看器 → 移动 → 切换同尺寸图片时保持缩放比例和画面中心**，默认开启。

- 普通窗口、最大化和全屏都支持，适合来回检查截图、连拍照片或不同参数的渲染结果。
- 宽度和高度都相同时才保留视野。切到 1920 × 1080 的图片时，即使宽高比相同，也会按原有缩放规则显示。
- 如果启用了「锁定缩放比例」，该模式优先。

## 降低显示色深时，选择抖动算法

高色深照片中的天空、阴影等平滑渐变，在降低色深时可能出现色带。可以在 **设置 → 查看器 → 外观 → 降低显示色深时的抖动算法** 中选择以下算法，或保留默认的「关闭」。

| 算法 | 同一块中灰的抖动纹理 | 纹理特点 |
| --- | --- | --- |
| 有序抖动（Bayer 8 × 8） | ![规则的棋盘格](.github/assets/kukocview/bayer.png) | 按 8 × 8 矩阵重复排列，图案规整 |
| 交错梯度噪声（IGN） | ![交错排列的细纹](.github/assets/kukocview/ign.png) | 明暗像素交错分布，能看到细密的斜纹 |
| 白噪声 | ![不规则分布的颗粒](.github/assets/kukocview/white-noise.png) | 颗粒分布不规则，局部可见颗粒聚集 |

上图由本分支的渲染器生成。为便于比较纹理，示例放大到原尺寸的 3 倍，并增强了对比度。实际输出的两个灰阶仅相差一级（127 和 128）。

**抖动只影响显示，不改动原图。** 例如，如果解码器保留了 16 位 PNG 的高精度，显示到 8 位绘图表面时就会应用所选算法。8 位图片显示在同一表面上时会跳过抖动。

算法支持每通道 8 位或 10 位的绘图表面，要求源图和解码后的像素精度都高于该表面的位深。即使显示器支持 10 位，应用实际使用的绘图表面也可能是 8 位。

## 便携版与更新

1. 在 Windows 10 x64 1809（内部版本 17763）或更高版本上，将 ZIP 完整解压到可写目录。
2. 运行 `KukocView.exe`。保留同目录的 `.igportable`，设置和缓存会保存在程序目录中。
3. 从[本仓库的 Releases](https://github.com/RyougiKukoc/ImageGlass/releases) 获取更新。默认关闭上游自动更新检查，应用内的手动检查仍会查询上游版本。

本分支使用独立的名称和图标，移除了购买和升级推广入口，保留上游的授权校验和功能限制。便携版采用 Native AOT 编译，无需另装 .NET 运行时。可执行文件未签名。

## 从源码构建

检出 `win10-viewer` 分支，在仓库根目录用 PowerShell 7 运行[构建脚本](Build-Win10-x64.ps1)。发布版使用 .NET SDK 11.0.101 x64、Visual Studio 2022 Build Tools、MSVC v143 和 Windows SDK 10.0.26100.0。

```powershell
pwsh -NoProfile -File .\Build-Win10-x64.ps1
```

使用本地代理时，在命令末尾加上 `-Proxy http://127.0.0.1:7890`。生成的 ZIP 位于 `source\__artifacts\bundle`。工具链版本、路径参数和发布标签见[构建说明](KukocView.md)。

## 上游与许可

本分支基于 Dương Diệu Pháp 及贡献者维护的 [ImageGlass 10.1.0.1221](https://github.com/d2phap/ImageGlass/tree/a16ab3cff1344c87c183ea4437375071706bb91d)，按 [GNU GPL v3](LICENSE) 发布。完整的上游项目介绍保存在 [README.upstream.md](README.upstream.md)。
