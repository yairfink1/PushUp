# run_sim_playback_beta.ps1
# Full automated closed-loop simulation & parity test runner for Push-Up BETA on Garmin Connect IQ Simulator
#
# Usage:
#   .\run_sim_playback_beta.ps1
#   .\run_sim_playback_beta.ps1 -FitFile -1
#   .\run_sim_playback_beta.ps1 -FitFile 1
#   .\run_sim_playback_beta.ps1 -FitFile "data\2026-10-18-15-08-27_pushup_15reps_24769590980.fit"

param(
    [string]$FitFile = "-1",
    [int]$ExtraWaitSeconds = 4,
    [switch]$CaptureScreenshots = $true
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$PROJECT = $PSScriptRoot
$VENV_PYTHON = "C:\Users\TLP-001\Documents\.venv\Scripts\python.exe"
$PYTHON = if (Test-Path $VENV_PYTHON) { $VENV_PYTHON } else { "python" }

# Support integer index (e.g. -1 for latest, 1 for first, 2 for second) or direct file path
if ($FitFile -match "^-?\d+$") {
    $idx = [int]$FitFile
    $dataFiles = @(Get-ChildItem -Path (Join-Path $PROJECT "data\*.fit") | Sort-Object Name)
    if ($dataFiles.Count -eq 0) {
        throw "No FIT files found in data/ directory."
    }
    if ($idx -eq 0) {
        throw "Index cannot be 0. Use 1 for first file or -1 for last file."
    }
    $targetIdx = if ($idx -lt 0) { $dataFiles.Count + $idx } else { $idx - 1 }
    if ($targetIdx -lt 0 -or $targetIdx -ge $dataFiles.Count) {
        throw "Index $FitFile out of range (found $($dataFiles.Count) files in data/, valid range is 1..$($dataFiles.Count) or -$($dataFiles.Count)..-1)."
    }
    $fullFit = $dataFiles[$targetIdx].FullName
    $FitFile = "data\$($dataFiles[$targetIdx].Name)"
} else {
    $fullFit = [IO.Path]::GetFullPath((Join-Path $PROJECT $FitFile))
}

if (-not (Test-Path $fullFit)) {
    throw "Target FIT file not found: $fullFit"
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  GARMIN CONNECT IQ SIMULATOR - PUSH-UP BETA PARITY TEST" -ForegroundColor Cyan
Write-Host "  Target File: $FitFile" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

$runStartTime = Get-Date

# -------------------------------------------------------------------------
# Step 1: Ensure Simulator is Running
# -------------------------------------------------------------------------
$simProc = Get-Process -Name simulator -ErrorAction SilentlyContinue
if (-not $simProc) {
    Write-Host "[1/6] Launching Connect IQ Simulator..." -ForegroundColor Yellow
    & "$PROJECT\scratch\launch_sim.ps1"
    Start-Sleep -Seconds 4
    $simProc = Get-Process -Name simulator -ErrorAction SilentlyContinue
}

if (-not $simProc) {
    Write-Host "Task launch yielded no process. Attempting direct fallback launch..." -ForegroundColor Yellow
    $SDK_BIN = "$env:APPDATA\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.2.0-2026-06-09-92a1605b2\bin"
    $simExe = Join-Path $SDK_BIN "simulator.exe"
    Start-Process -FilePath $simExe -WorkingDirectory $SDK_BIN
    Start-Sleep -Seconds 4
    $simProc = Get-Process -Name simulator -ErrorAction SilentlyContinue
}

if (-not $simProc) {
    throw "Connect IQ Simulator could not be launched. Please verify SDK installation."
}
Write-Host "[1/6] Simulator is running (PID: $($simProc.Id))." -ForegroundColor Green

# -------------------------------------------------------------------------
# Step 2: Build and push fresh PushUp-Beta binary to simulator
# -------------------------------------------------------------------------
Write-Host "`n[2/6] Building and pushing PushUp-Beta.prg to simulator..." -ForegroundColor Yellow
$SDK_BIN = "$env:APPDATA\Garmin\ConnectIQ\Sdks\connectiq-sdk-win-9.2.0-2026-06-09-92a1605b2\bin"
New-Item -ItemType Directory -Force -Path (Join-Path $PROJECT "bin") | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $PROJECT "scratch") | Out-Null

& "$SDK_BIN\monkeyc.bat" -d fr165m -f (Join-Path $PROJECT "monkey-beta.jungle") -o (Join-Path $PROJECT "bin\PushUp-Beta.prg") -y (Join-Path $PROJECT "developer_key")
if ($LASTEXITCODE -ne 0) {
    throw "monkeyc failed with exit code $LASTEXITCODE"
}

$monkeydoLog = Join-Path $PROJECT "scratch\monkeydo_beta.log"
$monkeydoErr = Join-Path $PROJECT "scratch\monkeydo_beta.err.log"
Remove-Item $monkeydoLog -ErrorAction SilentlyContinue
Remove-Item $monkeydoErr -ErrorAction SilentlyContinue

$monkeydoProc = Start-Process "$SDK_BIN\monkeydo.bat" `
    -ArgumentList "bin/PushUp-Beta.prg", "fr165m" `
    -WorkingDirectory $PROJECT `
    -WindowStyle Hidden `
    -RedirectStandardOutput $monkeydoLog `
    -RedirectStandardError $monkeydoErr `
    -PassThru
Start-Sleep -Seconds 4
Write-Host "PushUp-Beta pushed and initialized at Glance view." -ForegroundColor Green

# -------------------------------------------------------------------------
# Step 3: Run Interactive Automation via Scheduled Task Bridge
# -------------------------------------------------------------------------
Write-Host "`n[3/6] Automating dialog, file loading, and watch recording..." -ForegroundColor Yellow

$durationS = [int](& $PYTHON -c "import sys; sys.path.insert(0, r'$PROJECT'); import detect_pushups; df = detect_pushups.extract_high_freq_accel(r'$fullFit'); print(int(len(df)/100))")
$totalWait = $durationS + $ExtraWaitSeconds
Write-Host "Workout duration: $durationS seconds (Playback wait: $totalWait seconds)" -ForegroundColor Cyan

$workerScript = Join-Path $PROJECT "sim_playback_worker.ps1"
$doneFile = Join-Path $PROJECT "scratch\playback_done.txt"
Remove-Item $doneFile -ErrorAction SilentlyContinue

$wrapperScript = Join-Path $PROJECT "scratch\run_playback_wrapper.ps1"
$workerLog = Join-Path $PROJECT "scratch\worker_output.log"
Remove-Item $workerLog -ErrorAction SilentlyContinue

$captureArg = if ($CaptureScreenshots) { " -CaptureScreenshots" } else { " -CaptureScreenshots:`$false" }
$wrapperCode = "& `"$workerScript`" -FitFile `"$fullFit`" -DurationSeconds $durationS -ExtraWaitSeconds $ExtraWaitSeconds$captureArg *>&1 | Out-File `"$workerLog`" -Encoding utf8"
[IO.File]::WriteAllText($wrapperScript, $wrapperCode, [Text.Encoding]::UTF8)

$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-ExecutionPolicy Bypass -WindowStyle Hidden -File `"$wrapperScript`""
$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName "CIQ_RunPlayback_PushUp_Beta" -Action $action -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName "CIQ_RunPlayback_PushUp_Beta"

Write-Host "Playback in progress (~$($totalWait + 12)s total)..." -ForegroundColor Yellow
$maxWait = $totalWait + 40
for ($i = 0; $i -lt $maxWait; $i++) {
    Start-Sleep -Seconds 1
    if (Test-Path $doneFile) { break }
}
Unregister-ScheduledTask -TaskName "CIQ_RunPlayback_PushUp_Beta" -Confirm:$false -ErrorAction SilentlyContinue

if (Test-Path $workerLog) {
    Get-Content $workerLog | ForEach-Object { Write-Host "  [Worker] $_" -ForegroundColor DarkGray }
}

if (-not (Test-Path $doneFile)) {
    throw "Worker did not complete within expected timeout ($maxWait seconds)."
}
Write-Host "Simulation playback completed successfully!" -ForegroundColor Green

# -------------------------------------------------------------------------
# Step 4: Parse Simulator Output Activity FIT (or console log if Watch-only)
# -------------------------------------------------------------------------
Write-Host "`n[4/6] Parsing Simulator Output..." -ForegroundColor Yellow
$activitiesDir = "$env:LOCALAPPDATA\Temp\com.garmin.connectiq\GARMIN\Activities"
$latestActivity = Get-ChildItem -Path "$activitiesDir\*.fit" -ErrorAction SilentlyContinue |
    Where-Object { $_.LastWriteTime -ge $runStartTime } |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

$simReps = $null
if ($latestActivity) {
    Write-Host "Latest generated FIT: $($latestActivity.FullName) ($($latestActivity.LastWriteTime))" -ForegroundColor Cyan
    $simData = & $PYTHON (Join-Path $PROJECT "read_fit_reps.py") $latestActivity.FullName
    $simData | ForEach-Object { Write-Host $_ }
    $repLine = $simData | Where-Object { $_ -like "Total Reps:*" }
    if ($repLine) {
        $simReps = [int]($repLine -replace "Total Reps:\s*", "")
    }
}

if ($null -eq $simReps -and (Test-Path $monkeydoLog)) {
    $logLines = Get-Content $monkeydoLog -ErrorAction SilentlyContinue
    $confirmedLines = @($logLines | Where-Object { $_ -match "PushUpEditDelegate: confirmed reps=(\d+)" })
    if ($confirmedLines.Count -gt 0) {
        $lastConfirmed = $confirmedLines[-1]
        if ($lastConfirmed -match "PushUpEditDelegate: confirmed reps=(\d+)") {
            $simReps = [int]$Matches[1]
            Write-Host "Simulator console log confirmed reps: $simReps (watch-only / Save to Connect off)" -ForegroundColor Cyan
        }
    }
}

if ($null -eq $simReps) {
    Write-Warning "Could not extract simulated reps from FIT activity or simulator log."
}

# -------------------------------------------------------------------------
# Step 5: Run Offline Python Analysis on Input File (headless, no plot window)
# -------------------------------------------------------------------------
Write-Host "`n[5/6] Running Offline Python Detector on Input File..." -ForegroundColor Yellow
$offlinePy = @"
import os, sys
sys.path.insert(0, r'$PROJECT')
import detect_pushups as dp
fit_path = r'$fullFit'
df = dp.extract_high_freq_accel(fit_path)
true_reps = dp.extract_true_reps(fit_path)
confirmed, rep_peaks, cancelled, narrow, mount_idx, dismount_idx, settle_idx, _, _, _, _ = dp.simulate_pushup_detector(df)
dp.print_summary(
    fit_path=fit_path,
    df=df,
    confirmed=confirmed,
    rep_peaks=rep_peaks,
    cancelled=cancelled,
    narrow=narrow,
    mount_idx=mount_idx,
    dismount_idx=dismount_idx,
    settle_idx=settle_idx,
    true_reps=true_reps,
)
"@
$offlineData = & $PYTHON -c $offlinePy
$offlineData | ForEach-Object { Write-Host $_ }
$offlineRepLine = $offlineData | Where-Object { $_ -like "Detected : *" }
$offlineReps = $null
if ($offlineRepLine) {
    $m = [regex]::Match($offlineRepLine, 'Detected\s*:\s*(\d+)')
    if ($m.Success) {
        $offlineReps = [int]$m.Groups[1].Value
    }
}

# -------------------------------------------------------------------------
# Step 6: Parity Verification & Comparison
# -------------------------------------------------------------------------
Write-Host "`n[6/6] Parity Verification Summary (PushUp-Beta):" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "Input FIT File           : $FitFile"
Write-Host "Simulator Detected Reps  : $simReps"
Write-Host "Offline Python Reps      : $offlineReps"
Write-Host "Mid-Workout Screenshot   : $PROJECT\mid_workout_reps.png"
Write-Host "Final Screenshot         : $PROJECT\final_set_complete.png"

if ($null -ne $simReps -and $null -ne $offlineReps -and $simReps -eq $offlineReps) {
    Write-Host "`n>>> RESULT: 100% PARITY CONFIRMED! (Simulator == Offline == $simReps reps) <<<" -ForegroundColor Green
} else {
    Write-Warning "Parity discrepancy detected! Sim: $simReps, Offline: $offlineReps"
}
Write-Host "============================================================" -ForegroundColor Cyan
