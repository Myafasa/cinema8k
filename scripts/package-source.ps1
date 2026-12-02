$ErrorActionPreference = "Stop"

Set-Location (Join-Path $PSScriptRoot "..")
$archive = Join-Path (Get-Location) "cinema-source.tar.gz"

if (Test-Path -LiteralPath $archive) {
  Remove-Item -LiteralPath $archive
}

$entries = @(
  "AGENTS.md", "Dockerfile", "README.md", "eslint.config.mjs", "next.config.ts",
  "package.json", "package-lock.json", "tsconfig.json", ".dockerignore", ".gitignore",
  ".env.example", "src", "public", "prisma", "worker", "deploy", "scripts"
)
$exclude = @(
  "--exclude=.git", "--exclude=node_modules", "--exclude=.next", "--exclude=worker-dist",
  "--exclude=*.tar", "--exclude=*.tar.gz", "--exclude=*.tgz", "--exclude=.env",
  "--exclude=deploy/node1/cloudflared.env", "--exclude=deploy/node1/cloudflared/config.yml",
  "--exclude=deploy/node1/cloudflared/credentials.json"
)

& tar.exe @exclude -czf $archive @entries
if ($LASTEXITCODE -ne 0) {
  Remove-Item -LiteralPath $archive -ErrorAction SilentlyContinue
  throw "tar.exe failed with exit code $LASTEXITCODE"
}

Write-Host "Source archive created: $archive"
Write-Host ("Archive size: {0:N1} MB" -f ((Get-Item -LiteralPath $archive).Length / 1MB))
