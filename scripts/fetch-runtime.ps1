$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$binDir = Join-Path $root "payload\bin"
$luaDir = Join-Path $root "payload\lua"
New-Item -ItemType Directory -Force -Path $binDir, $luaDir | Out-Null

# Официальный релиз Flowseal 2.0.0 (ядро zapret2 / winws2)
$version = "2.0.0"
$zipUrl = "https://github.com/Flowseal/zapret-discord-youtube/releases/download/$version/zapret-discord-youtube-$version.zip"
$expectedSha = "d684dd566ff286a4c4fc5615e06455058859f01e98142e2853468a9509ac3d70"

$tmpZip = Join-Path $env:TEMP ("zapret-fs-" + [guid]::NewGuid().ToString("N") + ".zip")
$tmpDir = Join-Path $env:TEMP ("zapret-fs-" + [guid]::NewGuid().ToString("N"))

Write-Host "[INFO] Downloading Flowseal zapret-discord-youtube $version..."
Invoke-WebRequest -Uri $zipUrl -OutFile $tmpZip -UseBasicParsing

$sha = (Get-FileHash -Path $tmpZip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($sha -ne $expectedSha) {
  Remove-Item $tmpZip -Force -ErrorAction SilentlyContinue
  throw "SHA256 mismatch for Flowseal zip. Got $sha expected $expectedSha"
}

New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null
Expand-Archive -LiteralPath $tmpZip -DestinationPath $tmpDir -Force

$extracted = Get-ChildItem -LiteralPath $tmpDir -Directory | Select-Object -First 1
if (-not $extracted) { $extractedRoot = $tmpDir } else { $extractedRoot = $extracted.FullName }

$srcBin = Join-Path $extractedRoot "bin"
$srcLua = Join-Path $extractedRoot "lua"
if (-not (Test-Path (Join-Path $srcBin "winws2.exe"))) {
  throw "В архиве Flowseal нет bin\winws2.exe"
}
if (-not (Test-Path (Join-Path $srcLua "blobs.lua"))) {
  throw "В архиве Flowseal нет lua\blobs.lua"
}

Get-ChildItem -LiteralPath $srcBin -File | ForEach-Object {
  Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $binDir $_.Name) -Force
  Write-Host ("  [bin] " + $_.Name)
}
Get-ChildItem -LiteralPath $srcLua -File | ForEach-Object {
  Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $luaDir $_.Name) -Force
  Write-Host ("  [lua] " + $_.Name)
}

# Старое ядро больше не используется
$oldWinws = Join-Path $binDir "winws.exe"
if (Test-Path $oldWinws) { Remove-Item $oldWinws -Force -ErrorAction SilentlyContinue }

$required = @(
  "winws2.exe", "cygwin1.dll", "WinDivert.dll", "WinDivert64.sys",
  "ACTIVE_DISCORD_UDP.bin", "quic_initial_www_google_com.bin",
  "tls_clienthello_www_google_com.bin"
)
foreach ($name in $required) {
  $path = Join-Path $binDir $name
  if (-not (Test-Path $path) -or (Get-Item $path).Length -le 0) {
    throw "Missing required runtime file: $name"
  }
}

@"
Official source: https://github.com/Flowseal/zapret-discord-youtube/releases/tag/$version
ZIP SHA256: $expectedSha
Downloaded: $(Get-Date -Format o)
"@ | Set-Content (Join-Path $binDir "SOURCE.txt") -Encoding UTF8

Remove-Item $tmpZip -Force -ErrorAction SilentlyContinue
Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "[OK] runtime ready: $binDir + $luaDir"
