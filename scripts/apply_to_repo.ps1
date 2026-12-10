# Historical installer for the 9 Dec 2026 upgrade ZIP only. Do not use for the final release.
# Apply this packaged upgrade to an existing clean Git clone on Windows.
# The script creates a separate local branch; it does NOT push to GitHub.
# Example: powershell -ExecutionPolicy Bypass -File scripts\apply_to_repo.ps1 -RepoPath D:\GitHub\Chronomatron
param(
    [Parameter(Mandatory=$true)][string]$RepoPath,
    [switch]$AllowDifferentBase
)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$target = (Resolve-Path $RepoPath).Path
if (-not (Test-Path (Join-Path $target '.git'))) { throw "Not a Git clone: $target" }
$dirty = & git -C $target status --porcelain
if ($LASTEXITCODE -ne 0) { throw 'Cannot read Git status.' }
if ($dirty) { throw "Repository has uncommitted changes. Commit or stash first.`n$dirty" }
# This package was reviewed against GitHub main AFTER the LFSR and teammate heart merges.
# Refuse to silently overwrite teammate changes introduced after that commit.
$expected = '46f787579e9a90fb57d14913870cbb23e0454647'
$actual = (& git -C $target rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not read Git HEAD.' }
if ($actual -ne $expected -and -not $AllowDifferentBase) {
    throw "This archive was based on $expected but your clone is at $actual.`nReview upstream changes and rerun with -AllowDifferentBase only if you explicitly accept that risk."
}
$branch = 'feature/15s-led-7seg-vivado-refresh'
if ((& git -C $target branch --list $branch)) {
    $branch = $branch + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
}
& git -C $target switch -c $branch
if ($LASTEXITCODE -ne 0) { throw "Cannot create branch $branch; select another branch name first." }
Get-ChildItem $source -Recurse -File -Force | ForEach-Object {
    if ($_.FullName -match '[\\/](?:__pycache__|scoreboard[\\/][^\\/]*\.(?:csv|xlsx))([\\/]|$)') { return }
    $relative = $_.FullName.Substring($source.Length).TrimStart('\','/')
    $destination = Join-Path $target $relative
    New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
    Copy-Item $_.FullName -Destination $destination -Force
}
# Both these files describe the obsolete static-pattern ROM and must not be used.
foreach ($obsolete in @('data/patterns.csv', 'solver/seed_solver.template')) {
    $path = Join-Path $target $obsolete
    if (Test-Path $path) { Remove-Item $path -Force }
}
Write-Host "Upgrade copied into $target on branch $branch" -ForegroundColor Green
Write-Host "Review changes: git diff --stat; git diff; git status"
Write-Host "Run Vivado testbenches and bitstream before committing/pushing."
