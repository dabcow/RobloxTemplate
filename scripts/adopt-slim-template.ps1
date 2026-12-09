param(
    [string]$Remote = 'template',
    [string]$Url = 'https://github.com/dabcow/RobloxTemplate.git'
)

# Moves an existing game onto the slim template. Run it from the game's folder:
#   ..\RobloxTemplate\scripts\adopt-slim-template.ps1
# It merges the slim template without committing, keeps every optional piece the
# game changed or still uses, and removes the pieces it never touched.

$ErrorActionPreference = 'Stop'
$before = '96641823a87474f414bda73acfcf6606364a28bf'
$slim = '018ef02e7f93f3b4a7c91b919098515543e34f97'
$script:gitExit = 0

function Invoke-Git([string[]]$GitArgs) {
    $ErrorActionPreference = 'Continue'
    $output = & git @GitArgs 2>$null
    $script:gitExit = $LASTEXITCODE
    $output
}

function Test-Git([string[]]$GitArgs) {
    Invoke-Git $GitArgs | Out-Null
    return $script:gitExit -eq 0
}

function Test-InHead([string]$Path) {
    return Test-Git @('cat-file', '-e', "HEAD:$Path")
}

function Test-Untouched([string[]]$Paths) {
    return Test-Git (@('diff', '--quiet', $before, 'HEAD', '--') + $Paths)
}

function Get-Uses([string]$Pattern, [string[]]$Ignore) {
    $found = Invoke-Git @('grep', '-l', '-F', '-e', $Pattern, '--', 'src', 'tests')
    $uses = @()
    foreach ($file in $found) {
        if (-not $file) { continue }
        $ignored = $false
        foreach ($entry in $Ignore) {
            if ($file -eq $entry -or $file.StartsWith("$entry/")) { $ignored = $true }
        }
        if (-not $ignored) { $uses += $file }
    }
    return $uses
}

function Get-LinePattern([string]$Line) {
    return '(?m)^[ \t]*' + [regex]::Escape($Line) + '[ \t]*\r?\n'
}

function Test-Line([string]$Path, [string]$Line) {
    $full = Join-Path $root $Path
    if (-not (Test-Path -LiteralPath $full)) { return $false }
    return [regex]::IsMatch([IO.File]::ReadAllText($full), (Get-LinePattern $Line))
}

