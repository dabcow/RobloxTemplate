# Roblox Game Template

A starting point for Roblox games built with AI coding agents: Rojo, strict Luau, safe player data and purchases, typed networking, and one command that checks everything.

Based on [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate), with the fixes listed below.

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

1. Rename the game in `src/shared/Config/GameConfig.luau` and `default.project.json`.
2. Once the game has a place, add `"servePlaceIds": [<placeId>]` to `default.project.json`.
3. Build UI in Studio (with the Roblox Studio MCP if you use an agent) and save the place; UI isn't synced from disk.

## What's inside

- **Lifecycle:** services (server) and controllers (client) with `Init`, `Start` and `Destroy`, started in registry order and shut down in reverse.
- **Player data:** ProfileStore with session locking, a separate Studio datastore, validation that refuses bad data instead of wiping it, and automatic saving.
- **Data replication:** each player's data reaches their client automatically (`DataController:GetData()` and `:Observe(key, callback)`); chosen fields become Player attributes for everyone to see.
- **Purchases:** developer product receipts recorded in the profile and confirmed only after a save, so rewards are never lost or granted twice.
- **Networking:** a buffer-based Packet module with declared argument types checked on the server, and per-packet rate limits.
- **UI:** one `UIController` driving ScreenGuis authored in Studio, surviving respawns.
- **Components:** tag-based behaviour with the Component package.
- **Tests:** Lune tests for pure modules, run by `check.ps1`.
- **Code graph (optional):** a [graphify](https://github.com/Graphify-Labs/graphify) knowledge graph in `graphify-out/` that agents query (`graphify explain`, `affected`, `path`, `query`) instead of reading files one by one. Plain graphify can't parse Luau types or follow Roblox requires, so `scripts/graph.ps1` converts the code with darklua and links requires through Rojo's sourcemap first. Everything runs locally with no AI calls. Open `graphify-out/graph.html` to browse it yourself.

## Changes from upstream

- **No DataStore write per currency change.** `AdjustCash` used to force a save on every call; saves are now left to ProfileStore's autosave, which avoids exhausting the server's write budget.
- **Server enforces packet types.** The server used to accept an unbuffered path that skipped the declared types entirely, plus non-Instance values where Instances were declared. Both are now rejected.
- **Type-checked calls between systems.** Systems require each other directly instead of through an untyped registry, so misspelt methods and wrong argument types fail the check. Circular requires are reported too.
- **Player data replication.** A `DataController` on the client mirrors the player's data (with `PlayerData.Private` and `PlayerData.Public` to control what's sent), replacing the Cash-only attribute.
- **UI respawn handling.** `UIController` no longer changes `ResetOnSpawn` at runtime (which duplicates GUIs on respawn); it rebinds screens when their ScreenGui is replaced and waits for late ScreenGuis instead of disabling them after 15 seconds.
- **Client startup race.** Roblox copies StarterPlayerScripts' children in one at a time, so the client Bootstrap could run before `Registry` existed and crash. It now waits for the game to load and for all its siblings first.
- **Tooling.** Rokit replaces the archived Aftman; Lune tests and a GitHub Actions workflow were added; the Roblox type definitions are pinned to the luau-lsp version; the scripts run in Windows PowerShell and PowerShell 7; `CLAUDE.md` imports `AGENTS.md`.
- **Smaller fixes.** The comments rule allows short "why" comments; Packet's leftover demo static values were removed; the lifecycle checks each system's hooks at startup.

## Credits and licence

- Original boilerplate: [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate). It has **no licence**, so check with its author before publishing this template or a game's source publicly. The `upstream` Git remote points to it.
- `src/shared/Packet` appears to be a modified copy of Suphi Kaner's Packet module (the upstream repo doesn't credit it).
- Packages: [sleitnick](https://github.com/Sleitnick)'s Component, Input, Signal, TableUtil, Trove and WaitFor; [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) by loleris; Promise by evaera.
- Tools: [Rojo](https://rojo.space), [Wally](https://github.com/UpliftGames/wally), [StyLua](https://github.com/JohnnyMorganz/StyLua), [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp), [Lune](https://github.com/lune-org/lune), [darklua](https://github.com/seaofvoices/darklua), [Rokit](https://github.com/rojo-rbx/rokit) and [graphify](https://github.com/Graphify-Labs/graphify).
