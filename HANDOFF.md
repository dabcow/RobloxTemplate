# Handoff — Roblox Game Template

The shared starting point for every game in `RobloxProjects`: Rojo, strict Luau, ProfileStore player data, safe purchases, a typed Packet networking layer, Lune tests, an optional graphify code graph, and one `check.ps1` command. It is a fixed-up fork of [frrazer/roblox-game-boilerplate](https://github.com/frrazer/roblox-game-boilerplate). It is not a game and has no Roblox place.

The game repos use it as their `template` Git remote: HFA, LegendaryClawSimulator, AvengersPit (SKYBREAK) and TTD (TITAN Tower Defense). PartyGames was copied from it as a one-off initial commit.

## 1. Snapshot (as of 2026-10-09)

| | |
| --- | --- |
| Branch | `main` at `f844f2a` "Make code graph failures a warning instead of failing checks" (29 Sep 2026) |
| Remotes | `origin` = github.com/dabcow/RobloxTemplate (private; not marked as a GitHub template repo). `upstream` = frrazer/roblox-game-boilerplate |
| Pushed? | Yes. `main` matches `origin/main`, and the last GitHub "Check" run on `f844f2a` passed |
| Local-only state | None. No stashes, no other branches, no uncommitted changes (apart from this file) |

## 2. Before leaving this machine

Nothing is at risk; everything is on GitHub. To take this file with you:

```powershell
git add HANDOFF.md; git commit -m "Add machine handoff notes"; git push
```

**Never push game code to this repo.** Game repos have it as `template`; push those to their own `origin`.

## 3. Setting up the new machine

These steps cover every project in `RobloxProjects`.

1. Install Git and get access to the private `dabcow` GitHub repos (GitHub CLI `gh auth login`, or a credential manager).
2. Install Roblox Studio and the [Rojo plugin](https://rojo.space/docs/v7/getting-started/installation/) (Rojo 7.7.0 to match `rokit.toml`).
3. Install [Rokit](https://github.com/rojo-rbx/rokit) and run `rokit self-install` once so `rojo`, `wally` and the rest are on `PATH`.
4. Optional: install [uv](https://docs.astral.sh/uv/) and then graphify (`uv tool install graphifyy`) for the code graph. The scripts also look in `~/.local/bin`.
5. Optional: set up the [Roblox Studio MCP](https://create.roblox.com/docs/studio/mcp) so agents can build UI in Studio, as AGENTS.md expects.
6. Clone and install:

```powershell
git clone https://github.com/dabcow/RobloxTemplate.git
cd RobloxTemplate
./scripts/install.ps1   # rokit install, type defs, wally install, package types, code graph
./scripts/check.ps1     # format, type-check, build, tests, graph
```

`install.ps1` regenerates everything gitignored: `Packages/`, `ServerPackages/`, `globalTypes.d.luau`, `sourcemap.json`, `graphify-out/` and `build/`. The scripts run in Windows PowerShell 5.1 and in PowerShell 7 (`pwsh`) on macOS and Linux.

## 4. Where work stopped & next steps

The template is stable. The last work (25–29 Sep 2026) fixed data saving, packet type enforcement, typed calls between systems, data replication and UI respawns; added Lune tests and CI; moved from Aftman to Rokit; and added the graphify code graph. [README.md](README.md) "Changes from upstream" lists the details.

Things the games added that might belong back in the template (check the games before porting anything):

- `selene.toml` and a pinned `selene` in `rokit.toml` (HFA, uncommitted there).
- A `src/first` → ReplicatedFirst mapping (AvengersPit, TTD).
- A `scripts/smoke.ps1` runner that plays code outside Roblox (PartyGames branch).

To pull template fixes into a game: `git fetch template` in the game repo, then merge or cherry-pick `template/main`.

## 5. Document map

| Doc | Read when |
| --- | --- |
| [README.md](README.md) | Quick start, what's inside, how this differs from upstream, credits |
| [AGENTS.md](AGENTS.md) | Before changing code: style, layout, systems, UI, networking, player data, purchases, tests |
| [.github/workflows/check.yml](.github/workflows/check.yml) | What CI runs (`install.ps1`, then `check.ps1 -CI`) |

## 6. Gotchas

- **Licence:** upstream has **no licence**. Check with its author before publishing this template or any game's source publicly.
- **Keep it game-agnostic.** AGENTS.md "Scope" forbids genre-specific systems here.
- **Never run plain `graphify update .`** in this repo or any game. It can't follow Roblox requires and would overwrite the graph with a worse one. Use `./scripts/graph.ps1` (or `check.ps1`).
- Every project serves Rojo on port **34873** except TTD (**34874**). Only one project can serve on a port at a time.
- `check.ps1` without `-CI` **rewrites files** (StyLua formatting). Run it on a clean tree when you want to see what it changed.
- Line endings: [.gitattributes](.gitattributes) normalises text files. A fresh clone may show CRLF/LF-only differences against older copies; ignore them.