function Remove-Line([string]$Path, [string]$Line) {
    $full = Join-Path $root $Path
    $text = [IO.File]::ReadAllText($full)
    $text = ([regex](Get-LinePattern $Line)).Replace($text, '', 1)
    $text = [regex]::Replace($text, '\{\r?\n\}', '{}')
    [IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
    Invoke-Git @('add', '--', $Path) | Out-Null
}

$root = Invoke-Git @('rev-parse', '--show-toplevel')
if ($script:gitExit -ne 0 -or -not $root) { throw 'Run this from inside a game repository.' }
$root = (Resolve-Path -LiteralPath $root).Path
if ($PSScriptRoot -and $root -eq (Resolve-Path -LiteralPath (Split-Path $PSScriptRoot -Parent)).Path) {
    throw 'This is the template itself. Run the script from a game folder.'
}

Push-Location $root
try {
    if (Test-Git @('rev-parse', '-q', '--verify', 'MERGE_HEAD')) {
        throw 'A merge is already in progress. Finish it (git commit) or cancel it (git merge --abort), then run this again.'
    }
    if (Invoke-Git @('status', '--porcelain', '--untracked-files=no')) {
        throw 'Commit or stash your changes first, then run this again.'
    }

    if (-not (Test-Git @('remote', 'get-url', $Remote))) {
        Invoke-Git @('remote', 'add', $Remote, $Url) | Out-Null
        Write-Host "Added the '$Remote' remote: $Url"
    }
    Invoke-Git @('fetch', '--quiet', $Remote) | Out-Null
    if ($script:gitExit -ne 0) { throw "Could not fetch the '$Remote' remote." }
    if (-not (Test-Git @('cat-file', '-e', "$slim^{commit}"))) {
        throw "The '$Remote' remote does not contain the slim template. Check that it points to RobloxTemplate."
    }

    if (Test-Git @('merge-base', '--is-ancestor', $slim, 'HEAD')) {
        Write-Host 'This game is already on the slim template. Nothing to do.'
        return
    }
    if (-not (Test-Git @('merge-base', 'HEAD', $slim))) {
        throw "This game shares no Git history with the template, so it can't be merged. Copy the new rules by hand instead: git show $Remote/main:AGENTS.md > AGENTS.md"
    }

    if (-not (Test-Git @('merge-base', '--is-ancestor', $before, 'HEAD'))) {
        Write-Host 'Merging earlier template updates first...'
        Invoke-Git @('merge', '--no-edit', '-m', 'Merge earlier template updates', $before) | Out-Null
        if ($script:gitExit -ne 0) {
            Write-Host 'These files conflict with earlier template updates:'
            Invoke-Git @('diff', '--name-only', '--diff-filter=U') | ForEach-Object { Write-Host "  $_" }
            throw 'Resolve them, run git commit, then run this script again. To cancel instead: git merge --abort'
        }
    }

    Invoke-Git @('merge', '--no-commit', '--no-ff', $slim) | Out-Null
    if (-not (Test-Git @('rev-parse', '-q', '--verify', 'MERGE_HEAD'))) {
        throw 'The merge could not start. Run git status to see why.'
    }

    $codePaths = @(
        'src/client/Registry.luau',
        'src/server/Registry.luau',
        'src/client/Controllers/ComponentController.luau',
        'src/client/Controllers/AppController.luau',
        'src/client/Controllers/UIController',
        'src/client/Components/Spinner.luau',
        'src/server/Services/GameService.luau',
        'src/server/Services/DataService.luau',
        'src/shared/Config/GameConfig.luau',
        'src/shared/Data/PlayerData.luau',
        'src/shared/Packets.luau',
        'tests/DataSessions.spec.luau',
        'tests/PlayerData.spec.luau',
        'tests/Replication.spec.luau'
    )
    foreach ($path in $codePaths) {
        if (Test-InHead $path) {
            Invoke-Git @('checkout', 'HEAD', '--', $path) | Out-Null
        }
    }

    $pieces = @(
        @{
            Name = 'AppController (Ping demo)'
            Paths = @('src/client/Controllers/AppController.luau')
            Uses = 'AppController'
            Wire = 'src/client/Registry.luau'
            Line = 'require(script.Parent.Controllers.AppController),'
        },
        @{
            Name = 'GameService (Ping demo)'
            Paths = @('src/server/Services/GameService.luau')
            Uses = 'GameService'
            Wire = 'src/server/Registry.luau'
            Line = 'require(script.Parent.Services.GameService),'
        },
        @{
            Name = 'Spinner component'
            Paths = @('src/client/Components/Spinner.luau')
            Uses = 'Components.Spinner'
            Wire = 'src/client/Controllers/ComponentController.luau'
            Line = 'require(script.Parent.Parent.Components.Spinner),'
        },
        @{
            Name = 'UIController'
            Paths = @('src/client/Controllers/UIController')
            Uses = 'UIController'
            Wire = 'src/client/Registry.luau'
            Line = 'require(script.Parent.Controllers.UIController),'
        },
        @{
            Name = 'GameConfig'
            Paths = @('src/shared/Config/GameConfig.luau')
            Uses = 'GameConfig'
            Wire = $null
            Line = $null
        },
        @{
            Name = 'Ping packet'
            Paths = @()
            Uses = 'Packets.Ping'
            Wire = 'src/shared/Packets.luau'
            Line = 'Ping = Packet("Ping"):Response(Packet.NumberF64):RateLimit(5, 1),'
        }
    )

    $removed = @()
    $kept = @()
    $removedPaths = @()
    foreach ($piece in $pieces) {
        $present = $false
        foreach ($path in $piece.Paths) {
            if (Test-InHead $path) { $present = $true }
        }
        if ($piece.Paths.Count -eq 0) { $present = Test-Line $piece.Wire $piece.Line }
        if (-not $present) { continue }

        $reason = $null
        if ($piece.Paths.Count -gt 0 -and -not (Test-Untouched $piece.Paths)) {
            $reason = 'your game changed it'
        } else {
            $ignore = @($piece.Paths) + $removedPaths
            if ($piece.Wire) { $ignore += $piece.Wire }
            $uses = @(Get-Uses $piece.Uses $ignore)
            if ($uses.Count -gt 0) {
                $reason = "used by $($uses[0])"
            } elseif ($piece.Wire -and -not (Test-Line $piece.Wire $piece.Line)) {
                $reason = "its line in $($piece.Wire) was changed"
            }
        }
        if ($reason) {
            $kept += "$($piece.Name): $reason"
            continue
        }

        if ($piece.Paths.Count -gt 0) {
            Invoke-Git (@('rm', '-r', '-q', '-f', '--') + $piece.Paths) | Out-Null
            $removedPaths += $piece.Paths
        }
        if ($piece.Wire) { Remove-Line $piece.Wire $piece.Line }
        $removed += $piece.Name
    }

    $keptDocs = @()
    $unmerged = @(Invoke-Git @('diff', '--name-only', '--diff-filter=U'))
    foreach ($doc in 'README.md', 'HANDOFF.md') {
        if ($unmerged -contains $doc) {
            Invoke-Git @('checkout', 'HEAD', '--', $doc) | Out-Null
            $keptDocs += $doc
        }
    }
    $unmerged = @(Invoke-Git @('diff', '--name-only', '--diff-filter=U') | Where-Object { $_ })

    Write-Host ''
    Write-Host 'Slim template merged. Nothing is committed yet.'
    if ($removed.Count -gt 0) {
        Write-Host ''
        Write-Host 'Removed (your game never changed or used these):'
        $removed | ForEach-Object { Write-Host "  $_" }
    }
    if ($kept.Count -gt 0) {
        Write-Host ''
        Write-Host 'Kept as your game''s own code (AGENTS.md no longer describes these):'
        $kept | ForEach-Object { Write-Host "  $_" }
    }
    Write-Host ''
    Write-Host 'Left exactly as your game has them: PlayerData (including Cash), DataService (including AdjustCash) and their tests.'
    if ($keptDocs.Count -gt 0) {
        Write-Host "Kept your game's own: $($keptDocs -join ', ')"
    }
    Write-Host ''
    if ($unmerged.Count -gt 0) {
        Write-Host 'Resolve these conflicts by hand (your edits and the template''s overlap):'
        $unmerged | ForEach-Object { Write-Host "  $_" }
        Write-Host 'For each: edit the file, or take one side with'
        Write-Host '  git checkout --theirs <file>   (the template''s version)'
        Write-Host '  git checkout --ours <file>     (your game''s version)'
        Write-Host 'then run: git add <file>'
        Write-Host ''
    }
    Write-Host 'Next:'
    Write-Host '  1. ./scripts/check.ps1'
    Write-Host '  2. git commit'
    Write-Host 'To undo everything instead: git merge --abort'
} finally {
    Pop-Location
}
