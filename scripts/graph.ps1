$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    foreach ($bin in (Join-Path $HOME '.rokit/bin'), (Join-Path $HOME '.local/bin')) {
        if (Test-Path -LiteralPath $bin) {
            $env:PATH = $bin + [IO.Path]::PathSeparator + $env:PATH
        }
    }
    if (-not (Get-Command graphify -ErrorAction SilentlyContinue)) {
        Write-Host 'Code graph skipped: graphify is not installed (optional). Install it with: uv tool install graphifyy'
        return
    }

    $work = Join-Path 'build/graph' (Split-Path (Get-Location).Path -Leaf)
    New-Item -ItemType Directory -Force $work | Out-Null
    foreach ($folder in 'src', 'tests') {
        $target = Join-Path $work $folder
        if (Test-Path -LiteralPath $target) { Remove-Item -Recurse -Force -LiteralPath $target }
        & darklua process $folder $target --config scripts/graph/darklua.json | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "darklua failed on $folder" }
    }
    Copy-Item -Force AGENTS.md, README.md -Destination $work

    & rojo sourcemap default.project.json --output sourcemap.json | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Rojo sourcemap failed' }

    $graph = Join-Path $work 'graphify-out/graph.json'
    if (Test-Path -LiteralPath $graph) { Remove-Item -Force -LiteralPath $graph }
    Push-Location $work
    try {
        $ErrorActionPreference = 'Continue'
        & graphify update . --force 2>$null | Out-Null
        $ErrorActionPreference = 'Stop'
        if ($LASTEXITCODE -ne 0) { throw 'graphify update failed' }
    } finally {
        Pop-Location
    }

    & lune run scripts/graph/resolve.luau $graph sourcemap.json
    if ($LASTEXITCODE -ne 0) { throw 'Resolving Roblox requires failed' }

    Push-Location $work
    try {
        $ErrorActionPreference = 'Continue'
        & graphify cluster-only . 2>$null | Out-Null
        $ErrorActionPreference = 'Stop'
        if ($LASTEXITCODE -ne 0) { throw 'graphify cluster-only failed' }
    } finally {
        Pop-Location
    }
    Get-ChildItem -Directory (Join-Path $work 'graphify-out') | Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}' } | Remove-Item -Recurse -Force

    New-Item -ItemType Directory -Force graphify-out | Out-Null
    foreach ($file in 'graph.json', 'graph.html', 'GRAPH_REPORT.md') {
        $source = Join-Path $work "graphify-out/$file"
        if (Test-Path -LiteralPath $source) { Copy-Item -Force $source graphify-out/ }
    }
    $report = 'graphify-out/GRAPH_REPORT.md'
    $text = [IO.File]::ReadAllText((Resolve-Path $report).Path)
    $text = $text.Replace('Run `graphify update .` after code changes (no API cost).', 'Run `./scripts/graph.ps1` after code changes (`./scripts/check.ps1` runs it). Never run `graphify update .` here: it would replace this graph with one that cannot follow Roblox requires.')
    [IO.File]::WriteAllText((Join-Path (Get-Location).Path $report), $text)
    Write-Host 'Code graph updated: graphify-out/GRAPH_REPORT.md'
} finally {
    Pop-Location
}
