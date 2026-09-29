# Game Boilerplate — agent instructions

## Code style

- Do not add comments that restate what the code does. A short comment is allowed only to explain a non-obvious *why* (a Roblox quirk, a security reason, a deliberate trade-off). Luau directives such as `--!strict` are allowed.
- Keep `--!strict` at the top of every Luau file in `src`. Run `./scripts/check.ps1` before handing off code changes.
- Format with StyLua (tabs, 110 columns, double quotes). Never edit generated `Packages/`, `ServerPackages/`, `build/`, `graphify-out/` or `sourcemap.json`.

### Naming

| Thing | Convention | Example |
| --- | --- | --- |
| Files, modules, folders | PascalCase, matching the returned table | `PurchaseService.luau`, `RateLimit.luau` |
| Services and controllers | PascalCase ending in `Service` or `Controller`; `Name` matches the file | `DataService`, `UIController` |
| Types | PascalCase; export shared ones with `export type` | `PlayerData.Data`, `Types.Screen` |
| Public functions, methods, fields and signals | PascalCase | `DataService:GetData`, `DataService.PlayerLoaded` |
| Private fields | `_camelCase` | `self._trove` |
| Local variables and local functions | camelCase | `local activeSessions`, `local function refresh()` |
| Constants | camelCase locals, or PascalCase keys in a frozen `Config` table | `local maxReceipts = 100`, `GameConfig.Name` |
| Unused parameters | `_` prefix | `_self`, `_player` |
| Packets | PascalCase verb or event name | `Buy`, `RoundStarted` |
| Tags and attributes | PascalCase | `Spinner`, `SpinSpeed`, `DataLoaded` |
| Services and packages | Local named after the service or package | `local Players = game:GetService("Players")`, `local Trove = require(...Trove)` |
| Test files | The module's name plus `.spec.luau`, in `tests/` | `tests/RateLimit.spec.luau` |

- Name things for what they are, not how they are used: `Catalog`, not `ShopHelper`.
- Avoid abbreviations except universally understood ones (`id`, `ui`, `dt`).
- Booleans read as questions: `isOpen`, `hasLoaded`, `StartsOpen`.

## Scope

- This is a generic game boilerplate. Keep it game-agnostic: no genre-specific systems, assets or design decisions unless the user asks. Ask before making material design decisions.
- Explicit user instructions take precedence.

## Finding your way around

`graphify-out/` holds a knowledge graph of the code: every file, function and method, which files require which, and which functions call methods in other files. Use it to orient yourself instead of reading files one by one.

- **Start of a session:** read `graphify-out/GRAPH_REPORT.md`. It lists the main hubs and groups of related files.
- **Look things up** from the project root:
  - `graphify explain "DataService.luau"` or `graphify explain "DataService.GetData()"`: what a file or function contains, requires and is used by.
  - `graphify affected "DataService.GetData()"`: everything that calls it. Run this before changing a function's behaviour or signature.
  - `graphify path "PurchaseService/init.luau" "DataService.luau"`: how two parts connect.
  - `graphify query "how are purchases saved"`: a question in plain words; it also finds the matching AGENTS.md sections.
- Node names: files are labelled by name, with the folder for `init.luau` (`DataService.luau`, `PurchaseService/init.luau`); functions as written (`DataService.GetData()`, `Packet:Fire()`, `load()`); Wally packages by Roblox path (`ReplicatedStorage.Packages.Trove`).
- The graph is a map, not the code: read a file before editing it. Import edges are exact. Cross-file `calls` edges are marked INFERRED because they are matched by method name, so confirm them in the code.
- **Keeping it current:** `./scripts/check.ps1` rebuilds the graph after the tests pass (`./scripts/graph.ps1` does it on its own). **Never run `graphify update .`, `/graphify` or `graphify hook install` in this project:** plain graphify reads Luau with a Lua parser and can't follow Roblox requires, so it would replace the graph with a much worse one. `graph.ps1` converts the code to plain Lua with darklua first, then links requires using Rojo's sourcemap. It makes no AI calls.
- The graph covers `src`, `tests`, `AGENTS.md` and `README.md`. It doesn't cover Wally packages or anything built in Studio (UI, maps); use the Roblox Studio MCP for those.
- graphify is optional. If it isn't installed, `check.ps1` says so and carries on; search the code instead. The user can install it with `uv tool install graphifyy`.

