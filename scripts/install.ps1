$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    $rokitBin = Join-Path $HOME '.rokit/bin'
    if (Test-Path -LiteralPath $rokitBin) {
        $env:PATH = $rokitBin + [IO.Path]::PathSeparator + $env:PATH
    }
    if (-not (Get-Command rokit -ErrorAction SilentlyContinue)) {
        throw 'Rokit is not installed. Install it from https://github.com/rojo-rbx/rokit and rerun this script.'
    }
    & rokit install --no-trust-check
    if ($LASTEXITCODE -ne 0) { throw 'Rokit install failed' }

    $manifest = Get-Content -LiteralPath rokit.toml -Raw
    if ($manifest -notmatch 'luau-lsp\s*=\s*"JohnnyMorganz/luau-lsp@([^"]+)"') {
        throw 'luau-lsp must be pinned in rokit.toml'
    }
    $definitions = "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$($Matches[1])/scripts/globalTypes.d.luau"
    Invoke-WebRequest -UseBasicParsing -Uri $definitions -OutFile globalTypes.d.luau

    & wally install
    if ($LASTEXITCODE -ne 0) { throw 'Wally install failed' }
    & rojo sourcemap default.project.json --output sourcemap.json
    if ($LASTEXITCODE -ne 0) { throw 'Rojo sourcemap failed' }
    & wally-package-types --sourcemap sourcemap.json Packages/
    if ($LASTEXITCODE -ne 0) { throw 'Package type export failed' }
    & wally-package-types --sourcemap sourcemap.json ServerPackages/
    if ($LASTEXITCODE -ne 0) { throw 'Server package type export failed' }
    try {
        & (Join-Path $PSScriptRoot 'graph.ps1')
    } catch {
        Write-Warning "Code graph not built: $_"
    }
} finally {
    Pop-Location
}
