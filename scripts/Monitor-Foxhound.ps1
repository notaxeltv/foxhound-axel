# Monitor a stock Foxhound / victory run: on-screen panel + frame-time lines in the log.
#
# Use with the official zip (Foxhound.exe + victory.exe) OR a repo build.
#
#   # Unpacked release (put this script beside victory.exe, or pass -VictoryDir):
#   .\scripts\Monitor-Foxhound.ps1 -GameDir 'D:\path\to\title' -VictoryDir 'D:\foxhound-windows-x64'
#
#   # Repo build (target\release\victory.exe):
#   .\scripts\Monitor-Foxhound.ps1 -GameDir 'D:\path\to\title'
#
#   # After a run, summarize an existing log:
#   .\scripts\Monitor-Foxhound.ps1 -SummarizeLog "$env:LOCALAPPDATA\victory\logs\foxhound-....log"
#
# Defaults aim at a 12 GB RTX card: Series S (1080 class), no 1440p. DLSS is left off unless
# VICTORY_STREAMLINE_DIR points at NVIDIA Streamline with sl.interposer.dll.
#
# Expectation (docs/status.md): RTX 3080 class often ~15 fps; stable 30 is hard; 60 from the
# layer alone is not realistic (Frame Generation needs RTX 40+).

param(
    [string]$GameDir = $env:VICTORY_GAME_DIR,
    [string]$VictoryDir = '',
    [ValidateSet('series-s', 'series-x')][string]$Console = 'series-s',
    [switch]$WithDlss,
    [ValidateSet('off', 'dlaa', 'quality', 'balanced', 'performance', 'ultraperformance')][string]$Dlss = 'off',
    [switch]$Panel,
    [switch]$MemoryMap,
    # Hashtable from an interactive PowerShell session, OR a string for -File:
    #   -More 'VICTORY_AMBIENT=0.5;VICTORY_AMBIENT_SPECULAR=0'
    $More = @{},
    [string]$SummarizeLog = ''
)

$ErrorActionPreference = 'Stop'
if (-not $PSBoundParameters.ContainsKey('Panel')) { $Panel = $true }
if (-not $PSBoundParameters.ContainsKey('MemoryMap')) { $MemoryMap = $true }

function ConvertTo-MoreTable($Value) {
    if ($null -eq $Value) { return @{} }
    if ($Value -is [hashtable]) { return $Value }
    if ($Value -is [System.Collections.IDictionary]) {
        $h = @{}
        foreach ($k in $Value.Keys) { $h["$k"] = "$($Value[$k])" }
        return $h
    }
    $h = @{}
    foreach ($part in ("$Value" -split '[;\r\n]+')) {
        $part = $part.Trim()
        if (-not $part) { continue }
        $eq = $part.IndexOf('=')
        if ($eq -lt 1) { throw "Bad -More entry (want NAME=value): $part" }
        $h[$part.Substring(0, $eq).Trim()] = $part.Substring($eq + 1).Trim()
    }
    return $h
}
$More = ConvertTo-MoreTable $More

