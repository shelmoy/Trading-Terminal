[CmdletBinding()]
param(
    [string]$PrimaryRoot = 'C:\OpenAlgo\apps\Kotak',
    [string]$FyersRoot = 'C:\OpenAlgo\apps\FYERS',
    [string]$InstallRoot = 'C:\OpenAlgo\tools'
)
$ErrorActionPreference = 'Stop'
$InstallRoot = [IO.Path]::GetFullPath($InstallRoot)
foreach ($root in @($PrimaryRoot, $FyersRoot)) {
    if (-not (Test-Path -LiteralPath (Join-Path $root 'app.py'))) { throw "OpenAlgo was not found in $root" }
}
foreach ($name in @('BrokerServers.ps1', 'BrokerServers.UI.ps1', 'run_broker_instance.py', 'New-TradingServersIcon.ps1', 'TradingServersLauncher.cs')) {
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $name))) { throw "Missing controller source: $name" }
}
New-Item -ItemType Directory -Path $InstallRoot -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$backupRoot = Join-Path $InstallRoot "backups\$stamp"
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
$legacyTargets = @()
foreach ($root in @($PrimaryRoot, $FyersRoot)) {
    foreach ($name in @('open_openalgo.bat', 'stop_openalgo.bat', 'restart_openalgo.bat')) {
        $legacyTargets += [IO.Path]::GetFullPath((Join-Path $root $name))
    }
}
$legacyTargets += @((Join-Path $FyersRoot 'Start-FYERS.cmd'), (Join-Path $FyersRoot 'Stop-FYERS.cmd'))
$shell = New-Object -ComObject WScript.Shell
$shortcutFolders = @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('CommonDesktopDirectory'),
    (Join-Path $env:USERPROFILE 'Desktop'),
    (Join-Path $env:USERPROFILE 'OneDrive\Desktop'),
    [Environment]::GetFolderPath('Programs'),
    [Environment]::GetFolderPath('Startup')
) | Select-Object -Unique
$retired = @()
foreach ($folder in $shortcutFolders) {
    if (-not $folder -or -not (Test-Path -LiteralPath $folder)) { continue }
    foreach ($file in @(Get-ChildItem -LiteralPath $folder -Filter '*.lnk' -File -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.BaseName -match 'OpenAlgo|FYERS|Kotak' })) {
        $shortcut = $shell.CreateShortcut($file.FullName)
        if ($shortcut.TargetPath -in $legacyTargets) {
            Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $backupRoot ($retired.Count.ToString() + '-' + $file.Name))
            $retired += $file.FullName
        }
    }
}
# Build the icon and launcher before replacing installed controller files.
$engine = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
$stagedIcon = Join-Path $backupRoot 'TradingServers-Prism.ico'
& $engine -NoProfile -STA -File (Join-Path $PSScriptRoot 'New-TradingServersIcon.ps1') -Path $stagedIcon
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $stagedIcon)) { throw 'Could not generate the Trading Servers icon.' }

$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $compiler)) { $compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
if (-not (Test-Path -LiteralPath $compiler)) { throw 'Windows .NET Framework C# compiler was not found.' }
$automationAssembly = & $engine -NoProfile -NonInteractive -Command '[System.Management.Automation.PowerShell].Assembly.Location'
if ($LASTEXITCODE -ne 0 -or -not $automationAssembly -or -not (Test-Path -LiteralPath $automationAssembly)) {
    throw 'The Windows PowerShell hosting assembly was not found.'
}
$launcherSource = Join-Path $PSScriptRoot 'TradingServersLauncher.cs'
$signatureText = (Get-FileHash -LiteralPath $launcherSource).Hash + (Get-FileHash -LiteralPath $stagedIcon).Hash
$signatureHasher = [Security.Cryptography.SHA256]::Create()
try { $launcherSignature = ([BitConverter]::ToString($signatureHasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($signatureText)))).Replace('-', '').Substring(0, 12) }
finally { $signatureHasher.Dispose() }
$launcherPath = Join-Path $InstallRoot ('TradingServers-' + $launcherSignature + '.exe')
if (-not (Test-Path -LiteralPath $launcherPath)) {
    $stagedLauncher = Join-Path $backupRoot 'TradingServers.exe'
    & $compiler /nologo /target:winexe /optimize+ /reference:System.Windows.Forms.dll "/reference:$automationAssembly" "/win32icon:$stagedIcon" "/out:$stagedLauncher" $launcherSource
    if ($LASTEXITCODE -ne 0) { throw 'Could not compile the desktop launcher.' }
    Move-Item -LiteralPath $stagedLauncher -Destination $launcherPath
}

