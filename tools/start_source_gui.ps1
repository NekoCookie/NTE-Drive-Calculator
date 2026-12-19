[CmdletBinding()]
param([switch]$Elevated)

$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$venvPythonwPath = Join-Path $projectRoot ".venv\Scripts\pythonw.exe"
$venvConfigPath = Join-Path $projectRoot ".venv\pyvenv.cfg"
$mainPath = Join-Path $projectRoot "main.py"
$logDirectory = Join-Path $projectRoot "logs"
$launcherLog = Join-Path $logDirectory "source_launcher.log"

try {
    if (-not (Test-Path -LiteralPath $venvPythonwPath -PathType Leaf)) {
        throw "Python runtime not found: $venvPythonwPath. Run 'uv sync --locked' first."
    }
    if (-not (Test-Path -LiteralPath $venvConfigPath -PathType Leaf)) {
        throw "Virtual environment configuration not found: $venvConfigPath"
    }
    if (-not (Test-Path -LiteralPath $mainPath -PathType Leaf)) {
        throw "GUI entry point not found: $mainPath"
    }

    $pythonHome = $null
    foreach ($line in Get-Content -LiteralPath $venvConfigPath) {
        if ($line -match "^home\s*=\s*(.+)$") {
            $pythonHome = $Matches[1].Trim()
            break
        }
    }
    if (-not $pythonHome) {
        throw "Python home is missing from: $venvConfigPath"
    }
    $basePythonwPath = Join-Path $pythonHome "pythonw.exe"
    if (-not (Test-Path -LiteralPath $basePythonwPath -PathType Leaf)) {
        throw "Windowed Python runtime not found: $basePythonwPath"
    }

    # 先完成提权，再为子进程指定虚拟环境，避免 UAC 重启丢失解释器设置。
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        if ($Elevated) { throw "Administrator privileges are required." }
        $arguments = @(
            '-NoProfile', '-File', ('"{0}"' -f $PSCommandPath),
            '-Elevated'
        )
        Start-Process -FilePath (Join-Path $PSHOME 'pwsh.exe') -ArgumentList $arguments -WorkingDirectory $projectRoot -WindowStyle Hidden -Verb RunAs
        return
    }

    $start = [System.Diagnostics.ProcessStartInfo]::new($basePythonwPath)
    $start.WorkingDirectory = $projectRoot
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.Environment['__PYVENV_LAUNCHER__'] = $venvPythonwPath
    $start.ArgumentList.Add($mainPath)
    $start.ArgumentList.Add('--gui')
    [System.Diagnostics.Process]::Start($start).Dispose()
} catch {
    $failure = $_.Exception.Message
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    try {
        New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
        Add-Content -LiteralPath $launcherLog -Encoding utf8 -Value "[$timestamp] $failure"
    } catch {
        $launcherLog = "Unavailable"
    }

    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show(
        "NTE Drive Calc source launcher failed.`n`n$failure`n`nLog: $launcherLog",
        "NTE Drive Calc",
        [System.Windows.MessageBoxButton]::OK,
        [System.Windows.MessageBoxImage]::Error
    ) | Out-Null
    exit 1
}
