# Runs every Lune spec (tests/**/*.spec.luau). Each spec exits non-zero if a case fails.
# Usage (from the repo root):  ./scripts/test.ps1
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

$specs = Get-ChildItem -Path tests -Recurse -Filter *.spec.luau | Sort-Object FullName
if (-not $specs) { Write-Host "No specs found in tests/" -ForegroundColor Yellow; exit 0 }

$failed = @()
foreach ($spec in $specs) {
	$rel = Resolve-Path -Relative $spec.FullName
	Write-Host "== $rel"
	lune run $spec.FullName
	if ($LASTEXITCODE) { $failed += $rel }
}

if ($failed.Count) { Write-Host "FAILED: $($failed -join ', ')" -ForegroundColor Red; exit 1 }
Write-Host "All $($specs.Count) spec file(s) passed" -ForegroundColor Green
