# Hardpoint

Roblox mech combat game (repo name: MechaTycoon). Code lives in this repo and syncs to Studio with Rojo.

Design specs (Spanish) are in [`docs/`](docs/README.md); rules for Claude Code are in [`CLAUDE.md`](CLAUDE.md).

## Toolchain

Tools are pinned in `rokit.toml` (Rojo, Wally, Selene, StyLua, luau-lsp, Lune). On a new PC:

```powershell
rokit install
```

| Task | Command |
|---|---|
| Sync to Studio | `rojo serve` (then connect from the Rojo plugin) |
| Install packages | `wally install` |
| All checks (format, lint, types) | `./scripts/check.ps1` |
| Auto-format then check | `./scripts/check.ps1 -Fix` |

Layout: `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts, `src/shared` → ReplicatedStorage. Wally packages go to `Packages/` (shared) and `ServerPackages/` (server only).

Code is `--!strict` by default (`.luaurc`).
