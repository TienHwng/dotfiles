BeforeAll {
    $script:RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $script:Bench = Join-Path $RepoRoot 'scripts\windows\bench.ps1'
    $script:Dots = Join-Path $RepoRoot 'scripts\windows\dots.ps1'
    . $Bench
}

Describe 'dots bench helpers' {
    It 'takes the median of odd and even counts' {
        Get-Median @(300, 100, 200) | Should -Be 200
        Get-Median @(400, 100, 300, 200) | Should -Be 250
        Get-Median @() | Should -BeNullOrEmpty
    }

    It 'calls small changes the same and shows larger ones with a sign' {
        Format-BenchChange 1000 $null | Should -Be ''
        Format-BenchChange 1050 1000 | Should -Be 'same'
        Format-BenchChange 1200 1000 | Should -Be '+200 ms'
        Format-BenchChange 700 1000 | Should -Be '-300 ms'
    }

    It 'reads back the last value written for each item' {
        $path = Join-Path $TestDrive 'bench.tsv'
        Write-BenchHistory $path ([ordered]@{ pwsh = 300; nvim = 800 })
        Write-BenchHistory $path ([ordered]@{ pwsh = 350.6 })
        Add-Content -LiteralPath $path -Value 'not a result line'
        $last = Read-BenchHistory $path
        $last['pwsh'] | Should -Be 351
        $last['nvim'] | Should -Be 800
        $last.Count | Should -Be 2
    }

    It 'restores environment variables it changed, removing ones that were unset' {
        $env:DOTS_BENCH_TEST_SET = 'kept'
        Remove-Item Env:\DOTS_BENCH_TEST_UNSET -ErrorAction SilentlyContinue
        $saved = Set-BenchEnvironment @{ DOTS_BENCH_TEST_SET = $null; DOTS_BENCH_TEST_UNSET = 'x' }
        $env:DOTS_BENCH_TEST_SET | Should -BeNullOrEmpty
        $env:DOTS_BENCH_TEST_UNSET | Should -Be 'x'
        $null = Set-BenchEnvironment $saved
        $env:DOTS_BENCH_TEST_SET | Should -Be 'kept'
        Test-Path Env:\DOTS_BENCH_TEST_UNSET | Should -BeFalse
        Remove-Item Env:\DOTS_BENCH_TEST_SET
    }
}

Describe 'dots bench command' {
    It 'is listed in help' {
        & $Dots help 6>&1 | Out-String | Should -Match 'bench \[-Runs N\]'
    }

    It 'lists the items in a dry run and writes no history' {
        $savedAppData = $env:LOCALAPPDATA
        try {
            $env:LOCALAPPDATA = Join-Path $TestDrive 'appdata'
            $output = & $Bench -DryRun 6>&1 | Out-String
            $output | Should -Match 'pwsh'
            $output | Should -Match 'psmux'
            Test-Path (Join-Path $env:LOCALAPPDATA 'dots') | Should -BeFalse
        } finally {
            $env:LOCALAPPDATA = $savedAppData
        }
    }
}
