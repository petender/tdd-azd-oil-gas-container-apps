#Requires -Version 7.0
<#
.SYNOPSIS
    Ensures the local Docker engine is available before azd container build steps.
.DESCRIPTION
    Directly invoked from azd root preup and service prebuild hooks on Windows,
    macOS, and Linux. Verifies the docker CLI is installed and the engine
    responds to `docker info`. If the engine is not responding the script tries
    a platform-appropriate, non-interactive startup and polls for readiness for
    up to two minutes.

    Windows: launches Docker Desktop from Program Files with Start-Process and
    without elevation.

    macOS: detects Docker Desktop under /Applications or $HOME/Applications and
    launches it with `open -a Docker` (or the detected app path).

    Linux: attempts user services first (`systemctl --user start docker-desktop`,
    then `systemctl --user start docker`), then a non-interactive system service
    start (`systemctl --no-ask-password start docker`). If the process runs as
    root and systemctl is unavailable, falls back to `service docker start`. The
    script never uses sudo, never elevates, never prompts, and never installs
    Docker. When automatic startup is not possible the script fails immediately
    with actionable guidance.
.EXAMPLE
    pwsh -File ./scripts/Ensure-Docker.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

function Test-DockerEngine {
    [CmdletBinding()]
    param()
    $null = & docker info --format '{{.ServerVersion}}' 2>&1
    return ($LASTEXITCODE -eq 0)
}

function Wait-DockerEngineReady {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$RuntimeLabel
    )
    $timeout = [TimeSpan]::FromSeconds(120)
    $pollInterval = [TimeSpan]::FromSeconds(3)
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($stopwatch.Elapsed -lt $timeout) {
        if (Test-DockerEngine) {
            $stopwatch.Stop()
            $seconds = [int]$stopwatch.Elapsed.TotalSeconds
            Write-Output "Docker engine ($RuntimeLabel) ready after $seconds second(s)."
            return $true
        }
        [System.Threading.Thread]::Sleep($pollInterval)
    }
    $stopwatch.Stop()
    return $false
}

$dockerCommand = Get-Command -Name 'docker' -CommandType Application -ErrorAction SilentlyContinue
if (-not $dockerCommand) {
    Write-Error @'
Docker CLI not found on PATH. Install Docker Desktop (Windows/macOS) or Docker Engine (Linux),
ensure `docker` is on PATH, then rerun `azd up`. This script does not install Docker.
'@
    exit 1
}

if (Test-DockerEngine) {
    Write-Output 'Docker engine is running.'
    exit 0
}

if ($IsWindows) {
    $runtimeLabel = 'Windows Docker Desktop'
    $desktopPath = Join-Path -Path $env:ProgramFiles -ChildPath 'Docker\Docker\Docker Desktop.exe'
    if (-not (Test-Path -LiteralPath $desktopPath)) {
        Write-Error @"
Docker engine is not responding and Docker Desktop was not found at:
    $desktopPath
Start Docker manually and rerun ``azd up``. This script does not install Docker Desktop or elevate.
"@
        exit 1
    }

    Write-Output "Docker engine not responding. Starting $runtimeLabel from '$desktopPath' (no elevation)..."
    try {
        Start-Process -FilePath $desktopPath -ErrorAction Stop | Out-Null
    }
    catch {
        Write-Error @"
Failed to launch Docker Desktop: $($_.Exception.Message)
Start Docker Desktop manually and rerun ``azd up``. This script never elevates.
"@
        exit 1
    }
}
elseif ($IsMacOS) {
    $runtimeLabel = 'macOS Docker Desktop'
    $candidatePaths = @(
        '/Applications/Docker.app',
        (Join-Path -Path $HOME -ChildPath 'Applications/Docker.app')
    )
    $appPath = $candidatePaths | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $appPath) {
        Write-Error @"
Docker engine is not responding and Docker Desktop was not found in either:
    /Applications/Docker.app
    $HOME/Applications/Docker.app
Start Docker manually and rerun ``azd up``. This script does not install Docker Desktop or elevate.
"@
        exit 1
    }

    $openCommand = Get-Command -Name 'open' -CommandType Application -ErrorAction SilentlyContinue
    if (-not $openCommand) {
        Write-Error @'
Docker engine is not responding and the macOS `open` command is unavailable.
Start Docker Desktop manually and rerun `azd up`. This script does not elevate.
'@
        exit 1
    }

    Write-Output "Docker engine not responding. Starting $runtimeLabel at '$appPath' via 'open -a Docker' (no elevation)..."
    & open -a Docker
    if ($LASTEXITCODE -ne 0) {
        Write-Output "'open -a Docker' returned exit code $LASTEXITCODE. Falling back to explicit app path..."
        & open $appPath
        if ($LASTEXITCODE -ne 0) {
            Write-Error @"
Failed to launch Docker Desktop with 'open' (exit code $LASTEXITCODE).
Start Docker Desktop manually and rerun ``azd up``. This script never elevates.
"@
            exit 1
        }
    }
}
elseif ($IsLinux) {
    $runtimeLabel = 'Linux Docker engine'
    $systemctl = Get-Command -Name 'systemctl' -CommandType Application -ErrorAction SilentlyContinue
    $service = Get-Command -Name 'service' -CommandType Application -ErrorAction SilentlyContinue
    $isRoot = ($env:USER -eq 'root') -or ($env:LOGNAME -eq 'root') -or ((id -u 2>$null) -eq '0')

    $started = $false
    $attempts = @()

    if ($systemctl) {
        Write-Output "Docker engine not responding. Attempting non-interactive Linux startup for $runtimeLabel (no sudo, no elevation)..."

        $attempts += 'systemctl --user start docker-desktop'
        & systemctl --user start docker-desktop 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Output "Started user service 'docker-desktop'."
            $started = $true
        }

        if (-not $started) {
            $attempts += 'systemctl --user start docker'
            & systemctl --user start docker 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Output "Started user service 'docker'."
                $started = $true
            }
        }

        if (-not $started) {
            $attempts += 'systemctl --no-ask-password start docker'
            & systemctl --no-ask-password start docker 2>$null
            if ($LASTEXITCODE -eq 0) {
                Write-Output "Started system service 'docker' (non-interactive)."
                $started = $true
            }
        }
    }

    if (-not $started -and $isRoot -and -not $systemctl -and $service) {
        $attempts += 'service docker start'
        & service docker start 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Output "Started 'docker' via 'service docker start' as root."
            $started = $true
        }
    }

    if (-not $started) {
        $attemptSummary = if ($attempts.Count -gt 0) { $attempts -join '; ' } else { '(no service manager detected)' }
        Write-Error @"
Docker engine is not responding on Linux and non-interactive startup failed.
Attempted: $attemptSummary
Start Docker manually (any of the following) and rerun ``azd up``:
    - Launch Docker Desktop for Linux from your desktop environment
    - Start rootless Docker: systemctl --user start docker
    - Start the system service manually: sudo systemctl start docker
This script never runs sudo or elevates.
"@
        exit 1
    }
}
else {
    Write-Error @"
Unsupported operating system for automatic Docker startup.
Detected platform: '$([System.Runtime.InteropServices.RuntimeInformation]::OSDescription)'.
Start Docker manually and rerun ``azd up``. This script never installs Docker or elevates.
"@
    exit 1
}

if (Wait-DockerEngineReady -RuntimeLabel $runtimeLabel) {
    exit 0
}

Write-Error @"
Docker engine ($runtimeLabel) did not become ready within 120 seconds.
Confirm the Docker runtime is running (Docker Desktop reports "running", or
`systemctl status docker` reports active), then rerun ``azd up``.
"@
exit 1
