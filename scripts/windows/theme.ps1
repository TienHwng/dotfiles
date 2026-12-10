[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Flavor = '',
    [switch]$DryRun,
    [switch]$NonInteractive
)

# dots theme: one Catppuccin flavor for every terminal app on every machine. The choice is the
# `flavor:` line of home/.chezmoidata/theme.yaml; the palettes are in catppuccin.yaml. Changing it
# renders the files that carry colours (psmux's tmux theme.conf, the PowerShell profile, Windows
# Terminal's settings, the one-word ~/.config/dots/theme that WezTerm and Neovim read), reloads a
# running psmux, then commits theme.yaml to main and pushes it, so the other machine follows at
# its next dots sync.

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\Common.ps1')

# The request, read by the functions below (tests set these)
$script:ThemeRequest = $Flavor
$script:ThemeDryRun = [bool]$DryRun
$script:ThemeNonInteractive = [bool]$NonInteractive
$script:Flavors = @('latte', 'frappe', 'macchiato', 'mocha')
$script:Branch = 'main'
$script:RepoRoot = Get-RepoRoot
$script:ThemeYaml = Join-Path $script:RepoRoot 'home\.chezmoidata\theme.yaml'

function Get-ThemeFlavor {
    foreach ($line in @(Get-Content -LiteralPath $script:ThemeYaml)) {
        if ($line -match '^\s*flavor:\s*([a-z]+)') {
            return $Matches[1]
        }
    }
    return 'mocha'
}

