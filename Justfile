default:
    @just --list

# Unix/Linux/macOS
bootstrap-unix:
    ./scripts/unix/bootstrap.sh

bootstrap-unix-dry:
    ./scripts/unix/bootstrap.sh --dry-run

packages-unix:
    ./scripts/unix/install-packages.sh

packages-unix-diff:
    ./scripts/unix/install-packages.sh --diff

update-unix:
    ./scripts/unix/update.sh

# Windows PowerShell
bootstrap-windows:
    pwsh -NoProfile -File ./scripts/windows/bootstrap.ps1

packages-windows:
    pwsh -NoProfile -File ./scripts/windows/install-packages.ps1

update-windows:
    pwsh -NoProfile -File ./scripts/windows/update.ps1

preview:
    chezmoi apply --dry-run --verbose

doctor:
    chezmoi doctor
    chezmoi verify

syntax:
    find scripts/unix tests -type f -name '*.sh' -print0 | xargs -0 -n1 bash -n
    bash -n scripts/unix/dots

test:
    bats tests

lint:
    find scripts/unix tests -type f \( -name '*.sh' -o -name '*.bash' -o -name '*.bats' \) -print0 | xargs -0 shellcheck
    shellcheck -x scripts/unix/dots .githooks/*
    shfmt -d -i 2 -ci -bn scripts/unix tests .githooks

test-windows:
    pwsh -NoProfile -Command 'Invoke-Pester -Path tests/windows -CI -Output Detailed'

lint-windows:
    pwsh -NoProfile -Command '$r = @("scripts/windows", "tests/windows" | ForEach-Object { Invoke-ScriptAnalyzer -Path $_ -Recurse -Settings ./PSScriptAnalyzerSettings.psd1 }); $r | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Host; exit $r.Count'

templates:
    ./tests/validate-templates.sh

secrets:
    gitleaks git --redact --verbose

hooks:
    git config core.hooksPath .githooks

validate: syntax lint test templates secrets
