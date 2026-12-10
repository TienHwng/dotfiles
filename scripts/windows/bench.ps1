[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Invoke-Bench reads the script parameters.')]
[CmdletBinding()]
param(
    [ValidateRange(1, 20)]
    [int]$Runs = 3,
    [switch]$DryRun
)

# dots bench: how long the terminal chain takes to start on this machine, so a change that
# makes it slower shows up. Each item runs -Runs times and the median counts. Results are kept in
# %LOCALAPPDATA%\dots\bench.tsv and each run is compared with the previous one.
#   pwsh       PowerShell 7 with no profile: the floor nothing in this repository can lower
#   profile    PowerShell 7 with the shared profile, fastfetch included, as a window outside psmux
#   fastfetch  fastfetch on its own
#   nvim       Neovim (LazyVim) started headless and quit
#   psmux      a new psmux server and session up to a settled screen: what a new WezTerm window
#              waits for. It runs on its own server (-L dots-bench), never on yours.
# It only measures: -DryRun lists what it would run and writes nothing.

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\Common.ps1')

$script:BenchSocket = 'dots-bench'

function Get-Median([double[]]$Values) {
    $sorted = @($Values | Sort-Object)
    if ($sorted.Count -eq 0) {
        return $null
    }
    $middle = [Math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) {
        return [double]$sorted[$middle]
    }
    return ([double]$sorted[$middle - 1] + [double]$sorted[$middle]) / 2
}

function Get-BenchHistoryPath {
    $base = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $HOME '.local\state' }
    return Join-Path $base 'dots\bench.tsv'
}

# The last value recorded for each item, by name
function Read-BenchHistory([string]$Path) {
    $last = @{}
    if (-not (Test-Path -LiteralPath $Path)) {
        return $last
    }
    foreach ($line in @(Get-Content -LiteralPath $Path)) {
        $fields = $line -split "`t"
        if ($fields.Count -eq 3 -and $fields[2] -match '^\d+$') {
            $last[$fields[1]] = [int]$fields[2]
        }
    }
    return $last
}

function Write-BenchHistory([string]$Path, [Collections.IDictionary]$Results) {
    $folder = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $folder)) {
        $null = New-Item -ItemType Directory -Force -Path $folder
    }
    $stamp = (Get-Date).ToString('yyyy-MM-ddTHH:mm')
    $lines = foreach ($name in $Results.Keys) {
        "$stamp`t$name`t$([int]$Results[$name])"
    }
    Add-Content -LiteralPath $Path -Value $lines
}

# "+120 ms" / "-300 ms" / "" against the previous run; within 10% or 30 ms counts as the same
function Format-BenchChange([double]$Now, $Before) {
    if ($null -eq $Before) {
        return ''
    }
    $delta = [int]($Now - $Before)
    if ([Math]::Abs($delta) -lt [Math]::Max(30, 0.1 * $Before)) {
        return 'same'
    }
    if ($delta -gt 0) {
        return "+$delta ms"
    }
    return "$delta ms"
}

# Milliseconds a native command takes, its output thrown away
function Measure-NativeCommand([string]$FilePath, [string[]]$ArgumentList) {
    # Windows PowerShell 5.1 turns native stderr into an error under 'Stop'
    $ErrorActionPreference = 'Continue'
    $watch = [Diagnostics.Stopwatch]::StartNew()
    & $FilePath @ArgumentList *> $null
    $watch.Stop()
    return $watch.Elapsed.TotalMilliseconds
}

# Sets environment variables (a $null value removes one); returns their previous values
function Set-BenchEnvironment([hashtable]$Values) {
    $saved = @{}
    foreach ($name in @($Values.Keys)) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        # Not [Environment]::SetEnvironmentVariable: PowerShell hands it $null as an empty
        # string, which pwsh 7 keeps as a set, empty variable
        if ($null -eq $Values[$name]) {
            Remove-Item -Path "Env:\$name" -ErrorAction SilentlyContinue
        } else {
            Set-Item -Path "Env:\$name" -Value $Values[$name]
        }
    }
    return $saved
}

# A pwsh started the way a window outside psmux starts it: the profile must not open psmux, and
# must run fastfetch as it would outside psmux
function Measure-ProfileStart {
    $saved = Set-BenchEnvironment @{ TMUX = $null; DOTS_FASTFETCH = $null; DOTS_NO_TMUX = '1' }
    try {
        return Measure-NativeCommand 'pwsh' @('-NoLogo', '-NoExit', '-Command', 'exit')
    } finally {
        $null = Set-BenchEnvironment $saved
    }
}

