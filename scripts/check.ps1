param([switch]$CI)

$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $rokitBin = Join-Path $HOME '.rokit/bin'
    if (Test-Path -LiteralPath $rokitBin) {
        $env:PATH = $rokitBin + [IO.Path]::PathSeparator + $env:PATH
    }
    if (-not (Test-Path -LiteralPath globalTypes.d.luau) -or -not (Test-Path -LiteralPath Packages)) {
        throw 'Project is not installed. Run ./scripts/install.ps1 first.'
    }
    if ($CI) {
        & stylua --check src tests scripts
    } else {
        & stylua src tests scripts
    }
    if ($LASTEXITCODE -ne 0) { throw 'StyLua formatting failed' }
    & rojo sourcemap default.project.json --output sourcemap.json
    if ($LASTEXITCODE -ne 0) { throw 'Rojo sourcemap failed' }
    & luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json ./src
    if ($LASTEXITCODE -ne 0) { throw 'Luau analysis failed' }
    New-Item -ItemType Directory -Force build | Out-Null
    & rojo build default.project.json --output build/code.rbxlx
    if ($LASTEXITCODE -ne 0) { throw 'Rojo build failed' }
    & lune run tests/run.luau
    if ($LASTEXITCODE -ne 0) { throw 'Tests failed' }
    if (-not $CI) {
        try {
            & (Join-Path $PSScriptRoot 'graph.ps1')
        } catch {
            Write-Warning "Code graph not updated: $_"
        }
    }
    Write-Host 'All checks passed.'
} finally {
    Pop-Location
}
