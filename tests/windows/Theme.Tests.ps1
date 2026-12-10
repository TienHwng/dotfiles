BeforeAll {
    $script:TestRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $script:Dots = Join-Path $TestRoot 'scripts\windows\dots.ps1'
    . (Join-Path $TestRoot 'scripts\windows\theme.ps1')
}

Describe 'dots theme' {
    BeforeEach {
        $script:ThemeYaml = Join-Path $TestDrive 'theme.yaml'
        $text = "# The colour theme`n# more comment`ntheme:`n  flavor: mocha`n"
        [IO.File]::WriteAllText($script:ThemeYaml, $text, (New-Object Text.UTF8Encoding $false))
        $script:ThemeDryRun = $false
        $script:ThemeNonInteractive = $true
        $script:ThemeRequest = ''
    }

    It 'reads the flavor line' {
        Get-ThemeFlavor | Should -Be 'mocha'
    }

    It 'rewrites only the flavor line, with LF and no BOM' {
        Set-ThemeFlavor 'latte'
        $bytes = [IO.File]::ReadAllBytes($script:ThemeYaml)
        $bytes[0] | Should -Not -Be 0xEF
        $text = [Text.Encoding]::UTF8.GetString($bytes)
        $text | Should -Be "# The colour theme`n# more comment`ntheme:`n  flavor: latte`n"
        Get-ThemeFlavor | Should -Be 'latte'
    }

    It 'writes nothing in a dry run' {
        $before = Get-Content -LiteralPath $script:ThemeYaml -Raw
        $script:ThemeDryRun = $true
        Set-ThemeFlavor 'latte' 6>$null
        Get-Content -LiteralPath $script:ThemeYaml -Raw | Should -Be $before
    }

    It 'lists the targets that carry the theme on Windows' {
        $targets = @(Get-ThemeTarget)
        $targets.Count | Should -Be 4
        ($targets -join "`n") | Should -Match 'dots\\theme'
        ($targets -join "`n") | Should -Match 'tmux\\theme\.conf'
        ($targets -join "`n") | Should -Match 'powershell\\profile\.ps1'
        ($targets -join "`n") | Should -Match 'WindowsTerminal_8wekyb3d8bbwe\\LocalState\\settings\.json'
    }

    It 'refuses an unknown flavor and does nothing for the current one' {
        $script:ThemeRequest = 'purple'
        { Invoke-Theme } | Should -Throw '*Unknown flavor: purple*'
        $script:ThemeRequest = 'mocha'
        Mock Invoke-NativeCommand { 0 }
        Invoke-Theme 6>&1 | Out-String | Should -Match 'Already mocha'
        Should -Invoke Invoke-NativeCommand -Times 0
    }

    It 'previews, applies the targets, and commits only theme.yaml' {
        $script:ThemeRequest = 'frappe'
        Mock Test-Command { $true }
        Mock Invoke-NativeCommand { 0 }
        Mock Update-RunningApp { }
        Mock git { 'main' }
        Invoke-Theme 6>$null
        Get-ThemeFlavor | Should -Be 'frappe'
        Should -Invoke Invoke-NativeCommand -Times 1 -ParameterFilter {
            $FilePath -eq 'chezmoi' -and $ArgumentList[0] -eq 'diff' -and $ArgumentList[1] -eq '--override-data-file'
        }
        Should -Invoke Invoke-NativeCommand -Times 1 -ParameterFilter {
            $FilePath -eq 'chezmoi' -and $ArgumentList[0] -eq 'apply' -and $ArgumentList.Count -eq 5
        }
        Should -Invoke Invoke-NativeCommand -Times 1 -ParameterFilter {
            $FilePath -eq 'git' -and ($ArgumentList -join ' ') -match "commit --quiet -m theme: Catppuccin frappe -- home/\.chezmoidata/theme\.yaml$"
        }
        Should -Invoke Invoke-NativeCommand -Times 1 -ParameterFilter {
            $FilePath -eq 'git' -and $ArgumentList -contains 'push'
        }
    }

    It 'leaves theme.yaml uncommitted when the owner says no' {
        $script:ThemeRequest = 'latte'
        Mock Test-Command { $true }
        Mock Invoke-NativeCommand { 0 }
        Mock Update-RunningApp { }
        Mock git { 'main' }
        Mock Confirm-ThemeAction { $Message -like 'Switch to*' }
        Invoke-Theme 6>$null 3>$null
        Get-ThemeFlavor | Should -Be 'latte'
        Should -Invoke Invoke-NativeCommand -Times 0 -ParameterFilter { $FilePath -eq 'git' }
    }

    It 'changes nothing when the switch is declined' {
        $script:ThemeRequest = 'latte'
        Mock Test-Command { $true }
        Mock Invoke-NativeCommand { 0 }
        Mock Confirm-ThemeAction { $false }
        Invoke-Theme 6>$null 3>$null
        Get-ThemeFlavor | Should -Be 'mocha'
        Should -Invoke Invoke-NativeCommand -Times 0 -ParameterFilter { $ArgumentList[0] -eq 'apply' }
    }
}

Describe 'dots theme in the dots CLI' {
    It 'is listed in help' {
        & $Dots help 6>&1 | Out-String | Should -Match 'theme \[<flavor>\]'
    }

    It 'refuses a second word for other commands' {
        { & $Dots status extra } | Should -Throw '*Unexpected argument for dots status: extra*'
    }
}
