#Requires -Version 7.0
<#
Build the portable KukocView release with PowerShell 7 on Windows x64.
Run .\Build-Win10-x64.ps1 from the repository root. See KukocView.md.
#>
[CmdletBinding()]
param(
    [string]$Proxy,
    [string]$DotnetRoot = '',
    [string]$VsRoot = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools',
    [string]$Toolset = '14.34.31933',
    [string]$WindowsSdk = '10.0.26100.0',
    [string]$WorkDir = (Join-Path ([IO.Path]::GetTempPath()) 'KukocView-Build'),
    [string]$OutputDir = (Join-Path $PSScriptRoot 'source\__artifacts\bundle')
)
$ErrorActionPreference = 'Stop'
$workDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($WorkDir)
$OutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)
$sourcePath = (Resolve-Path (Join-Path $PSScriptRoot 'source')).Path
$vs = $VsRoot
$vc = Join-Path $vs "VC\Tools\MSVC\$Toolset"
$kits = 'C:\Program Files (x86)\Windows Kits\10'
foreach ($item in @("$vc\bin\Hostx64\x64\link.exe", "$vc\lib\x64\libcmt.lib", "$kits\Lib\$WindowsSdk\um\x64\kernel32.lib", "$kits\Lib\$WindowsSdk\ucrt\x64\ucrt.lib")) {
    if (-not (Test-Path -LiteralPath $item)) { throw "缺少编译组件 $item" }
}
if (-not $DotnetRoot) {
    $DotnetRoot = Split-Path (Get-Command dotnet.exe).Source
}
$DotnetRoot = (Resolve-Path -LiteralPath $DotnetRoot).Path
$stamp = [DateTime]::Now.ToString('yyyyMMdd-HHmmss-fff')
$stage = Join-Path $workDir "build-$stamp"
$src = Join-Path $stage 'source'
$vars = @{
    NO_PROXY='localhost,127.0.0.1'
    DOTNET_ROOT=$DotnetRoot
    PATH="$DotnetRoot;$vc\bin\Hostx64\x64;$kits\bin\$WindowsSdk\x64;$env:PATH"
    LIB="$vc\lib\x64;$kits\Lib\$WindowsSdk\um\x64;$kits\Lib\$WindowsSdk\ucrt\x64"
    INCLUDE="$vc\include;$kits\Include\$WindowsSdk\um;$kits\Include\$WindowsSdk\shared;$kits\Include\$WindowsSdk\ucrt;$kits\Include\$WindowsSdk\winrt"
    DOTNET_CLI_HOME="$workDir\dotnet-home"
    NUGET_PACKAGES="$workDir\nuget"
    NUGET_HTTP_CACHE_PATH="$workDir\http-cache"
    APPDATA="$workDir\appdata"
    TMP="$workDir\temp"
    TEMP="$workDir\temp"
    DOTNET_CLI_TELEMETRY_OPTOUT='1'
    DOTNET_NOLOGO='1'
    DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE='1'
    DOTNET_GENERATE_ASPNET_CERTIFICATE='false'
    AVALONIA_TELEMETRY_OPTOUT='1'
    MSBUILDDISABLENODEREUSE='1'
}
if ($Proxy) { $vars.HTTP_PROXY = $Proxy; $vars.HTTPS_PROXY = $Proxy }
$old = @{}
try {
    foreach ($name in $vars.Keys) {
        $old[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name,$vars[$name])
    }
    New-Item -ItemType Directory -Path $stage,$env:TMP,$env:APPDATA -Force | Out-Null
    $dotnet = Join-Path $DotnetRoot 'dotnet.exe'
    if (-not ((& $dotnet --list-sdks) -match '^11\.')) { throw '需要 .NET 11 SDK x64，请指定 -DotnetRoot。' }
    Write-Host "MSVC $Toolset / Windows SDK $WindowsSdk / win-x64 Native AOT"
    $PSNativeCommandUseErrorActionPreference = $false
    robocopy.exe $sourcePath $src /E /XJ /R:1 /W:1 /XD bin obj __artifacts .vs /NFL /NDL /NJH /NJS /NP
    if ($LASTEXITCODE -ge 8) { throw '无法复制源码。' }
    $config = Join-Path $stage 'NuGet.Config'
    Set-Content -LiteralPath $config -Value '<configuration><packageSources><clear/><add key="nuget.org" value="https://api.nuget.org/v3/index.json"/></packageSources></configuration>'
    $project = Join-Path $src 'ImageGlass.Win32\ImageGlass.Win32.csproj'
    $pub = Join-Path $src '__artifacts\publish\win-x64'
    & $dotnet restore $project -r win-x64 -p:Platform=x64 -p:Configuration=Release --configfile $config
    if ($LASTEXITCODE -ne 0) { throw 'NuGet 还原失败。' }
    & $dotnet publish $project --no-restore -c Release -r win-x64 -p:Platform=x64 -p:KukocViewPortable=true -p:IlcUseEnvironmentalTools=true -o $pub
    if ($LASTEXITCODE -ne 0) { throw 'Native AOT 发布失败。' }
    Copy-Item -Path "$src\__assets\__app\*" -Destination $pub -Recurse -Force
    Copy-Item -LiteralPath "$PSScriptRoot\LICENSE","$PSScriptRoot\KukocView.md" -Destination $pub
    & "$src\__assets\win\script-pack-win-zip.ps1" -Platform x64 -SkipPublish
    $zip = Get-ChildItem -Path "$src\__artifacts\bundle\*_win-x64.zip" -File | Select-Object -First 1
    if (-not $zip) { throw '没有生成 ZIP。' }
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    $outFile = Join-Path $OutputDir $zip.Name
    [IO.File]::Copy($zip.FullName, $outFile, $false)
    Write-Host "便携包已生成 $outFile"
    Write-Host "SHA256 $((Get-FileHash -LiteralPath $outFile).Hash)"
} finally {
    foreach ($name in $old.Keys) { [Environment]::SetEnvironmentVariable($name,$old[$name]) }
}
