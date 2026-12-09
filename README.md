# Roblox Game Template

A starting point for Roblox games built with AI coding agents: Rojo, strict Luau, safe player data and purchases, typed networking, and one command that checks everything.

Based on [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate). It provides plumbing only and makes no decisions about a game's design, look or UI.

## Quick start

1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit self-install` once so its tools are on your `PATH`. Optionally install [graphify](https://github.com/Graphify-Labs/graphify) too (`uv tool install graphifyy`) so agents get a map of the code.
2. Install the tools, packages and type definitions:

   ```powershell
   ./scripts/install.ps1
   ```

3. Start Rojo and connect the Rojo plugin in Studio to `localhost:34873`:

   ```powershell
   rojo serve default.project.json --address 127.0.0.1
   ```

4. To test saving in Studio, publish the place and enable **Game Settings > Security > Enable Studio Access to API Services**. Without it, player data works but resets when you stop playing.
5. After every change, run:

   ```powershell
   ./scripts/check.ps1
   ```

   It formats the code, type-checks it, builds it with Rojo, runs the tests and refreshes the code graph. GitHub Actions runs the same check (without the graph) on every push.

On macOS or Linux, run the scripts with PowerShell 7 (`pwsh ./scripts/install.ps1`).

**For AI agents:** read [AGENTS.md](AGENTS.md) before making changes. Claude Code loads it automatically through `CLAUDE.md`.

## Starting a new game

Copy this folder (or use it as a GitHub template repository), then:

1. Rename the game in `default.project.json`.
2. Once the game has a place, add `"servePlaceIds": [<placeId>]` to `default.project.json`.

To pull later template fixes into a game, add this repository as a `template` remote, then merge or cherry-pick `template/main`. Game code never goes into this repository.

## Moving an existing game to the slim template

Games started before December 2026 still carry the old UI framework, the Cash currency, the demo code and the old agent rules. To move one over:

1. Update your copy of this repository: `git pull`.
2. In the game's folder, with nothing uncommitted, run the script from this repository:

   ```powershell
   ..\RobloxTemplate\scripts\adopt-slim-template.ps1
   ```

3. Resolve any conflicts it lists (usually `AGENTS.md`, if the game edited it).
4. Run `./scripts/check.ps1`, then `git commit`. To back out instead, run `git merge --abort`.

The script merges without committing. It removes the optional pieces (`UIController`, `AppController`, `GameService`, `GameConfig`, `Spinner`, the `Ping` packet) only where the game never changed or used them, and keeps the rest as the game's own code. It never touches the game's player data schema, `DataService` or their tests, so Cash stays wherever a game has it. It also keeps the game's own `README.md` and `HANDOFF.md`.

## What's inside

- **Lifecycle:** services (server) and controllers (client) with `Init`, `Start` and `Destroy`, started in registry order and shut down in reverse.
- **Player data:** ProfileStore with session locking, a separate Studio datastore, validation that refuses bad data instead of wiping it, and automatic saving.
- **Data replication:** each player's data reaches their client automatically (`DataController:GetData()` and `:Observe(key, callback)`); chosen fields become Player attributes for everyone to see.
- **Purchases:** developer product receipts recorded in the profile and confirmed only after a save, so rewards are never lost or granted twice.
- **Networking:** a buffer-based Packet module with declared argument types checked on the server, and per-packet rate limits.
- **Components:** tag-based behaviour with the Component package.
- **Tests:** Lune tests for pure modules, run by `check.ps1`.
- **Code graph (optional):** a [graphify](https://github.com/Graphify-Labs/graphify) knowledge graph in `graphify-out/` that agents query (`graphify explain`, `affected`, `path`, `query`) instead of reading files one by one. Plain graphify can't parse Luau types or follow Roblox requires, so `scripts/graph.ps1` converts the code with darklua and links requires through Rojo's sourcemap first. Everything runs locally with no AI calls. Open `graphify-out/graph.html` to browse it yourself.

## Credits and licence

- Original boilerplate: [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate). It has **no licence**, so check with its author before publishing this template or a game's source publicly. The `upstream` Git remote points to it.
- `src/shared/Packet` appears to be a modified copy of Suphi Kaner's Packet module (the upstream repo doesn't credit it).
- Packages: [sleitnick](https://github.com/Sleitnick)'s Component, Input, Signal, TableUtil, Trove and WaitFor; [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) by loleris; Promise by evaera.
- Tools: [Rojo](https://rojo.space), [Wally](https://github.com/UpliftGames/wally), [StyLua](https://github.com/JohnnyMorganz/StyLua), [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp), [Lune](https://github.com/lune-org/lune), [darklua](https://github.com/seaofvoices/darklua), [Rokit](https://github.com/rojo-rbx/rokit) and [graphify](https://github.com/Graphify-Labs/graphify).
