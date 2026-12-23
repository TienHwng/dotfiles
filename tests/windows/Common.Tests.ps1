BeforeAll {
    $script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    . (Join-Path $RepoRoot 'scripts\windows\lib\Common.ps1')
    $script:HasChezmoi = [bool](Get-Command chezmoi -ErrorAction SilentlyContinue)
}

Describe 'Format-NativeCommand' {
    It 'quotes arguments that contain spaces or quotes' {
        Format-NativeCommand 'winget' @('install', 'a b', 'x"y') | Should -Be '+ winget install "a b" "x\"y"'
    }
}

Describe 'Invoke-NativeCommand' {
    It 'prints the command instead of running it in a dry run' {
        $output = Invoke-NativeCommand -FilePath 'no-such-command' -ArgumentList @('x') -DryRun 6>&1 | Out-String
        $output | Should -Match '\+ no-such-command x'
    }
}

Describe 'Get-ManifestList' {
    It 'reads GUI apps from WinGet and CLI tools from Scoop' {
        if (-not $HasChezmoi) {
            Set-ItResult -Skipped -Because 'chezmoi is not installed'
            return
        }

        $winget = @(Get-ManifestList 'winget')
        $scoop = @(Get-ManifestList 'scoop')

        $winget | Should -Contain 'Git.Git'
        $winget | Should -Contain 'Microsoft.PowerShell'
        $winget | Should -Not -Contain 'ripgrep'
        $scoop | Should -Contain 'ripgrep'
        $scoop | Should -Contain 'oh-my-posh'
        @(Get-ManifestList 'nerdFonts') | Should -Be @('JetBrainsMono', 'Meslo')
        @(Get-ManifestList 'psModules') | Should -Contain 'Terminal-Icons'
    }

    It 'keeps vendor entries only on that vendor''s hardware' {
        if (-not $HasChezmoi) {
            Set-ItResult -Skipped -Because 'chezmoi is not installed'
            return
        }

        try {
            $env:DOTFILES_VENDOR = 'ASUSTeK COMPUTER INC.'
            @(Get-ManifestList 'winget') | Should -Contain 'Asus.ArmouryCrate'
            $env:DOTFILES_VENDOR = 'Microsoft Corporation'
            @(Get-ManifestList 'winget') | Should -Not -Contain 'Asus.ArmouryCrate'
            $env:DOTFILES_VENDOR | Should -Be 'Microsoft Corporation'
        } finally {
            Remove-Item Env:DOTFILES_VENDOR -ErrorAction SilentlyContinue
        }
    }

    It 'detects the vendor when DOTFILES_VENDOR is unset and restores it' {
        if (-not $HasChezmoi) {
            Set-ItResult -Skipped -Because 'chezmoi is not installed'
            return
        }
        Mock Get-MachineVendor { 'ASUSTeK COMPUTER INC.' }

        @(Get-ManifestList 'winget') | Should -Contain 'Asus.ArmouryCrate'
        Test-Path Env:DOTFILES_VENDOR | Should -BeFalse
    }
}

