#Requires -Version 7.0
<#
Create a per-user x64 MSI from a clean KukocView release ZIP. Uses the same
native executable and DLLs. Run from a directory containing the WiX UI extension.
#>
[CmdletBinding()]
param(
    [string]$ZipPath,
    [string]$OutputDir = (Join-Path $PSScriptRoot 'source\__artifacts\bundle'),
    [string]$Wix = 'wix.exe',
    [string]$WorkDir = (Join-Path ([IO.Path]::GetTempPath()) 'KukocView-MSI')
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$version = [version]([xml](Get-Content -Raw -LiteralPath "$PSScriptRoot\source\Directory.Build.props")).Project.PropertyGroup.IgVersion
$stem = "KukocView_$($version)_win-x64"
if (!$ZipPath) { $ZipPath = Join-Path $PSScriptRoot "source\__artifacts\bundle\$stem.zip" }
$ZipPath = (Resolve-Path -LiteralPath $ZipPath).Path
$OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
$WorkDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($WorkDir)
$target = Join-Path $OutputDir "$stem.msi"
if (Test-Path -LiteralPath $target) { throw "文件已存在，请用 -OutputDir 指定新目录 $target" }
if ((& $Wix --version) -notmatch '^5\.0\.2(\+|$)') { throw '需要 WiX 5.0.2，详见 KukocView.md' }

$stage = Join-Path $WorkDir ([guid]::NewGuid().ToString('N'))
$payload = Join-Path $stage $stem
$icon = Join-Path $PSScriptRoot 'source\ImageGlass.Win32\icon256.ico'
New-Item -ItemType Directory -Path $stage -Force | Out-Null
[IO.Compression.ZipFile]::ExtractToDirectory($ZipPath, $stage)
$exe = Get-Item -LiteralPath "$payload\KukocView.exe"
if ($exe.VersionInfo.ProductName -ne 'KukocView' -or [version]$exe.VersionInfo.FileVersion -ne $version) {
    throw 'ZIP 内的程序名称或版本与当前源码不符。'
}
# A fixed allowlist excludes files created by running a portable copy.
$top = @('KukocView.exe', 'av_libglesv2.dll', 'libHarfBuzzSharp.dll', 'libSkiaSharp.dll',
    'Magick.Native-Q16-HDRI-OpenMP-x64.dll', 'vcomp140.dll', 'default.webp', 'LICENSE', 'KukocView.md')
$rootNames = @(Get-ChildItem -LiteralPath $payload -File -Force | ForEach-Object Name)
if (Compare-Object ($top + '.igportable') $rootNames) { throw '请使用原始便携 ZIP 包。' }
Copy-Item -LiteralPath "$PSScriptRoot\KukocView.md" -Destination $payload -Force

# Each directory gets one stable, per-user registry key path. RemoveFolder
# only removes empty directories. User preferences live outside INSTALLFOLDER.
$dirs = [ordered]@{
    ''                   = 'DF4049C0-4984-4F49-AFB1-03FBDFBB0A29'
    '_credits'           = 'BC23374B-B1EA-4AC4-9E58-5EEF3FA27957'
    '_ext_icons'         = 'F72FE347-647A-40AA-9298-F2D087971C5A'
    '_lang'              = 'E4F9D207-BC7D-42D5-B9DA-337FA6B9E480'
    '_themes'            = '7316EA37-83CF-460A-8B46-4E4237C4DFEF'
    '_themes\Kobe'       = '3D2F7469-D013-42E9-BEF6-7CE82F1A4F67'
    '_themes\Kobe-Light' = '5AD60CAF-9AC8-4EFA-8EB8-98B1E722D24F'
    '_transitions'       = '184450E4-4AA7-4B3E-A790-ED06AAD7CD6F'
}
$actualDirs = @(Get-ChildItem -LiteralPath $payload -Directory -Recurse -Force |
    ForEach-Object { [IO.Path]::GetRelativePath($payload, $_.FullName) })
if (Compare-Object @($dirs.Keys | Where-Object { $_ }) $actualDirs) {
    throw 'ZIP 目录结构已变化，请核对打包目录列表。'
}
$manifest = Join-Path $stage 'Payload.wxs'
$xml = [Xml.XmlWriter]::Create($manifest)
function Write-Element([string]$Name, [hashtable]$Attributes, [switch]$Open) {
    $xml.WriteStartElement($Name, 'http://wixtoolset.org/schemas/v4/wxs')
    foreach ($key in $Attributes.Keys) { $xml.WriteAttributeString($key, $Attributes[$key]) }
    if (!$Open) { $xml.WriteEndElement() }
}
try {
    Write-Element Wix @{} -Open
    Write-Element Fragment @{} -Open
    Write-Element ComponentGroup @{ Id = 'Payload' } -Open
    foreach ($dir in $dirs.Keys) {
        $id = 'App' + ($dir -replace '[\\-]', '_')
        $attrs = @{ Id = $id; Guid = $dirs[$dir]; Directory = 'INSTALLFOLDER' }
        if ($dir -eq '_themes') {
            $attrs.Directory = 'Themes'
        } elseif ($dir.StartsWith('_themes\')) {
            $attrs.Directory = 'Themes'
            $attrs.Subdirectory = [IO.Path]::GetFileName($dir)
        } elseif ($dir) {
            $attrs.Subdirectory = $dir
        }
        Write-Element Component $attrs -Open
        Write-Element RegistryValue @{ Root='HKCU'; Key='Software\RyougiKukoc\KukocView\Setup';
            Name=$id; Value="$version"; Type='string'; KeyPath='yes' }
        Write-Element RemoveFolder @{ Id="Clean$id"; On='uninstall' }
        foreach ($file in (Get-ChildItem -LiteralPath (Join-Path $payload $dir) -Force -File | Sort-Object Name)) {
            if (!$dir -and $file.Name -eq '.igportable') { continue }
            $fileAttrs = @{ Source = $file.FullName }
            if ($dir -and $file.Extension -notin '.json','.svg','.webp','.txt','.ico','.glsl') { throw "Unexpected asset $file" }
            Write-Element File $fileAttrs
        }
        $xml.WriteEndElement()
    }
    $xml.WriteEndDocument()
} finally { $xml.Dispose() }

# Use the fork's own icon in all dialogs, independent of the upstream MSI assets.
Add-Type -AssemblyName System.Drawing
$ico = [Drawing.Icon]::new($icon, 256, 256)
$bitmap = $ico.ToBitmap()
try { $bitmap.Save("$stage\logo.png", [Drawing.Imaging.ImageFormat]::Png) }
finally { $bitmap.Dispose(); $ico.Dispose() }
& "$PSScriptRoot\source\__assets\win\msi\script-generate-msi-art.ps1" -Source "$stage\logo.png" -OutDir $stage -Scale 2

$package = Join-Path $stage "$stem.msi"
$pdb = Join-Path $stage 'KukocView.wixpdb'
$wixArgs = @(
    'build', "$PSScriptRoot\installer\KukocView.wxs", $manifest,
    '-arch', 'x64', '-ext', 'WixToolset.UI.wixext/5.0.2', '-culture', 'zh-CN',
    '-d', "Version=$version", '-d', "VersionLine=$($version.ToString(3))", '-d', "Revision=$($version.Revision)",
    '-d', "Icon=$icon", '-d', "Art=$stage", '-intermediatefolder', "$stage\obj",
    '-pdb', $pdb, '-o', $package
)
& $Wix @wixArgs
if ($LASTEXITCODE) { throw 'MSI 构建失败。' }
# The launch conditions enforce per-user scope (ICE91) and compare the fourth version field (ICE61).
& $Wix msi validate $package -pdb $pdb -sice ICE61 -sice ICE91
if ($LASTEXITCODE) { throw 'MSI 验证失败。' }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
[IO.File]::Copy($package, $target, $false)
Write-Host "MSI $target"
Write-Host "SHA256 $((Get-FileHash -LiteralPath $target).Hash)"
