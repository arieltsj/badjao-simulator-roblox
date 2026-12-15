# Badjao Simulator (Roblox)

A Filipino street-life simulator on Roblox. The full design is in
[docs/Badjao Simulator - Game Design Document.pdf](docs/).
What's done, what's next and open decisions: [docs/TODO.md](docs/TODO.md).

Code lives in this repo and syncs into Roblox Studio with [Rojo](https://rojo.space).
The map and models are built in Studio itself; Rojo only owns the code folders.

## One-time setup (Windows)
1. Install **Roblox Studio** and sign in.
2. Install **Rokit** (github.com/rojo-rbx/rokit), then restart VS Code completely so the new PATH is picked up.
3. In this folder: `rokit install` (installs Rojo 7.6.1 from `rokit.toml`).
4. Install the Rojo Studio plugin: `rojo plugin install`.
5. Recommended VS Code extensions: **Rojo – Roblox Studio Sync** and **Luau Language Server** (JohnnyMorganz).

## Daily loop
```
rojo serve        # keep running
```
In Studio: Plugins tab > Rojo > Connect. Edit `.luau` files in VS Code; they sync live.

## Saving data in Studio
Without these, playtests use in-memory data that resets each run:
- File > Publish to Roblox.
- File > Game Settings > Security > enable **Studio Access to API Services**.

## Layout
- `src/server` → ServerScriptService.Server (data, purchases, game systems)
- `src/client` → StarterPlayer.StarterPlayerScripts.Client (UI, input)
- `src/shared` → ReplicatedStorage.Shared (config and data both sides read)
