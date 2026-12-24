$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root "payload\strategies"
$listsDir = Join-Path $root "payload\lists"
New-Item -ItemType Directory -Force -Path $outDir, $listsDir | Out-Null

$tag = "2.0.0"
$base = "https://raw.githubusercontent.com/Flowseal/zapret-discord-youtube/$tag"

# Flowseal lists used by strategies
foreach ($name in @("list-google.txt", "list-general.txt", "list-exclude.txt")) {
  $dest = Join-Path $listsDir $name
  Write-Host "[get] lists/$name"
  Invoke-WebRequest -Uri "$base/lists/$name" -OutFile $dest -UseBasicParsing
}

# Empty helper lists referenced by Flowseal bats
foreach ($name in @("list-general-user.txt", "list-exclude-user.txt", "ipset-exclude.txt", "ipset-exclude-user.txt")) {
  $dest = Join-Path $listsDir $name
  if (-not (Test-Path $dest)) {
    Set-Content -Path $dest -Value "" -Encoding UTF8
  }
}

$bats = @(
  @{ File = "general.bat"; Id = "general"; Name = "general"; Order = "01" },
  @{ File = "general (ALT).bat"; Id = "alt"; Name = "ALT"; Order = "02" },
  @{ File = "general (ALT2).bat"; Id = "alt2"; Name = "ALT2"; Order = "03" },
  @{ File = "general (ALT3).bat"; Id = "alt3"; Name = "ALT3"; Order = "04" },
  @{ File = "general (ALT4).bat"; Id = "alt4"; Name = "ALT4"; Order = "05" },
  @{ File = "general (ALT5).bat"; Id = "alt5"; Name = "ALT5"; Order = "06" },
  @{ File = "general (ALT6).bat"; Id = "alt6"; Name = "ALT6"; Order = "07" },
  @{ File = "general (ALT7).bat"; Id = "alt7"; Name = "ALT7"; Order = "08" },
  @{ File = "general (ALT8).bat"; Id = "alt8"; Name = "ALT8"; Order = "09" },
  @{ File = "general (ALT9).bat"; Id = "alt9"; Name = "ALT9"; Order = "10" },
  @{ File = "general (ALT10).bat"; Id = "alt10"; Name = "ALT10"; Order = "11" },
  @{ File = "general (ALT11).bat"; Id = "alt11"; Name = "ALT11"; Order = "12" },
  @{ File = "general (ALT12).bat"; Id = "alt12"; Name = "ALT12"; Order = "13" },
  @{ File = "general (ALT13).bat"; Id = "alt13"; Name = "ALT13"; Order = "14" },
  @{ File = "general (ALT14).bat"; Id = "alt14"; Name = "ALT14"; Order = "15" },
  @{ File = "general (SIMPLE FAKE).bat"; Id = "simple-fake"; Name = "SIMPLE FAKE"; Order = "16" },
  @{ File = "general (SIMPLE FAKE ALT).bat"; Id = "simple-fake-alt"; Name = "SIMPLE FAKE ALT"; Order = "17" },
  @{ File = "general (SIMPLE FAKE ALT2).bat"; Id = "simple-fake-alt2"; Name = "SIMPLE FAKE ALT2"; Order = "18" },
  @{ File = "general (FAKE TLS AUTO).bat"; Id = "fake-tls-auto"; Name = "FAKE TLS AUTO"; Order = "19" },
  @{ File = "general (FAKE TLS AUTO ALT).bat"; Id = "fake-tls-auto-alt"; Name = "FAKE TLS AUTO ALT"; Order = "20" },
  @{ File = "general (FAKE TLS AUTO ALT2).bat"; Id = "fake-tls-auto-alt2"; Name = "FAKE TLS AUTO ALT2"; Order = "21" },
  @{ File = "general (FAKE TLS AUTO ALT3).bat"; Id = "fake-tls-auto-alt3"; Name = "FAKE TLS AUTO ALT3"; Order = "22" },
  @{ File = "general (FAKE TLS AUTO ALT4).bat"; Id = "fake-tls-auto-alt4"; Name = "FAKE TLS AUTO ALT4"; Order = "23" },
  @{ File = "general (EXP).bat"; Id = "exp"; Name = "EXP"; Order = "24" }
)

$youtubeWsOptions = @(
  "--wf-tcp-empty=1",
  "--ipcache-hostname=1",
  "--lua-init=@{LUA}wssize-compensate.lua",
  "--lua-init=@{LUA}wssize-retry.lua"
)
$youtubeWsProfile = @(
  "--name=GooglevideoWS",
  "--filter-tcp=443",
  "--hostlist-domains=googlevideo.com",
  "--payload=all",
  "--in-range=-s1",
  "--lua-desync=wssize_first_retry",
  "--lua-desync=wssize_compensate",
  "--in-range=x",
  "--lua-desync=wssize:wsize=1:scale=1",
  "--payload=tls_client_hello",
  "--lua-desync=multidisorder:pos=1,midsld-1:ip_id=zero",
  "--new"
)

