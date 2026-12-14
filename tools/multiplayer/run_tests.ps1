param(
    [string]$Godot = 'D:/Game Development/Godot_v4.7.2-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$logPath = Join-Path $projectPath 'captures/lan'
New-Item -ItemType Directory -Force -Path $logPath | Out-Null
function Invoke-LanProcesses([string]$Script, [string[]]$Roles, [int]$Port, [int]$TimeoutSeconds) {
    $processes = @()
    try {
        foreach ($role in $Roles) {
            $label = "${Script}_${role}"
            $arguments = @('--headless', '--disable-crash-handler', '--path', "`"$projectPath`"", '-s', "tools/multiplayer/$Script.gd", '--', "role=$role", "port=$Port")
            $child = Start-Process -FilePath $Godot -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logPath "$label.log") -RedirectStandardError (Join-Path $logPath "$label.err")
            $null = $child.Handle
            $processes += $child
        }
        $deadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
        while (@($processes | Where-Object { -not $_.HasExited }).Count -gt 0) {
            if ([DateTime]::UtcNow -gt $deadline) { throw "$Script timed out after $TimeoutSeconds seconds" }
            Start-Sleep -Milliseconds 200
        }
        foreach ($process in $processes) {
            $process.WaitForExit()
            if ($process.ExitCode -ne 0) { throw "$Script process $($process.Id) failed: $($process.ExitCode). See $logPath" }
        }
        foreach ($role in $Roles) {
            $label = "${Script}_${role}"
            $errors = Get-Content -LiteralPath (Join-Path $logPath "$label.err") -Raw
            $output = Get-Content -LiteralPath (Join-Path $logPath "$label.log") -Raw
            $unexpected = @(("$errors`n$output" -split '\r?\n') | Where-Object {
                $_ -match '(?i)ERROR:|LAN FAIL\b|\bleak(?:ed|s)?\b|resources still in use' -and
                -not ($label -eq 'failures_host' -and $_ -eq "ERROR: Couldn't create an ENet host.")
            })
            if ($unexpected.Count -gt 0 -or $output -notmatch 'COMPLETE') { throw "$label did not complete cleanly. See $logPath. Unexpected diagnostics: $($unexpected -join ' | ')" }
            Write-Output "$label passed"
        }
    } finally {
        foreach ($process in $processes) {
            if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
        }
    }
}
Invoke-LanProcesses 'integration' @('host', 'client') 17000 120
Invoke-LanProcesses 'failures' @('host', 'client', 'extra') 17001 30
Invoke-LanProcesses 'failures' @('timeout') 17002 20
