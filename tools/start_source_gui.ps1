[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$venvPythonwPath = Join-Path $projectRoot ".venv\Scripts\pythonw.exe"
$venvConfigPath = Join-Path $projectRoot ".venv\pyvenv.cfg"
$mainPath = Join-Path $projectRoot "main.py"
$dataRoot = $projectRoot
$logDirectory = Join-Path $dataRoot "logs"
$launcherLog = Join-Path $logDirectory "source_launcher.log"

try {
    if (-not (Test-Path -LiteralPath $venvPythonwPath -PathType Leaf)) {
        throw "Python runtime not found: $venvPythonwPath. Run 'uv sync --group build --group dev' first."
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

    New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
    $env:NTE_DATA_ROOT = $dataRoot
    $env:__PYVENV_LAUNCHER__ = $venvPythonwPath

    Start-Process `
        -FilePath $basePythonwPath `
        -ArgumentList @($mainPath, "--gui") `
        -WorkingDirectory $projectRoot `
        -WindowStyle Hidden `
        -Verb RunAs
} catch {
    New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    Add-Content -LiteralPath $launcherLog -Encoding utf8 -Value "[$timestamp] $($_.Exception.Message)"

    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show(
        "NTE Drive Calc source launcher failed.`n`n$($_.Exception.Message)`n`nLog: $launcherLog",
        "NTE Drive Calc",
        [System.Windows.MessageBoxButton]::OK,
        [System.Windows.MessageBoxImage]::Error
    ) | Out-Null
    exit 1
}