function Convert-BatToArgs([string]$text) {
  $joined = ($text -replace "`r", "") -replace "\^\n", " "
  $m = [regex]::Match($joined, 'winws2\.exe"\s+(.+)$', [System.Text.RegularExpressions.RegexOptions]::Singleline)
  if (-not $m.Success) { throw "winws2.exe args not found" }
  $raw = $m.Groups[1].Value.Trim()

  $raw = $raw.Replace("%YoutubeWSOptions%", ($youtubeWsOptions -join " "))
  $raw = $raw.Replace("%YoutubeWSProfile%", ($youtubeWsProfile -join " "))
  $raw = $raw.Replace("%GameFilterTCP%", "")
  $raw = $raw.Replace("%GameFilterUDP%", "")
  $raw = $raw.Replace(',,', ',').Replace('=,', '=').Replace(', ', ' ')
  $raw = [regex]::Replace($raw, '--wf-tcp-out=([^\s]+),(\s|$)', '--wf-tcp-out=$1$2')
  $raw = [regex]::Replace($raw, '--wf-udp-out=([^\s]+),(\s|$)', '--wf-udp-out=$1$2')

  $raw = $raw.Replace('"%BIN%', '{BIN}')
  $raw = $raw.Replace('"%LISTS%', '{LISTS}')
  $raw = $raw.Replace('"%LUA%', '{LUA}')
  $raw = $raw.Replace('%BIN%', '{BIN}')
  $raw = $raw.Replace('%LISTS%', '{LISTS}')
  $raw = $raw.Replace('%LUA%', '{LUA}')
  # Keep quoted names as a single argument: --name="Domain Quic"
  $tokens = New-Object System.Collections.Generic.List[string]
  $rx = [regex]'--name="([^"]+)"|"([^"]+)"|(\S+)'
  foreach ($m in $rx.Matches($raw)) {
    if ($m.Groups[1].Success) {
      $tokens.Add('--name=' + $m.Groups[1].Value)
    } elseif ($m.Groups[2].Success) {
      $tokens.Add($m.Groups[2].Value)
    } else {
      $tokens.Add($m.Groups[3].Value.Replace('"', ''))
    }
  }
  return ,$tokens.ToArray()
}

function Split-Profiles([string[]]$args) {
  $profiles = New-Object System.Collections.Generic.List[object]
  $current = New-Object System.Collections.Generic.List[string]
  $head = New-Object System.Collections.Generic.List[string]
  $seenNew = $false

  foreach ($a in $args) {
    if (-not $seenNew -and $a -notmatch '^--(template|name|filter-|hostlist|ipset|payload|lua-|blob|new)') {
      # keep global flags in head until first profile-like arg; still imperfect
    }
    if ($a -eq "--new") {
      if ($current.Count -gt 0) { $profiles.Add(@($current.ToArray())) }
      $current.Clear()
      $seenNew = $true
      continue
    }
    if (-not $seenNew -and $current.Count -eq 0 -and $head.Count -ge 0) {
      # accumulate until first --new; we'll split later
    }
    $current.Add($a)
  }
  if ($current.Count -gt 0) { $profiles.Add(@($current.ToArray())) }
  return $profiles
}

function Test-DropProfile([string[]]$profile) {
  $joined = $profile -join " "
  if ($joined -match '--name=GameFilter') { return $true }
  if ($joined -match '--ipset=') { return $true }
  if ($joined -match '--template=i(\s|$)') { return $true }
  if ($joined -match 'GameFilterTCP|GameFilterUDP') { return $true }
  return $false
}

# Remove old custom strategies
Get-ChildItem -LiteralPath $outDir -Filter "*.json" | Remove-Item -Force

foreach ($bat in $bats) {
  $url = "$base/" + [uri]::EscapeDataString($bat.File).Replace("%2F", "/")
  # EscapeDataString encodes spaces as %20 and parentheses; GitHub accepts that
  $encoded = ($bat.File -replace ' ', '%20' -replace '\(', '%28' -replace '\)', '%29')
  $url = "$base/$encoded"
  Write-Host "[get] $($bat.File)"
  $text = (Invoke-WebRequest -Uri $url -UseBasicParsing).Content
  $args = Convert-BatToArgs $text

  # Split into global head + profiles by --new, then drop ipset/game profiles
  $head = New-Object System.Collections.Generic.List[string]
  $profiles = New-Object System.Collections.Generic.List[object]
  $buf = New-Object System.Collections.Generic.List[string]
  $inProfiles = $false
  foreach ($a in $args) {
    if (-not $inProfiles) {
      if ($a -like "--template=*" -or $a -like "--name=*" -or $a -eq "--new") {
        $inProfiles = $true
      } else {
        $head.Add($a)
        continue
      }
    }
    if ($a -eq "--new") {
      if ($buf.Count -gt 0) { $profiles.Add(@($buf.ToArray())); $buf.Clear() }
      continue
    }
    $buf.Add($a)
  }
  if ($buf.Count -gt 0) { $profiles.Add(@($buf.ToArray())) }

  $kept = New-Object System.Collections.Generic.List[string]
  foreach ($h in $head) { $kept.Add($h) }
  $keptProfiles = @()
  foreach ($p in $profiles) {
    if (-not (Test-DropProfile $p)) { $keptProfiles += ,$p }
  }
  for ($i = 0; $i -lt $keptProfiles.Count; $i++) {
    foreach ($a in $keptProfiles[$i]) {
      if ($a -eq "--import=i") { continue }
      $kept.Add($a)
    }
    if ($i -lt $keptProfiles.Count - 1) { $kept.Add("--new") }
  }

  $obj = [ordered]@{
    id = $bat.Id
    name = $bat.Name
    args = @($kept)
  }
  $json = $obj | ConvertTo-Json -Depth 5
  $file = Join-Path $outDir ("{0}-{1}.json" -f $bat.Order, $bat.Id)
  [IO.File]::WriteAllText($file, $json + "`n", [Text.UTF8Encoding]::new($false))
  Write-Host ("  -> {0} ({1} args)" -f (Split-Path $file -Leaf), $kept.Count)
}

Write-Host "[OK] imported Flowseal strategies"