Describe 'Store packages that stand in for WinGet ids' {
    It 'maps the WinGet id to its Store package name' {
        if (-not $HasChezmoi) {
            Set-ItResult -Skipped -Because 'chezmoi is not installed'
            return
        }

        $map = Get-AppxNameMap

        $map['Asus.ArmouryCrate'] | Should -Be 'B9ECED6F.ArmouryCrate'
        $map.ContainsKey('Git.Git') | Should -BeFalse
    }

    It 'finds no Store package where the Appx cmdlets are missing' {
        Mock Test-Command { $false } -ParameterFilter { $Name -eq 'Get-AppxPackage' }

        Test-AppxPackage 'B9ECED6F.ArmouryCrate' | Should -BeFalse
    }

    It 'finds an installed Store package by name' {
        if (-not (Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) {
            Set-ItResult -Skipped -Because 'the Appx cmdlets exist only on Windows'
            return
        }
        Mock Get-AppxPackage { [pscustomobject]@{ Name = 'Vendor.App' } } -ParameterFilter { $Name -eq 'Vendor.App' }
        Mock Get-AppxPackage { } -ParameterFilter { $Name -ne 'Vendor.App' }

        Test-AppxPackage 'Vendor.App' | Should -BeTrue
        Test-AppxPackage 'Other.App' | Should -BeFalse
    }
}

Describe 'Test-ScoopApp' {
    BeforeEach {
        $env:SCOOP = Join-Path $TestDrive 'scoop'
        New-Item -ItemType Directory -Force -Path (Join-Path $env:SCOOP 'apps\ripgrep\current') | Out-Null
    }
    AfterEach {
        Remove-Item Env:SCOOP
    }

    It 'finds apps installed under the Scoop root, with or without a bucket' {
        Test-ScoopApp 'ripgrep' | Should -BeTrue
        Test-ScoopApp 'main/ripgrep' | Should -BeTrue
        Test-ScoopApp 'fd' | Should -BeFalse
    }
}

Describe 'Test-NerdFontRegistered' {
    It 'finds a Nerd Font installed outside Scoop by its family name' {
        Mock Get-RegisteredFontName {
            'Arial (TrueType)'
            'JetBrainsMono NF Bold (TrueType)'
            'MesloLGS Nerd Font Mono Regular (TrueType)'
            'FiraCodeNFX Regular (TrueType)'
        }

        Test-NerdFontRegistered 'JetBrainsMono' | Should -BeTrue
        Test-NerdFontRegistered 'Meslo' | Should -BeTrue
        Test-NerdFontRegistered 'FiraCode' | Should -BeFalse
        Test-NerdFontRegistered 'Arial' | Should -BeFalse
    }
}

Describe 'install-packages.ps1 upgrades' {
    # The script dot-sources lib/Common.ps1, so a copy next to a stand-in library runs it
    BeforeEach {
        $folder = Join-Path $TestDrive 'installer'
        New-Item -ItemType Directory -Path (Join-Path $folder 'lib') -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $RepoRoot 'scripts\windows\install-packages.ps1') -Destination $folder
        $script:Installer = Join-Path $folder 'install-packages.ps1'
        Set-Content -LiteralPath (Join-Path $folder 'lib\Common.ps1') -Value @'
function Write-Step($Message) { "$Message" }
function Write-Success($Message) { "$Message" }
function Write-ToolWarning($Message) { "warning: $Message" }
function Stop-Tool($Message) { throw $Message }
function Test-Command { $true }
function Get-AppxNameMap { @{} }
function Test-WingetPackage { $true }
function Update-ProcessPath { }
function Get-ManifestList($List) { if ($List -eq 'winget') { 'First.App', 'Second.App' } }
function Invoke-NativeCommand($FilePath, $ArgumentList, [switch]$DryRun, [switch]$IgnoreExitCode) {
    Add-Content -LiteralPath $env:DOTS_TEST_LOG -Value $ArgumentList[2]
    if ($ArgumentList[2] -eq 'First.App') { return [int]$env:DOTS_TEST_CODE }
    return 0
}
'@
        # The stand-in reads the first app's exit code and logs each app through these
        $env:DOTS_TEST_LOG = Join-Path $folder 'upgrades.txt'
        Remove-Item -LiteralPath $env:DOTS_TEST_LOG -ErrorAction SilentlyContinue
    }

    AfterAll {
        Remove-Item -Path Env:\DOTS_TEST_LOG, Env:\DOTS_TEST_CODE -ErrorAction SilentlyContinue
    }

    It 'goes on when winget has nothing to upgrade or cannot tell the version (<_>)' -ForEach @(-1978335189, -1978335152) {
        $env:DOTS_TEST_CODE = $_
        $output = & $Installer -Upgrade | Out-String
        Get-Content -LiteralPath $env:DOTS_TEST_LOG | Should -Be @('First.App', 'Second.App')
        $output | Should -Not -Match 'warning'
    }

    It 'warns about a failed upgrade and does the rest with -ContinueOnError' {
        $env:DOTS_TEST_CODE = -1978334975
        { & $Installer -Upgrade | Out-Null } | Should -Throw '*First.App failed*'

        Remove-Item -LiteralPath $env:DOTS_TEST_LOG
        $output = & $Installer -Upgrade -ContinueOnError | Out-String
        Get-Content -LiteralPath $env:DOTS_TEST_LOG | Should -Be @('First.App', 'Second.App')
        $output | Should -Match 'warning: Could not process First.App'
    }
}