function Summarize-VictoryLog([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { throw "No log: $Path" }
    Write-Host "=== $Path ==="
    Select-String -LiteralPath $Path -Pattern 'frame times:|console\s|display\s|VRAM|budget|no room|device removed|DEVICE_|host GPU' |
        ForEach-Object { $_.Line }
    $fts = @(Select-String -LiteralPath $Path -Pattern 'frame times:\s+(\d+) frames, median ([\d.]+) ms, p95 ([\d.]+), p99 ([\d.]+), longest ([\d.]+); (\d+) over 50 ms, (\d+) over 100 ms')
    if ($fts.Count -eq 0) {
        Write-Host '(no frame-times lines yet - play ~30s with the window focused)'
        return
    }
    $last = $fts[-1]
    $m = $last.Matches[0]
    $median = [double]$m.Groups[2].Value
    $fps = if ($median -gt 0) { [math]::Round(1000.0 / $median, 1) } else { 0 }
    Write-Host ""
    Write-Host ("Last sample: median {0} ms (~{1} fps), p95 {2}, p99 {3}, longest {4}; over50={5} over100={6} ({7} frames)" -f `
        $m.Groups[2].Value, $fps, $m.Groups[3].Value, $m.Groups[4].Value, $m.Groups[5].Value, `
        $m.Groups[6].Value, $m.Groups[7].Value, $m.Groups[1].Value)
    Write-Host "Samples with frame-times line: $($fts.Count)"
}

if ($SummarizeLog) {
    Summarize-VictoryLog $SummarizeLog
    return
}

if (-not $GameDir) {
    throw "Set -GameDir or VICTORY_GAME_DIR to your title folder (bring your own copy)."
}
if (-not (Test-Path -LiteralPath $GameDir)) { throw "No GameDir: $GameDir" }

$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $here
if (-not $VictoryDir) {
    if (Test-Path (Join-Path $repo 'target\release\victory.exe')) { $VictoryDir = Join-Path $repo 'target\release' }
    elseif (Test-Path (Join-Path (Get-Location) 'victory.exe')) { $VictoryDir = (Get-Location).Path }
    elseif (Test-Path (Join-Path $here '..\victory.exe')) { $VictoryDir = (Resolve-Path (Join-Path $here '..')).Path }
}
$victory = Join-Path $VictoryDir 'victory.exe'
if (-not (Test-Path -LiteralPath $victory)) {
    throw "No victory.exe in '$VictoryDir'. Unpack foxhound-windows-x64.zip and pass -VictoryDir, or build the repo."
}

# Clear leftover VICTORY_* except path knobs (same idea as play-foxhound.ps1).
$paths = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR', 'VICTORY_STREAMLINE_DIR'
Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin $paths } | ForEach-Object {
    Remove-Item "Env:$($_.Name)"
}

# Foxhound-proven set from scripts/play-foxhound.ps1 (Series S keeps LEVELS_ON_DEMAND=1).
# Prior thin monitor run on RTX 3080: submit thread ~80 ms/frame, relay land ~38 ms,
# card only ~85% busy - CPU/layer bound; WC_NO_BACK and friends cut that path.
$settings = @{
    VICTORY_THIN = '1'
    VICTORY_JOIN_PARTS = '8'
    VICTORY_RELAY = '2'
    VICTORY_RELAY_COPY = '1'
    VICTORY_WIDE_BACK = '1'
    VICTORY_CARD_REHASH_RUNS = '1'
    VICTORY_JOIN_COPIES = '1'
    VICTORY_CARD_STEPS = '2'
    VICTORY_CARD_AWAKE = '1'
    VICTORY_CARD_BUFFERS_MIN_KB = '64'
    VICTORY_INDIRECT_WINDOW = '1'
    VICTORY_INDIRECT_BATCH = '2'
    VICTORY_UPLOAD_AHEAD = '1'
    VICTORY_SHOW_AFTER = '1'
    VICTORY_MAP_THREADS = '1'
    VICTORY_WC_NO_BACK = '1'
    VICTORY_WC_NO_BACK_MIN_KB = '1024'
    VICTORY_SOFT_VIEWS = 'copies'
    VICTORY_TEXTURE_POOL = '1'
    VICTORY_RIPE_BLOCKS = '0'
    VICTORY_TEXTURE_NO_WAIT = '1'
    VICTORY_TEXTURE_CATCHUP = '0'
    VICTORY_TEXTURE_STAGE_MS = '24'
    VICTORY_LEVELS_ON_DEMAND = '1'
    VICTORY_PRELUDE_UPLOADS = '1'
    VICTORY_SHOW_NEW_LATER = '1'
    VICTORY_POOL_SMALL = '0'
    VICTORY_TABLED_REREAD = '1'
    VICTORY_QUEUE_HOST_TEXTURES = '0'
    VICTORY_TEXSPK_PASS_MS = '8'
    VICTORY_PASSES_HOT = '1'
    VICTORY_SUBMIT_SPLIT = '1'
    VICTORY_ASK_FIRST = '1'
    VICTORY_OFF_LINE = '1'
    VICTORY_FAULT_UNLOCKED = '1'
    VICTORY_STORE_BESIDE = '1'
    VICTORY_GUARD_HOT = '50'
    VICTORY_HEAP_SYNC_FIRST = '1'
    VICTORY_SYNC_IN_PLACE = '1'
    VICTORY_SPANS_QUICK = '1'
    VICTORY_SYNC_FINE = '1'
    VICTORY_HEAP_SYNC_AT_SUBMIT = '1'
    VICTORY_HELPER_PRIORITY = '1'
    VICTORY_AMBIENT = '0.8'
    VICTORY_AMBIENT_AIR = '1.5'
    VICTORY_AMBIENT_SPECULAR = '1'
    VICTORY_EARLY_DEPTH = '1'
    VICTORY_PIPELINE_BOOK = '1'
    VICTORY_KEEP_SHOWN = '2'
    VICTORY_QUEUE_SNAPSHOT = '1'
    VICTORY_PRESSURE_RELATIVE = '1'
}
if ($Panel) { $settings.VICTORY_PANEL = '1' }
if ($MemoryMap) { $settings.VICTORY_MEMORY_MAP = '1' }