# The targets that carry the theme on Windows
function Get-ThemeTarget {
    $config = Join-Path $HOME '.config'
    @(
        (Join-Path $config 'dots\theme'),
        (Join-Path $config 'tmux\theme.conf'),
        (Join-Path $config 'powershell\profile.ps1'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json')
    )
}

function Write-ThemeDetail([string]$From, [string]$To, [string[]]$Target) {
    Write-Step "dots theme: $From -> $To"
    Write-Host 'What it does to this computer:'
    Write-Host "- writes flavor: $To into home\.chezmoidata\theme.yaml"
    Write-Host '- renders these files with chezmoi:'
    foreach ($path in $Target) {
        Write-Host ('    ' + $path.Replace($HOME, '~'))
    }
    Write-Host '- reloads a running psmux (source-file); WezTerm and Windows Terminal reload themselves;'
    Write-Host "  new PowerShell windows get the colours; Neovim at its next start (:colorscheme catppuccin-$To now)"
    Write-Host "- then asks to commit theme.yaml to $script:Branch and push it"
    Write-Host "What it does not touch: the oh-my-posh prompt colours, fastfetch (it uses the terminal's"
    Write-Host 'colours), any other key of Windows Terminal, anything outside those files.'
    Write-Host "Undo: dots theme $From"
}

function Set-ThemeFlavor([string]$To) {
    if ($script:ThemeDryRun) {
        Write-Host "+ set flavor: $To in $script:ThemeYaml"
        return
    }
    $lines = @(Get-Content -LiteralPath $script:ThemeYaml)
    $done = $false
    $updated = foreach ($line in $lines) {
        if (-not $done -and $line -match '^(\s*flavor:\s*)[a-z]+(.*)$') {
            $done = $true
            "$($Matches[1])$To$($Matches[2])"
        } else {
            $line
        }
    }
    if (-not $done) {
        Stop-Tool "No flavor: line in $script:ThemeYaml"
    }
    # LF and no BOM, as .gitattributes keeps every file in the repository
    $text = (@($updated) -join "`n") + "`n"
    [IO.File]::WriteAllText($script:ThemeYaml, $text, (New-Object Text.UTF8Encoding $false))
}

function Update-RunningApp {
    if ((Test-Command psmux)) {
        $previous = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        $null = & psmux list-sessions 2>$null
        $running = $LASTEXITCODE -eq 0
        $ErrorActionPreference = $previous
        if ($running) {
            $null = Invoke-NativeCommand -FilePath 'psmux' -ArgumentList @('source-file', (Join-Path $HOME '.psmux.conf')) -DryRun:$script:ThemeDryRun -IgnoreExitCode
        }
    }
}

function Save-ThemeChoice([string]$To) {
    $message = "theme: Catppuccin $To"
    $gitArgs = @('-C', $script:RepoRoot, 'commit', '--quiet', '-m', $message, '--', 'home/.chezmoidata/theme.yaml')
    $pushArgs = @('-C', $script:RepoRoot, 'push', '--quiet', 'origin', $script:Branch)
    if ($script:ThemeDryRun) {
        Write-Host (Format-NativeCommand 'git' $gitArgs)
        Write-Host (Format-NativeCommand 'git' $pushArgs)
        return
    }
    $branchNow = "$(& git -C $script:RepoRoot branch --show-current)".Trim()
    if ($branchNow -ne $script:Branch) {
        Write-ToolWarning "The repository is not on $script:Branch; theme.yaml stays uncommitted."
        return
    }
    if (-not (Confirm-ThemeAction "Commit theme.yaml to $script:Branch and push it, so the other machine follows?")) {
        Write-ToolWarning 'theme.yaml stays changed in the repository; dots sync refuses to pull until it is committed or reverted.'
        return
    }
    # Only theme.yaml goes in, whatever else is staged
    $null = Invoke-NativeCommand -FilePath 'git' -ArgumentList $gitArgs
    try {
        $null = Invoke-NativeCommand -FilePath 'git' -ArgumentList $pushArgs
    } catch {
        Stop-Tool "Committed, but the push failed; push later with: git -C $script:RepoRoot push origin $script:Branch"
    }
    Write-Success "Committed and pushed: $message"
}

# Wrapped so tests can mock the prompt
function Confirm-ThemeAction([string]$Message) {
    return Confirm-Action -Message $Message -DefaultYes $true -NonInteractive:$script:ThemeNonInteractive
}

function Invoke-Theme {
    if (-not (Test-Path -LiteralPath $script:ThemeYaml)) {
        Stop-Tool "Missing $script:ThemeYaml"
    }
    $from = Get-ThemeFlavor

    if (-not $script:ThemeRequest) {
        Write-Host "Current flavor: $from"
        Write-Host ('Others: ' + ((@($script:Flavors) | Where-Object { $_ -ne $from }) -join ' '))
        Write-Host 'Switch with: dots theme <flavor> (-DryRun to preview)'
        return
    }

    $to = $script:ThemeRequest.ToLowerInvariant()
    if ($script:Flavors -notcontains $to) {
        Stop-Tool "Unknown flavor: $script:ThemeRequest (one of: $($script:Flavors -join ', '))"
    }
    if ($to -eq $from) {
        Write-Success "Already $to; nothing to change."
        return
    }
    if (-not (Test-Command chezmoi)) {
        Stop-Tool 'chezmoi is required: install it with dots apps'
    }

    $targets = @(Get-ThemeTarget)
    Write-ThemeDetail -From $from -To $to -Target $targets
    Write-Step 'Preview'
    # A file, not --override-data: Windows PowerShell 5.1 strips the quotes of a JSON argument
    $override = Join-Path ([IO.Path]::GetTempPath()) "dots-theme-$PID.json"
    try {
        [IO.File]::WriteAllText($override, ('{"theme":{"flavor":"' + $to + '"}}'), (New-Object Text.UTF8Encoding $false))
        $null = Invoke-NativeCommand -FilePath 'chezmoi' -ArgumentList (@('diff', '--override-data-file', $override) + $targets) -IgnoreExitCode
    } finally {
        Remove-Item -LiteralPath $override -Force -ErrorAction SilentlyContinue
    }

    if (-not $script:ThemeDryRun -and -not (Confirm-ThemeAction "Switch to $($to)?")) {
        Write-ToolWarning 'Nothing changed.'
        return
    }

    Set-ThemeFlavor $to
    $null = Invoke-NativeCommand -FilePath 'chezmoi' -ArgumentList (@('apply') + $targets) -DryRun:$script:ThemeDryRun
    Update-RunningApp
    Save-ThemeChoice $to
    if ($script:ThemeDryRun) {
        Write-Success 'Dry run: nothing changed.'
    } else {
        Write-Success "Theme: Catppuccin $to"
    }
}

# Dot-sourcing (Pester) loads the functions without running
if ($MyInvocation.InvocationName -ne '.') {
    Invoke-Theme
    exit 0
}
