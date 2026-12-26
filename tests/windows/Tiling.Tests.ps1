BeforeAll {
    $script:HomeSource = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path 'home'
    $script:Whkdrc = @(Get-Content -LiteralPath (Join-Path $HomeSource 'dot_config\whkdrc'))
    $script:Yasb = Get-Content -LiteralPath (Join-Path $HomeSource 'dot_config\yasb\config.yaml') -Raw
}

# komorebi, whkd and YASB are not installed by dots; their configs wait in the repository and must
# not get in the way of anything on the day the owner installs them
Describe 'Parked tiling configs' {
    It 'binds only Ctrl+Win+Alt keys, each once' {
        $keys = @($script:Whkdrc | Where-Object { $_ -and $_ -notmatch '^\s*(#|\.shell)' } |
                ForEach-Object { (($_ -replace '^\.pause\s+', '') -split '\s:\s')[0].Trim() })
        $keys.Count | Should -BeGreaterThan 40
        $keys | Where-Object { $_ -notmatch '^ctrl \+ win \+ alt \+ \w+$' } | Should -BeNullOrEmpty
        $keys | Group-Object | Where-Object Count -GT 1 | Should -BeNullOrEmpty
    }

    It 'has the JSON files komorebi reads, with the rules file only created, never overwritten' {
        foreach ($name in 'komorebi.json', 'komorebi.bar.json', 'create_applications.json') {
            { Get-Content -LiteralPath (Join-Path $script:HomeSource $name) -Raw | ConvertFrom-Json } | Should -Not -Throw
        }
        Join-Path $script:HomeSource 'applications.json' | Should -Not -Exist
    }

    It 'names no other account, holds no weather key and cannot empty the recycle bin' {
        $script:Yasb | Should -Not -Match 'C:\\\\Users'
        $script:Yasb | Should -Match 'api_key: "\$env:YASB_WEATHER_API_KEY"'
        $script:Yasb | Should -Not -Match '(?m)^\s*on_\w+: "empty_bin"'
    }

    It 'stays out of the package manifest' {
        $manifest = Get-Content -LiteralPath (Join-Path $script:HomeSource '.chezmoidata\packages.yaml') -Raw
        $manifest | Should -Not -Match '(?i)komorebi|whkd|yasb'
    }
}