if ($Console -eq 'series-x') {
    # Heavier; only if you explicitly ask. Prefer Series S on 12 GB while hunting FPS.
    $settings.VICTORY_NATIVE_1440P = '1'
    $settings.VICTORY_LEVELS_ON_DEMAND = '0'
}

$wantDlss = $WithDlss -or ($Dlss -ne 'off')
if ($wantDlss) {
    $sl = if ($env:VICTORY_STREAMLINE_DIR) { $env:VICTORY_STREAMLINE_DIR } else { 'C:\dev\sdk\streamline-sdk-v2.14.16\bin\x64' }
    $mode = if ($Dlss -eq 'off') { 'balanced' } else { $Dlss }
    if (Test-Path (Join-Path $sl 'sl.interposer.dll')) {
        $settings.VICTORY_DLSS = '1'
        $settings.VICTORY_DLSS_MODE = $mode
        $settings.VICTORY_STREAMLINE_DIR = $sl
    } else {
        Write-Host "No Streamline in $sl - continuing without DLSS."
    }
}

foreach ($k in $More.Keys) { $settings[$k] = $More[$k] }
$env:VICTORY_GAME_DIR = $GameDir
foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }
if (-not $env:VICTORY_LOG -and -not $env:RUST_LOG) { $env:VICTORY_LOG = 'info' }

$logs = Join-Path $env:LOCALAPPDATA 'victory\logs'
New-Item -ItemType Directory -Force $logs | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$log = Join-Path $logs ("monitor-{0}-{1}.log" -f $Console, $stamp)
$writer = [IO.StreamWriter]::new($log, $false, [Text.UTF8Encoding]::new($false))
$writer.AutoFlush = $true
$header = "# Monitor-Foxhound console=$Console victory=$victory switches: " + (
    ($settings.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' '
)
$writer.WriteLine($header)
Write-Host $header
Write-Host "Log: $log"
Write-Host "On screen: Statistics panel (F3 toggles). Watch 'frame times:' lines every ~1s."
Write-Host "After quit: .\scripts\Monitor-Foxhound.ps1 -SummarizeLog `"$log`""

# victory.exe logs on stderr; with $ErrorActionPreference=Stop, 2>&1 turns those
# into terminating ErrorRecords. Capture as text without stopping the run.
Push-Location $VictoryDir
$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $victory run $GameDir --console $Console --execute 2>&1 | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) {
            $line = $_.Exception.Message
            if (-not $line) { $line = "$_" }
        } else {
            $line = "$_"
        }
        $writer.WriteLine($line)
        if ($line -match 'frame times:|device removed|host GPU failure|no room for more|display\s|console\s|build\s|mapped at') {
            Write-Host $line
        }
    }
} finally {
    $ErrorActionPreference = $prevEap
    Pop-Location
    $writer.Dispose()
}

Write-Host ""
Summarize-VictoryLog $log