$controllerFiles = @('BrokerServers.ps1', 'BrokerServers.UI.ps1', 'run_broker_instance.py')
foreach ($name in ($controllerFiles + 'TradingServers-Prism.ico')) {
    $destination = Join-Path $InstallRoot $name
    if (Test-Path -LiteralPath $destination) { Copy-Item -LiteralPath $destination -Destination (Join-Path $backupRoot ('previous-' + $name)) }
}
foreach ($name in $controllerFiles) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $InstallRoot $name) -Force
}
Copy-Item -LiteralPath $stagedIcon -Destination (Join-Path $InstallRoot 'TradingServers-Prism.ico') -Force

$desktop = [Environment]::GetFolderPath('Desktop')
$linkPath = Join-Path $desktop 'Trading Servers.lnk'
$knownControllerRoots = @(
    $InstallRoot,
    (Join-Path $env:USERPROFILE 'TradingServers'),
    (Join-Path $env:LOCALAPPDATA 'OpenAlgo\ServerControl'),
    (Join-Path $env:LOCALAPPDATA 'Packages\OpenAI.Codex_2p2nqsd0c76g0\LocalCache\Local\OpenAlgo\ServerControl')
)
if (Test-Path -LiteralPath $linkPath) {
    $existing = $shell.CreateShortcut($linkPath)
    $oldControllerLink = $existing.TargetPath -eq $engine -and @($knownControllerRoots | Where-Object { $existing.Arguments -like ('*' + (Join-Path $_ 'BrokerServers.ps1') + '*') }).Count -gt 0
    $nativeControllerLink = [IO.Path]::GetDirectoryName($existing.TargetPath) -in $knownControllerRoots -and [IO.Path]::GetFileName($existing.TargetPath) -match '^TradingServers(?:-[A-F0-9]{12})?\.exe$'
    if (-not $oldControllerLink -and -not $nativeControllerLink) {
        throw 'A different Trading Servers shortcut already exists. It was preserved.'
    }
    Copy-Item -LiteralPath $linkPath -Destination (Join-Path $backupRoot 'previous-Trading Servers.lnk')
    Remove-Item -LiteralPath $linkPath
}
$link = $shell.CreateShortcut($linkPath)
$link.TargetPath = $launcherPath
$link.Arguments = '-PrimaryRoot "{0}" -FyersRoot "{1}" -StateRoot "{2}"' -f $PrimaryRoot, $FyersRoot, (Join-Path $InstallRoot 'state')
$link.WorkingDirectory = $InstallRoot
$link.IconLocation = $launcherPath + ',0'
$link.Description = 'Start, stop or restart Kotak and FYERS; open both in Chrome.'
$link.Save()

foreach ($path in $retired) { Remove-Item -LiteralPath $path }
$retired | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $backupRoot 'retired-shortcuts.json') -Encoding UTF8
# Retire only the old FYERS start/stop helper. Credential configuration is separate.
foreach ($relative in @('Start-FYERS.cmd', 'Stop-FYERS.cmd', 'local-setup\manage_fyers.ps1')) {
    $path = Join-Path $FyersRoot $relative
    if (Test-Path -LiteralPath $path) {
        Copy-Item -LiteralPath $path -Destination (Join-Path $backupRoot ([IO.Path]::GetFileName($path)))
        Remove-Item -LiteralPath $path
    }
}
Write-Output "Installed: $linkPath"
Write-Output "Controller: $InstallRoot"
Write-Output "Old launcher recovery files: $backupRoot"

# Notify Explorer without restarting it or disturbing any open app windows.
if (-not ('TradingDesktopRefresh' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class TradingDesktopRefresh {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern void SHChangeNotify(uint eventId, uint flags, string first, IntPtr second);
}
'@
}
foreach ($folder in $shortcutFolders) {
    if (-not $folder -or -not (Test-Path -LiteralPath $folder)) { continue }
    foreach ($oldName in @('OpenAlgo.lnk', 'Stop OpenAlgo.lnk', 'Restart OpenAlgo.lnk')) {
        $oldPath = Join-Path $folder $oldName
        if (-not (Test-Path -LiteralPath $oldPath)) { [TradingDesktopRefresh]::SHChangeNotify(4, 0x2005, $oldPath, [IntPtr]::Zero) }
    }
    [TradingDesktopRefresh]::SHChangeNotify(0x1000, 0x2005, $folder, [IntPtr]::Zero)
}
[TradingDesktopRefresh]::SHChangeNotify(0x08000000, 0, $null, [IntPtr]::Zero)
[TradingDesktopRefresh]::SHChangeNotify(2, 0x2005, $linkPath, [IntPtr]::Zero)
