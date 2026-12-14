# Runs every static check on the project: format, lint and type check.
# Usage (from the repo root):  ./scripts/check.ps1        -> check only
#                              ./scripts/check.ps1 -Fix   -> also auto-format with StyLua
param([switch]$Fix)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
$failed = @()

# Regenerating outputs that `rojo serve` watches (Packages/, src/shared/Net) crashes Rojo,
# so locally they are only rebuilt when their input is newer. CI always rebuilds.
function Test-Stale([string]$source, [string]$output) {
	if ($env:CI -eq "true" -or -not (Test-Path $output)) { return $true }
	return (Get-Item $source).LastWriteTime -gt (Get-Item $output).LastWriteTime
}

# Wally packages (folders must exist so Rojo can map them, even with no deps yet)
if ((Select-String -Path wally.toml -Pattern '^\s*\w+\s*=\s*".+/.+@' -Quiet) -and ((Test-Stale wally.toml Packages) -or (Test-Stale wally.lock Packages))) { wally install; if ($LASTEXITCODE) { $failed += "wally" } }
foreach ($d in "Packages", "ServerPackages") { if (-not (Test-Path $d)) { New-Item -ItemType Directory $d | Out-Null } }

# Roblox type definitions for luau-lsp CLI (VS Code extension downloads its own)
$defs = ".luau-defs/globalTypes.d.luau"
if (-not (Test-Path $defs)) {
	New-Item -ItemType Directory -Force .luau-defs | Out-Null
	Invoke-WebRequest "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau" -OutFile $defs
}

# Blink: network/game.blink -> src/shared/Net (generated, never edit by hand)
if (Test-Stale network/game.blink src/shared/Net/Client.luau) { Write-Host "== blink"; blink network/game.blink --yes --quiet; if ($LASTEXITCODE) { $failed += "blink" } }

Write-Host "== rojo sourcemap"; rojo sourcemap default.project.json --output sourcemap.json --include-non-scripts; if ($LASTEXITCODE) { $failed += "rojo" }
if ($Fix) { Write-Host "== stylua (fix)"; stylua src tests } else { Write-Host "== stylua --check"; stylua --check src tests }; if ($LASTEXITCODE) { $failed += "stylua" }
Write-Host "== selene"; selene src; if ($LASTEXITCODE) { $failed += "selene" }
# src/shared/Net is Blink output: generated, never edited, so its diagnostics are not ours.
Write-Host "== luau-lsp analyze"
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$defs" --base-luaurc .luaurc --ignore "Packages/**" --ignore "ServerPackages/**" --ignore "src/shared/Net/**" src
if ($LASTEXITCODE) { $failed += "luau-lsp" }

if ($failed.Count) { Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "All checks passed" -ForegroundColor Green
