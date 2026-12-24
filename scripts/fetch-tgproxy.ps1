$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$destDirs = @(
  (Join-Path $root "payload\tgproxy"),
  (Join-Path $root "dist\tgproxy"),
  "C:\ProgramData\DpiTray\tgproxy"
)

# Официальный релиз Flowseal/tg-ws-proxy + проверка SHA256
$version = "v1.12.0"
$url = "https://github.com/Flowseal/tg-ws-proxy/releases/download/$version/TgWsProxy_windows.exe"
$expectedSha = "859575ced24c65fadfa189bef8c75611f3f0a149633e553320434625fa84d67a"

$tmp = Join-Path $env:TEMP ("TgWsProxy_" + [guid]::NewGuid().ToString("N") + ".exe")
Write-Host "[INFO] Downloading official TgWsProxy $version..."
Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing

$sha = (Get-FileHash -Path $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
if ($sha -ne $expectedSha) {
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  throw "SHA256 mismatch for TgWsProxy_windows.exe. Got $sha expected $expectedSha"
}

foreach ($dir in $destDirs) {
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $dest = Join-Path $dir "TgWsProxy_windows.exe"
  Copy-Item -LiteralPath $tmp -Destination $dest -Force
  Write-Host ("  [ok] " + $dest)
}

@"
Official source: https://github.com/Flowseal/tg-ws-proxy/releases/tag/$version
File: TgWsProxy_windows.exe
SHA256: $expectedSha
Downloaded: $(Get-Date -Format o)
"@ | Set-Content (Join-Path $destDirs[0] "SOURCE.txt") -Encoding UTF8

Remove-Item $tmp -Force -ErrorAction SilentlyContinue
Write-Host "[OK] TgWsProxy ready"
