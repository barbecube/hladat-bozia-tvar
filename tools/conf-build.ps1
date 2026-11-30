# Builds confessions.js from the English source text (conf-en.json) and the Slovak
# translation (conf-sk-*.json). Fails if any needed unit lacks a translation or its shape differs.
# Usage: powershell -File tools\conf-build.ps1 -Dir tools\data -Out confessions.js
param([string]$Dir, [string]$Out)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\conf-lib.ps1"
$units = Get-Content "$Dir\conf-units.json" -Raw | ConvertFrom-Json
$en = Get-Content "$Dir\conf-en.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$sk = @{}
foreach ($f in Get-ChildItem "$Dir\conf-sk-*.json") {
  foreach ($p in (Get-Content $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties) {
    if ($sk.ContainsKey($p.Name)) { throw "duplicate translation $($p.Name) in $($f.Name)" }
    $sk[$p.Name] = $p.Value
  }
}
function Shape($v) { return (@('q', 'a', 'title', 'text', 'sections') | Where-Object { $null -ne $v.$_ -and "$($v.$_)" -ne '' }) -join ',' }
$res = [ordered]@{}; $problems = @()
foreach ($u in $units) {
  $e = $en.$u; $s = $sk[$u]
  if (-not $s) { $problems += "missing translation: $u"; continue }
  $se = Shape $e; $ss = Shape $s
  if ($se -ne $ss) { $problems += "shape differs for ${u}: en=$se sk=$ss" }
  if ($e.sections -and (@($e.sections).Count -ne @($s.sections).Count)) { $problems += "section count differs for $u" }
  $res[$u] = [ordered]@{ l = (ConfLabel $u); en = $e; sk = $s }
}
$extra = $sk.Keys | Where-Object { $_ -notin $units }
if ($extra) { $problems += "translations without a unit: $($extra -join ', ')" }
if ($problems) { $problems | ForEach-Object { Write-Host $_ }; throw "$($problems.Count) problem(s)" }
$schaff3 = 'https://ccel.org/ccel/schaff/creeds3'
$sources = [ordered]@{
  HC  = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom III (1877), Heidelberg Catechism'; u = $schaff3 }
  BC  = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom III (1877), Belgic Confession'; u = $schaff3 }
  CD  = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom III (1877), Canons of Dort'; u = $schaff3 }
  WC  = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom III (1877), Westminster Confession of Faith'; u = $schaff3 }
  WSC = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom III (1877), Westminster Shorter Catechism'; u = $schaff3 }
  WLC = [ordered]@{ n = 'Westminster Larger Catechism (1648), Christian Classics Ethereal Library'; u = 'https://www.ccel.org/creeds/westminster-larger-cat.html' }
  NIC = [ordered]@{ n = 'Philip Schaff, The Creeds of Christendom II (1877), Niceno-Constantinopolitan Creed'; u = 'https://ccel.org/ccel/schaff/creeds2' }
}
$json = [ordered]@{ units = $res; sources = $sources } | ConvertTo-Json -Depth 8 -Compress
[IO.File]::WriteAllText($Out, "window.SGF_CONF=$json;", (New-Object Text.UTF8Encoding($false)))
Write-Host "confessions.js: $($res.Count) units, $([Math]::Round((Get-Item $Out).Length / 1KB)) KB"