## Setup and checks

Tools are pinned in `rokit.toml`: Rojo, Wally, StyLua, wally-package-types, luau-lsp, Lune and darklua. The only prerequisite is [Rokit](https://github.com/rojo-rbx/rokit); [graphify](https://github.com/Graphify-Labs/graphify) is optional (see Finding your way around).

```powershell
./scripts/install.ps1
rojo serve default.project.json --address 127.0.0.1
```

- `scripts/install.ps1` runs `rokit install`, downloads the Roblox type definitions (`globalTypes.d.luau`, Git-ignored) for the luau-lsp version pinned in `rokit.toml`, runs `wally install`, then `wally-package-types` so package types (such as `Signal.Signal<T...>`) are visible to strict code, and builds the code graph if graphify is installed. Run it on a fresh clone, after changing `wally.toml`, and after changing a version in `rokit.toml`; never run bare `wally install`.
- The scripts work in Windows PowerShell and in PowerShell 7 on macOS and Linux (`pwsh ./scripts/install.ps1`). They find the tools in `~/.rokit/bin` even if Rokit is not on `PATH`; to run `rojo serve` yourself, the user needs `rokit self-install` once so the tools are on `PATH`.
- Connect the Rojo plugin in Studio to `localhost:34873`. Once the game has a place, add `"servePlaceIds": [<placeId>]` to `default.project.json`.
- In Studio, enable **Game Settings > Security > Enable Studio Access to API Services** (the place must be published). Without it (or in an unpublished place), ProfileStore falls back to in-memory mock data: everything works, but data resets when Play stops, and `DataService` warns once. Live servers always have DataStore access.
- In Play, output shows `[Game Boilerplate] Server services ready`, `Client controllers ready` and a Packet round trip. Both Bootstraps set a `Ready` attribute.
- `./scripts/check.ps1` is the one command to run after every change. It formats `src` and `tests` with StyLua, regenerates the sourcemap, runs luau-lsp type and lint analysis on `src`, does a Rojo build, runs the tests, then rebuilds the code graph. Fix every error it reports and rerun it until it passes. `./scripts/check.ps1 -CI` checks formatting instead of rewriting files and skips the graph; GitHub Actions runs it on every push (`.github/workflows/check.yml`).
- `rojo build` output is code-only, not a replacement for the authored place.

## Layout

| Files | Studio destination | Contents |
| --- | --- | --- |
| `src/server` | `ServerScriptService` | `Bootstrap.server.luau`, `Registry.luau`, `Services/`, `Data/`, `Components/` (create when needed) |
| `src/client` | `StarterPlayer.StarterPlayerScripts` | `Bootstrap.client.luau`, `Registry.luau`, `Controllers/`, `Components/` |
| `src/shared` | `ReplicatedStorage` | `Lifecycle`, `Packet/`, `Packets`, `Config/`, `Data/`, `Utils/` |
| `Packages` | `ReplicatedStorage.Packages` | Generated Wally dependencies |
| `ServerPackages` | `ServerScriptService.ServerPackages` | Generated server-only Wally dependencies |
| `tests` | Not synced | Lune tests for pure modules (see Testing) |
| `graphify-out` | Not synced | Generated, Git-ignored code graph (see Finding your way around) |

- Edit code on disk; Rojo syncs it. Code lives directly in the service roots, with no Client/Server/Shared wrapper folders.
- Rojo owns mapped folders. Unknown children at service roots are preserved. Workspace, lighting, GUI and other art are edited and saved in Studio, not on disk.
- Server-only code (secrets, rules, data handling) belongs in `src/server`. Everything in `src/shared` is visible to clients.
- Put tunable constants in `src/shared/Config` as frozen tables, or in server modules if clients must not see them.
- Put pure logic in plain modules (such as `src/server/Data`) with no service dependencies, and test it (see Testing).
- Keep `src/shared` tidy: its root holds only the framework (`Lifecycle`, `Packet`, `Packets`) and folders. `src/shared/Data/PlayerData.luau` is the player data schema, shared so the client gets its types. Reusable, game-agnostic helpers used by more than one system go in `src/shared/Utils` (such as `Utils/RateLimit`), one module per helper. Server-only helpers go in `src/server/Utils`. Helpers used by a single system stay inside that system's folder.

## Systems

A system is a service (server) or controller (client): a ModuleScript table run by `src/shared/Lifecycle.luau`.

- **Services** own state, validation and game rules. Never trust the client: validate every request on the server.
- **Controllers** own input, camera, UI and presentation. They request changes from services; they never decide outcomes.

### When to make a new system

Make a new service when a feature has all of:

- its own state that other code should change only through its methods (a shop's stock, a round's timer, a player's inventory),
- its own lifetime: connections, per-player setup and cleanup, or timers,
- its own requests from clients.

On the client, all UI belongs to one `UIController`, with one child module per screen (see UI below). Make a separate controller only for non-UI client behaviour with its own state and per-frame work: `CameraController`, `VehicleController`, `PlacementController`. Screens use those controllers by requiring them.

Do not make a system for:

- part of an existing feature: add a child module to that system instead (see below),
- behaviour attached to tagged instances: use a component,
- constants: use `src/shared/Config`,
- stateless helpers: use a plain module next to the code that uses it, or in `src/shared/Utils` if several systems need it.

If a system's methods start being about two unrelated things, or other systems keep reaching into its data, split it into two systems.

### Structuring a system across files

Keep each system's concerns in separate files. Once a system has more than one concern (or its file passes about 300 lines), turn it into a folder. Rojo maps a folder containing `init.luau` to a single ModuleScript with the other files as its children, so `require(script.Parent.ShopService)` does not change.

```text
src/server/Services/ShopService/
	init.luau
	Catalog.luau
	Purchasing.luau
	Types.luau
src/client/Controllers/CameraController/
	init.luau
	Modes.luau
	Smoothing.luau
```

| File | Role |
| --- | --- |
| `init.luau` | The only file with `Name`, `Init`, `Start` and `Destroy`, and the only one in `Registry.luau`. Owns the system's state, connections and packet handlers, and routes each request to a child module. |
| Child modules (`Catalog`, `Purchasing`, `Modes`, ...) | One concern each. Plain modules: no lifecycle, no connections or state at module level, never registered. They receive the player and state as arguments and may require other systems. |
| `Types.luau` | Types shared between the system's files. |

- Only `init.luau` wires children together. Children may require `Types`, pure siblings such as `Catalog`, and other systems, but never their own `init.luau` and never in a cycle.
- Split by responsibility, not by line count: data lookup, validation and mutation, networking, and presentation belong in different files.
- Non-UI controllers follow the same pattern, for example `CameraController/init.luau` with `Modes.luau` and `Smoothing.luau`.

```lua
--!strict

local Catalog = require(script.Parent.Catalog)
local DataService = require(script.Parent.Parent.DataService)

local Purchasing = {}

function Purchasing.Buy(player: Player, itemId: string): boolean
	local item = Catalog.Get(itemId)
	if not item then
		return false
	end
	return DataService:AdjustCash(player, -item.Price)
end

return Purchasing
```

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local Purchasing = require(script.Purchasing)

local ShopService = { Name = "ShopService" }

function ShopService.Start(_self: any)
	Packets.Buy.OnServerInvoke = function(player: Player, itemId: string)
		return Purchasing.Buy(player, itemId)
	end
end

function ShopService.Destroy(_self: any)
	Packets.Buy.OnServerInvoke = nil
end

return ShopService
```

### UI

`UIController` (`src/client/Controllers/UIController`) owns every screen. It ships with no screens; its `modules` table is empty.

**Build UI in Studio, not in code.** Prefer ScreenGuis authored in StarterGui, with code finding and driving them. Only create UI in code (`Instance.new`, React or similar) if the user says they prefer that.

- Use the Roblox Studio MCP tools to create and edit UI in StarterGui: inspect the existing tree, add ScreenGuis and elements, and take screenshots to check the result.
- If no Roblox Studio MCP is connected, do not fall back to building UI in code. Tell the user to set it up using https://create.roblox.com/docs/studio/mcp, and continue with the code side (the screen module) meanwhile.
- UI in StarterGui is saved in the place file, not on disk; Rojo does not sync it. Remind the user to save the place after UI changes.
- Set `ResetOnSpawn` to false on each screen's ScreenGui in StarterGui (in Studio), so the screen keeps its state when the character respawns. Never change `ResetOnSpawn` from code: changing it on the PlayerGui copy makes Roblox add a second copy on the next respawn.

```text
src/client/Controllers/UIController/
	init.luau
	Types.luau
	Screens/
		<Name>.luau
```

- **Adding a screen:**
  1. Create a ScreenGui in StarterGui named after the screen, with `ResetOnSpawn` off.
  2. Add `Screens/<Name>.luau` using the template below.
  3. Add `<Name> = require(script.Screens.<Name>)` to the `modules` table in `init.luau`.
- **What `init.luau` does:**
  - Creates each screen as soon as a ScreenGui with its name appears in PlayerGui (Roblox copies it from StarterGui when the character first spawns). There is no timeout; if it hasn't appeared after 15 seconds, it warns with the name it expects.
  - If the ScreenGui is replaced (a respawn with `ResetOnSpawn` on), it destroys the old screen object and creates a new one for the new copy.
  - Tracks which screens are open, closes other modals when a modal opens, and destroys everything in `Destroy`.
- **API for other systems:** `UIController:Open(name)`, `UIController:Close(name)` and `UIController:IsOpen(name)`. Opening a screen that has not appeared yet does nothing.
- **Screen contract** (`Types.luau`):
  - A screen module returns `{ new = function(context, gui): Screen }`.
  - The screen object has `Modal`, `StartsOpen`, `Open`, `Close` and `Destroy`.
  - Non-modal screens (HUD, notifications) can be open together. Opening a modal screen (shop, settings) closes other modals.
  - Screens may hold state because they are created objects. They own their connections through a Trove and clean them up in `Destroy`.
- **What screens receive:** `context.Open` and `context.Close`. Screens never require each other; open another screen through `context.Open`. They use controllers by requiring them: from `Screens/<Name>.luau` that is `require(script.Parent.Parent.Parent.DataController)`.
- **What screens may do:** send requests through `Packets` and display data from `DataController` or replicated attributes. They never decide outcomes.
- **Finding elements:** look up authored elements by name inside `gui` and check their class (`IsA`) before use, so a renamed element fails visibly rather than erroring.
- **Complex client logic** such as a placement preview goes in its own controller, which the screen requires.

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Trove = require(ReplicatedStorage.Packages.Trove)
local DataController = require(script.Parent.Parent.Parent.DataController)
local Types = require(script.Parent.Parent.Types)

local Hud = {}

function Hud.new(_context: Types.Context, gui: ScreenGui): Types.Screen
	local trove = Trove.new()

	trove:Add(DataController:Observe("Cash", function(cash: number?)
		local label = gui:FindFirstChild("Cash", true)
		if label and label:IsA("TextLabel") then
			label.Text = if cash then string.format("%d", cash) else "..."
		end
	end))

	return {
		Modal = false,
		StartsOpen = true,
		Open = function(_self: Types.Screen)
			gui.Enabled = true
		end,
		Close = function(_self: Types.Screen)
			gui.Enabled = false
		end,
		Destroy = function(_self: Types.Screen)
			trove:Destroy()
		end,
	}
end

return Hud
```

### Adding a system

1. Create `src/server/Services/NameService.luau` or `src/client/Controllers/NameController.luau`.
2. Return a table with a unique `Name` matching the file name, and optional `Init`, `Start` and `Destroy`. Don't annotate the table with a type (`local X: Lifecycle.System = ...`): strict mode would then reject any public method you add.
3. Add a `require` to that side's `Registry.luau`, after every system it depends on.

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Packets = require(ReplicatedStorage.Packets)
local DataService = require(script.Parent.DataService)

local ExampleService = { Name = "ExampleService" }

function ExampleService.Start(_self: any)
	Packets.GetCash.OnServerInvoke = function(player: Player)
		local data = DataService:GetData(player)
		return if data then data.Cash else 0
	end
end

function ExampleService.Destroy(_self: any)
	Packets.GetCash.OnServerInvoke = nil
end

return ExampleService
```

The matching packet in `Packets.luau` would be `GetCash = Packet("GetCash"):Response(Packet.NumberF64):RateLimit(5, 1)`, and a controller calls it with `local cash = Packets.GetCash:Fire()`. (For the player's own data, prefer `DataController`, which already has it.)

### Lifecycle rules

- Order: every system's `Init` runs in registry order, then every `Start` in registry order. Startup happens once per session; there is no hot reload.
- `Init(self)` sets up local state only. Do not call other systems here: they may not be initialised yet. Most systems don't need `Init`.
- `Start(self)` connects events, binds packets and begins work. Other systems are safe to call from here on.
- Hooks must return promptly. Never yield or run permanent loops inside them; use `task.spawn` or connections instead.
- `Destroy(self)` disconnects connections, destroys instances and cancels owned threads. It must tolerate a partially completed `Init` and being called when `Start` never ran.
- Module loading must have no side effects: no connections, instances or yields at require time.
- At startup the lifecycle checks that every system has a non-empty `Name` and that `Init`, `Start` and `Destroy` are functions if present. Errors in `Init`/`Start` are reported as `[System.Phase]`; the lifecycle then destroys initialised systems in reverse order and stops startup. Duplicate names and repeated starts are rejected.
- The server calls `Destroy` through `BindToClose`; the client bootstrap does so when destroyed. Both bootstraps set a `Ready` attribute once startup succeeds.

### Using other systems

- Require other systems directly: `local DataService = require(script.Parent.DataService)` from a service, `require(script.Parent.Parent.DataService)` from a folder system's child module, `require(script.Parent.Parent.Parent.DataController)` from a UI screen. The module table is the running system, so every call is type-checked: a misspelt method or a wrong argument type fails `check.ps1`.
- Call other systems only from `Start` onwards (and from handlers and callbacks), never at require time or in `Init`.
- Registry order still matters: list each system after the systems it depends on, so they start first.
- Dependencies must point one way. A require cycle fails `check.ps1` ("Cyclic module dependency") and errors in Roblox. If two systems need each other, give one a `Signal` (`ReplicatedStorage.Packages.Signal`) that the other connects to in `Start`, as `DataService.PlayerLoaded` does.
- Servers can't require client code, and clients can't require server code. Share types and constants through `src/shared`.
- Clean up with Trove (`ReplicatedStorage.Packages.Trove`), as `DataService` and `DataController` do. Use `trove:Connect(signal, fn)` for Roblox signals and `trove:Add(signal:Connect(fn))` for Signal-package signals, including Packet's `OnServerEvent`/`OnClientEvent` (`trove:Connect` doesn't type-check with those).

### Components

Use a component for behaviour attached to many tagged instances (doors, pickups, hazards, spinners). Use a system for game-wide state. Components use the Component package and CollectionService tags.

- Put client components in `src/client/Components` and server components in `src/server/Components`. Add the module's `require` to the `factories` list in `ComponentController` or `ComponentService`.
- A component module returns a factory `function()` that creates and returns the class. The loader calls it in `Start`, so requiring the module has no side effects. Components use systems by requiring them at the top of the module.
- Cast the class to `any` and type `self` explicitly, because the package's inferred types do not work in strict mode. `src/client/Components/Spinner.luau` is the example: tag a part `Spinner` and optionally set a `SpinSpeed` attribute (degrees per second).
- Use `Construct` for setup, `Start` for connections, `Stop` for cleanup, and `HeartbeatUpdate`/`RenderSteppedUpdate` for per-frame work. Components start only under `workspace` and `Players` unless `Ancestors` is given.
- Server components own authoritative behaviour; client components are presentation only. Destroying the class stops tag tracking but does not stop already running instances, so it is suitable only at shutdown.

```lua
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Component = require(ReplicatedStorage.Packages.Component)

type Door = { Instance: Instance }

return function()
	local Door = Component.new({ Tag = "Door" }) :: any

	function Door.Start(self: Door) end

	function Door.Stop(self: Door) end

	return Door
end
```

### Packages

Shared packages are in `ReplicatedStorage.Packages`; server-only ones in `ServerScriptService.ServerPackages`. Add new ones to `wally.toml` and run `scripts/install.ps1`. Commit `wally.toml` and `wally.lock`.

| Package | Use it for |
| --- | --- |
| `Trove` | Cleaning up connections, instances and threads owned by a system, screen or component. |
| `Signal` | Custom events between systems. Also used by Packet for `OnServerEvent`/`OnClientEvent`. Prefer `Fire`; Packet uses `FireDeferred`. |
| `Component` | Tag-driven behaviour; see Components. |
| `Input` | Client input: `Input.Keyboard.new()`, `Input.Mouse.new()`, `Input.Gamepad.new()`, `Input.Touch.new()`, and `Input.PreferredInput.observe(callback)` to adapt UI to the current device. Create them in a controller's `Start` and `Destroy` them in `Destroy`. |
| `WaitFor` | Waiting for authored instances with a timeout, such as `WaitFor.Child(parent, "Name", 15)`. It returns a Promise: use `:andThen`/`:catch`, and on failure `warn` with the full path and leave that feature disabled rather than hanging. |
| `TableUtil` | Table helpers (`Copy`, `Sync`, `Reconcile`, `Map`, `Filter`, `Keys`, `Values`, ...). Use it instead of rewriting common helpers. |
| `ProfileStore` | Server only, used by `DataService` alone. |

Promise, Symbol and Signal also arrive as dependencies of Component and WaitFor. Do not add packages that duplicate these or Packet (no Comm, Net, TypedRemote, Janitor, Knit, ReplicaService or Charm) without the user's agreement.

### Networking

- Define every Packet channel in `src/shared/Packets.luau`. The server errors if a packet is defined after the first frame.
- `Packet(name, ...types)` declares an event; `:Response(...types)` makes it a request with a 10-second default timeout. Raise `ResponseTimeout` for anything that waits on a save.
- Services bind `OnServerEvent`/`OnServerInvoke` in `Start` and clear them in `Destroy`.
- **What the server can trust:** Packet decodes every client message using the declared types, so each argument arrives as its declared type (a `Packet.String` argument is always a string). The values are still chosen by the client: check numbers for NaN, infinity and range, check string lengths and that IDs exist, and expect `Packet.Instance`, `Packet.EnumItem` and `Static` arguments to be nil. Never set `Packet.Settings.UseBuffers` to false: the unbuffered path skips type checks, so the server drops it.
- Don't declare `Packet.Any` arguments on packets the client sends: `Any` accepts any shape. Use it only for data the server sends, such as `PlayerDataLoaded`.
- Rate limit every packet the client sends to the server by chaining `:RateLimit(count, window)`, allowing `count` calls per `window` seconds per player: `Buy = Packet("Buy", Packet.String):Response(Packet.Boolean8):RateLimit(5, 1)`. The server drops excess calls before they reach handlers (warning in Studio). A dropped request gets no reply, so the client's `Fire` returns `ResponseTimeoutValue` after `ResponseTimeout`; debounce buttons on the client so normal use never hits the limit. Packets only the server fires (such as `PlayerDataChanged`) need no rate limit, because nothing on the server listens to them.
- For limits that are not per packet (per action, per target, shared across packets), use `Utils/RateLimit` directly: `local limiter = RateLimit.new(3, 10)`, then `limiter:Allow(player)`. Call `limiter:Remove(player)` when the player leaves.
- Prefer Packet over RemoteEvents and RemoteFunctions. Player data reaches its owner automatically (see Player data); use player attributes for simple values every client should see.

### Player data

- **Schema:** `src/shared/Data/PlayerData.luau` holds the `Data` type, `Template`, `Validate`, `Migrate`, `Private` and `Public`. When adding a field, update `Data`, `Template` and `Validate` together, and add it to `Private` or `Public` if needed. Add an explicit migration before changing `SchemaVersion`. Never reset progress for invalid data.
- Only `DataService` touches ProfileStore.
- **Reading on the server:** `DataService:GetData(player)` returns the live data table, or nil if it isn't loaded. Check for nil in every handler, and never keep the table across a yield.
- **Changing:** use `DataService:Update(player, function(data) ... end)`, which returns false if the data isn't loaded. The change is sent to the client straight away, so it arrives before any reply you send afterwards. Use `DataService:AdjustCash(player, amount)` for cash. The callback must not yield. Changes made directly to the `GetData` table are also sent, within 0.1 seconds, but may arrive after a reply sent in the same frame.
- **Saving is automatic:** ProfileStore saves every 5 minutes and when the player leaves or the server shuts down. Don't save after each change: every save is a DataStore write, and a server only gets about 60 + 10 × players writes per minute. Call `DataService:RequestSave(player)` only after rare, valuable events (a trade, a large reward), never per action. Purchases handle their own saving.
- **What the client sees:** every top-level field is sent to its own player, except fields listed in `PlayerData.Private` (use it for secrets such as anti-cheat flags). Private fields are nil on the client even though the `Data` type lists them. Fields listed in `PlayerData.Public` are also copied to Player attributes, so every client can see them (leaderboards, name tags); they must be numbers, strings or booleans.
- **On the client:** `DataController:GetData()` returns a frozen copy of the player's data, or nil until it arrives. `DataController:Observe("Cash", function(value, previous) ... end)` calls back right away if the data has arrived and again on every change; it returns a function that disconnects, which you can pass to `trove:Add`. `DataController.Changed` fires `(key, value, previous)` for every change. Never modify client data (it is frozen and will error); ask the server through a packet.
- For per-player setup, connect to `DataService.PlayerLoaded(player, data)` in `Start`, not `Players.PlayerAdded` (which fires before data exists). Loading always yields, so every service that connects in `Start` sees every player, including those already in the server.
- For per-player cleanup, connect to `DataService.PlayerReleasing(player, data)`. It fires just before the session is saved and released, on leave and on shutdown. Write final state into `data` there, without yielding. `DataService` is registered first, so it is destroyed last; do not disconnect `PlayerLoaded`/`PlayerReleasing` connections in your own `Destroy`, or the shutdown release will miss you.
- The server sets the `DataLoaded` attribute on each player once their data has loaded.

### Purchases

`PurchaseService` owns `MarketplaceService.ProcessReceipt`. Nothing else may set it; Roblox allows only one handler.

- **Adding a developer product:** add `[productId] = function(player): boolean` to `src/server/Services/PurchaseService/Products.luau`, requiring what the grant needs at the top of that file (`local DataService = require(script.Parent.Parent.DataService)`). Return `true` once the reward is granted, `false` to have Roblox retry later.
- **Grants change only the player's profile data** (through `DataService`), such as `DataService:AdjustCash(player, 500)`. The receipt ID is recorded in the same profile (`Receipts`), and the purchase is confirmed only after one save contains both, so a crash cannot grant twice or lose a paid reward. Rewards outside the profile (server-wide effects) are not protected this way; ask the user before adding them.
- Grants must not yield, prompt or wait on the player: the receipt is recorded right after the grant returns, and a yield would let a save capture the reward without it. If the player has left or their data is not loaded, the purchase stays pending and Roblox retries it when they next join.
- Prompt purchases from the client with `MarketplaceService:PromptProductPurchase(player, productId)`; never grant from a client request.
- Game passes are not receipts: check ownership with `MarketplaceService:UserOwnsGamePassAsync` on the server (and on `PromptGamePassPurchaseFinished`), not in `Products`.
- The last 100 receipt IDs are kept per player.

## Testing

`check.ps1` runs every `tests/*.spec.luau` file with Lune (`lune run tests/run.luau`), outside Roblox.

- Test pure modules: ones that use no Roblox services or instances at require time, such as `Lifecycle`, `Utils/RateLimit`, `Data/PlayerData`, `Data/Replication` and `Data/DataSessions`. Keep game rules and calculations in pure modules so they can be tested; test services and UI by playing in Studio.
- When you add or change a pure module, add or update its spec in the same change.
- Specs require modules by their Roblox path, as game code does: `require(game.ReplicatedStorage.Utils.RateLimit)` or `require(game:GetService("ServerScriptService").Data.Replication)`. The test loader maps folders using `default.project.json`, so `script.Parent` requires and Wally packages work too. `game:GetService` for any other service errors, which means the module isn't pure.
- Specs get these globals: `test(name, fn)`, `expect(value)` with `.toBe(expected)`, `.toEqual(expected)` (deep), `.toBeNil()` and `.toThrow(substring?)`, `setClock(seconds)` to fake `os.clock` (reset before each test), and `task`.
- Build stand-ins for Roblox objects as plain tables, such as a player with `UserId`, `SetAttribute` and `Kick` (see `tests/DataSessions.spec.luau`).

```lua
local RateLimit = require(game.ReplicatedStorage.Utils.RateLimit)

test("allows count calls, then blocks", function()
	setClock(100)
	local limiter = RateLimit.new(2, 1)
	expect(limiter:Allow("player")).toBe(true)
	expect(limiter:Allow("player")).toBe(true)
	expect(limiter:Allow("player")).toBe(false)
end)
```