# A cold psmux server and session up to the moment its screen stops changing for half a
# second (fastfetch drawn, prompt up). Returns $null when it never settles within 30 s.
function Measure-PsmuxStart {
    $ErrorActionPreference = 'Continue'
    # psmux takes SHELL for the pane's shell (Git Bash sets it to bash), and TMUX would make the
    # bench session look nested when dots bench itself runs inside psmux
    $saved = Set-BenchEnvironment @{ SHELL = $null; TMUX = $null; TMUX_PANE = $null }
    $settledAt = $null
    try {
        & psmux -L $script:BenchSocket kill-server *> $null
        $watch = [Diagnostics.Stopwatch]::StartNew()
        & psmux -L $script:BenchSocket new-session -d -s bench -x 160 -y 45 -e DOTS_FASTFETCH=1 *> $null
        $previous = ''
        $sameSince = $null
        while ($watch.ElapsedMilliseconds -lt 30000) {
            $screen = (@(& psmux -L $script:BenchSocket capture-pane -p -t bench 2>$null) -join "`n").Trim()
            if ($screen -and $screen -eq $previous) {
                if ($null -eq $sameSince) {
                    $sameSince = $watch.ElapsedMilliseconds
                } elseif ($watch.ElapsedMilliseconds - $sameSince -ge 500) {
                    $settledAt = $sameSince
                    break
                }
            } else {
                $sameSince = $null
            }
            $previous = $screen
            Start-Sleep -Milliseconds 50
        }
    } finally {
        & psmux -L $script:BenchSocket kill-server *> $null
        $null = Set-BenchEnvironment $saved
    }
    return $settledAt
}

function Get-BenchItem {
    return @(
        [pscustomobject]@{ Name = 'pwsh'; Label = 'PowerShell, no profile'; Command = 'pwsh'
            Run = { Measure-NativeCommand 'pwsh' @('-NoLogo', '-NoProfile', '-Command', 'exit') } }
        [pscustomobject]@{ Name = 'profile'; Label = 'PowerShell with the profile'; Command = 'pwsh'
            Run = { Measure-ProfileStart } }
        [pscustomobject]@{ Name = 'fastfetch'; Label = 'fastfetch'; Command = 'fastfetch'
            Run = { Measure-NativeCommand 'fastfetch' @() } }
        [pscustomobject]@{ Name = 'nvim'; Label = 'Neovim, headless'; Command = 'nvim'
            Run = { Measure-NativeCommand 'nvim' @('--headless', '+qa') } }
        [pscustomobject]@{ Name = 'psmux'; Label = 'New psmux window to prompt'; Command = 'psmux'
            Run = { Measure-PsmuxStart } }
    )
}

function Invoke-Bench {
    $items = Get-BenchItem
    if ($DryRun) {
        Write-Step "dots bench would run each of these $Runs time(s) and keep the median"
        foreach ($item in $items) {
            $state = if (Test-Command $item.Command) { '' } else { ' (not installed, skipped)' }
            Write-Host ("  {0,-10} {1}{2}" -f $item.Name, $item.Label, $state)
        }
        Write-Host "  Results would be added to $(Get-BenchHistoryPath)"
        return
    }

    $historyPath = Get-BenchHistoryPath
    $previous = Read-BenchHistory $historyPath
    $results = [ordered]@{}
    Write-Step "Measuring the terminal chain, $Runs run(s) each (the machine should be idle)"
    foreach ($item in $items) {
        if (-not (Test-Command $item.Command)) {
            Write-ToolWarning "$($item.Label): $($item.Command) is not installed, skipped"
            continue
        }
        Write-Host "  $($item.Label)..." -NoNewline
        $samples = @()
        for ($i = 0; $i -lt $Runs; $i++) {
            $value = & $item.Run
            if ($null -ne $value) {
                $samples += [double]$value
            }
        }
        $median = Get-Median $samples
        if ($null -eq $median) {
            Write-Host ' did not settle within 30 s'
            continue
        }
        $results[$item.Name] = $median
        Write-Host (" {0} ms" -f [int]$median)
    }

    if ($results.Count -eq 0) {
        Write-ToolWarning 'Nothing was measured'
        return
    }

    Write-Host ''
    Write-Host ('{0,-30} {1,10} {2,10} {3,10}' -f 'What', 'Now', 'Last run', 'Change')
    foreach ($item in $items) {
        if (-not $results.Contains($item.Name)) {
            continue
        }
        $now = $results[$item.Name]
        $before = if ($previous.ContainsKey($item.Name)) { $previous[$item.Name] } else { $null }
        $change = Format-BenchChange $now $before
        $beforeText = if ($null -ne $before) { "$before ms" } else { '-' }
        $color = if ($change -like '+*') { 'Yellow' } elseif ($change -like '-*') { 'Green' } else { 'Gray' }
        Write-Host ('{0,-30} {1,10} {2,10} ' -f $item.Label, "$([int]$now) ms", $beforeText) -NoNewline
        Write-Host ('{0,10}' -f $change) -ForegroundColor $color
    }

    Write-BenchHistory $historyPath $results
    Write-Host ''
    Write-Host "Saved to $historyPath. Close other heavy programs for steadier numbers."
}

# Dot-sourcing (Pester) loads the functions without running
if ($MyInvocation.InvocationName -ne '.') {
    Invoke-Bench
    exit 0
}
