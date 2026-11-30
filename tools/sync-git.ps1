[CmdletBinding()]
param(
    [string]$Branch = 'main',
    [switch]$Tags
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $root

$dirty = git status --porcelain
if ($dirty) {
    throw "Working tree is not clean. Commit first, then run this script."
}

Write-Host "Pushing $Branch to Gitea + GitHub (origin has both push URLs)..."
git push origin $Branch
if ($LASTEXITCODE -ne 0) { throw 'git push origin failed' }

if ($Tags) {
    git push origin --tags
    if ($LASTEXITCODE -ne 0) { throw 'git push origin --tags failed' }
}

git fetch origin $Branch
git fetch github $Branch
$local = (git rev-parse HEAD).Trim()
$gitea = (git rev-parse "origin/$Branch").Trim()
$github = (git rev-parse "github/$Branch").Trim()

if ($local -ne $gitea -or $local -ne $github) {
    throw "Git sync mismatch: local=$local gitea=$gitea github=$github"
}

Write-Host "Git sync verified: $local on Gitea and GitHub."
