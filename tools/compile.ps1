param([string]$Dir, [string]$Out)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\parse-lib.ps1"
. "$PSScriptRoot\conf-lib.ps1"
$counts = Get-Content "$Dir\counts.json" -Raw -Encoding UTF8 | ConvertFrom-Json
function Cnt($code, $i) { $v = $counts.$code; if ($v) { return [int]$v[$i] } else { return -1 } }

# manual SSV overrides for chapters whose numbering differs (verified on bible.com)
$override = @{
  '2 Corinthians 13:14'       = @(@{c='2CO.13.13'; r='2 Kor 13, 13'; n=1})
  'Ecclesiastes 5:10-15'      = @(@{c='ECC.5.9-14'; r='Kaz 5, 9-14'; n=6})
  'Isaiah 63:16; 64:1, 6-9'   = @(@{c='ISA.63.16,19'; r='Iz 63, 16. 19'; n=2}, @{c='ISA.64.5-8'; r='Iz 64, 5-8'; n=4})
  'Isaiah 9:2, 6-7'           = @(@{c='ISA.9.1,5-6'; r='Iz 9, 1. 5-6'; n=3})
  'Joel 2:28-32'              = @(@{c='JOL.3.1-5'; r='Joel 3, 1-5'; n=5})
  'Micah 5:2-4'               = @(@{c='MIC.5.1-3'; r='Mich 5, 1-3'; n=3})
}
$singleChapter = @('JUD')

function Segs($ref) {
  if ($override.ContainsKey($ref)) { return ,$override[$ref] }
  $n = Norm $ref
  $m = [regex]::Match($n, '^(\d?\s?[A-Za-z][A-Za-z ]*?)\s+(\d.*)$')
  $bk = $m.Groups[1].Value.Trim(); $u = $Books[$bk][0]; $sk = $Books[$bk][1]
  $rest = $m.Groups[2].Value
  if ($u -in $singleChapter) { $rest = "1:$rest" }
  $ranges = ParseRanges $rest
  # split cross-chapter ranges, group by chapter
  $byCh = [ordered]@{}
  foreach ($x in $ranges) {
    $pieces = @()
    if ($null -eq $x.v1) { $pieces += @{c=$x.c1; a=$null; b=$null} }
    elseif ($x.c1 -eq $x.c2) { $pieces += @{c=$x.c1; a=$x.v1; b=$x.v2} }
    else {
      $end = Cnt "$u.$($x.c1)" 1; if ($end -lt 1) { throw "no count for $u.$($x.c1)" }
      $pieces += @{c=$x.c1; a=$x.v1; b=$end}; $pieces += @{c=$x.c2; a=1; b=$x.v2}
    }
    foreach ($p in $pieces) { if (-not $byCh.Contains("$($p.c)")) { $byCh["$($p.c)"] = @() }; $byCh["$($p.c)"] += $p }
  }
  $res = @()
  foreach ($ch in $byCh.Keys) {
    $code = "$u.$ch"
    $ssv = Cnt $code 0; $niv = Cnt $code 1
    $off = 0
    $psOff = @{ 'PSA.60' = 2; 'PSA.72' = 0; 'PSA.94' = 0; 'PSA.150' = 0 }
    if ($u -eq 'PSA' -and $psOff.ContainsKey($code)) { $off = $psOff[$code] }
    elseif ($u -eq 'PSA' -and $ssv -gt $niv -and $niv -gt 0) { $off = $ssv - $niv }
    elseif ($ssv -ne $niv -and ($byCh[$ch] | Where-Object { $null -ne $_.a })) { Write-Warning "count differs $code ssv=$ssv niv=$niv for '$ref'" }
    $parts = @(); $nv = 0; $whole = $false
    foreach ($p in $byCh[$ch]) {
      if ($null -eq $p.a) { $whole = $true; $nv += [Math]::Max($ssv, 1); continue }
      $a = [Math]::Min($p.a + $off, $ssv); $b = $p.b + $off
      if ($u -eq 'PSA' -and $p.b -eq $niv) { $b = $ssv }   # range runs to the psalm's end
      $b = [Math]::Min($b, $ssv)
      $parts += $(if ($a -eq $b) { "$a" } else { "$a-$b" }); $nv += ($b - $a + 1)
    }
    if ($whole) { $res += @{c=$code; r="$sk $ch"; n=$nv} }
    else { $res += @{c="$code.$($parts -join ',')"; r="$sk $ch, $($parts -join '. ')"; n=$nv} }
  }
  return ,$res
}

$days = @((Get-Content "$Dir\days.json" -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
$extra = @((Get-Content "$Dir\extra.json" -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
# insert skipped days into book order
$ordered = New-Object System.Collections.ArrayList
foreach ($d in $days) {
  if ($d.url -like '*advent/week-4/christmas-eve') { $extra | Where-Object { $_.url -like '*advent/week-4/day-2[67]' } | ForEach-Object { [void]$ordered.Add($_) } }
  if ($d.url -like '*ordinary-time/week-28/*' -and -not ($ordered | Where-Object { $_.url -like '*week-27*' })) { $extra | Where-Object { $_.url -like '*week-27*' } | ForEach-Object { [void]$ordered.Add($_) } }
  [void]$ordered.Add($d)
  if ($d.url -like '*epiphany/day-35') { $extra | Where-Object { $_.url -like '*epiphany*' } | ForEach-Object { [void]$ordered.Add($_) } }
}

$seasonSk = @{ 'Advent'='Advent'; 'Christmas'='Vianočné obdobie'; 'Epiphany'='Obdobie po Zjavení Pána'; 'Lent'='Pôstne obdobie'; 'Easter'='Veľkonočné obdobie'; 'Ordinary Time'='Cezročné obdobie' }
$special = @{
  'First Sunday of Advent'='1. adventná nedeľa'; 'Christmas Eve'='Štedrý deň'; "New Year's Day"='Nový rok'; 'Ash Wednesday'='Popolcová streda'
  'First Sunday in Lent'='1. pôstna nedeľa'; 'Second Sunday in Lent'='2. pôstna nedeľa'; 'Third Sunday in Lent'='3. pôstna nedeľa'
  'Fourth Sunday in Lent'='4. pôstna nedeľa'; 'Fifth Sunday in Lent'='5. pôstna nedeľa'; 'Palm Sunday'='Kvetná nedeľa'
  'Maundy Thursday'='Zelený štvrtok'; 'Good Friday'='Veľký piatok'; 'Holy Saturday'='Biela sobota'; 'Easter Sunday'='Veľkonočná nedeľa'
  'Ascension Day'='Nanebovstúpenie Pána'; 'Trinity Sunday'='Najsvätejšia Trojica'; 'Christ the King Sunday'='Krista Kráľa'
}
$secMap = @{ 'Invitation'='inv'; 'Bible Song'='song'; 'Bible Reading'='read'; 'Blessing'='bless' }
$outDays = @(); $lists = [ordered]@{ advent=@(); eve=''; christmas=@(); epiphany=@(); lent=@(); easter=@(); ot=[ordered]@{} }
foreach ($d in $ordered) {
  $k = $d.url.Replace('https://seekinggodsface.org/', '')
  $sub = $d.sub
  if (-not $sub -and $k -match '^epiphany/day-(\d+)$') { $sub = "Epiphany • Day $($matches[1])" }
  $segs = $sub -split '\s*•\s*'
  $sea = $seasonSk[$segs[0]]; if (-not $sea) { throw "season? $($d.sub)" }
  $mid = @(); $last = $segs[-1]
  for ($i = 1; $i -lt $segs.Count - 1; $i++) {
    $x = $segs[$i]
    if ($x -match '^Week (\d+)$') { $mid += "$($matches[1]). týždeň" } elseif ($x -eq 'Holy Week') { $mid += 'Veľký týždeň' } else { throw "mid? $x" }
  }
  if ($last -match '^Day (\d+)$') { $t = "$($matches[1]). deň" } elseif ($special.ContainsKey($last)) { $t = $special[$last] } else { throw "title? $last" }
  $parts = @()
  # the day's prayer (on seekinggodsface.org) is based on a confession; name that source in Slovak
  $src = $null
  foreach ($p in $d.parts) { if ($p.s -eq 'Prayer' -and $p.ref) { $src = ConfSource $p.ref } }
  foreach ($p in $d.parts) {
    switch ($p.s) {
      'Quiet' { $parts += @{q=1} }
      'Dwelling' { $parts += @{x='dwell'} }
      'Free Prayer' { if ($src) { $parts += @{x='orig'; src=$src} } else { $parts += @{x='orig'} } }
      'Prayer' { }
      "The Lord's Prayer" { $parts += @{x='lp'} }
      default {
        if (-not $secMap.ContainsKey($p.s)) { throw "section? $($p.s)" }
        $g = Segs $p.ref
        $parts += @{x=$secMap[$p.s]; r=(($g | ForEach-Object { $_.r }) -join '; '); g=$g}
      }
    }
  }
  $sk = $k.Split('/')[0]
  $outDays += [ordered]@{ k=$k; h=($k -replace '/', '-'); sk=$sk; s=((@($sea) + $mid) -join ' · '); t=$t; p=$parts }
  switch ($sk) {
    'advent' { if ($k -like '*christmas-eve') { $lists.eve = $k } else { $lists.advent += $k } }
    'christmas' { $lists.christmas += $k }
    'epiphany' { $lists.epiphany += $k }
    'lent' { $lists.lent += $k }
    'easter' { $lists.easter += $k }
    'ordinary-time' { $w = [int]([regex]::Match($k, 'week-(\d+)').Groups[1].Value); if (-not $lists.ot.Contains("$w")) { $lists.ot["$w"] = @() }; $lists.ot["$w"] += $k }
  }
}
$seasons = @(
  [ordered]@{k='advent';n='Advent'}, [ordered]@{k='christmas';n='Vianočné obdobie'}, [ordered]@{k='epiphany';n='Obdobie po Zjavení Pána'},
  [ordered]@{k='lent';n='Pôstne obdobie'}, [ordered]@{k='easter';n='Veľkonočné obdobie'}, [ordered]@{k='ordinary-time';n='Cezročné obdobie'})
$obj = [ordered]@{ days=$outDays; seasons=$seasons; lists=$lists }
$json = $obj | ConvertTo-Json -Depth 10 -Compress
[IO.File]::WriteAllText($Out, "window.SGF=$json;", (New-Object Text.UTF8Encoding($false)))
Write-Host "days: $($outDays.Count) advent=$($lists.advent.Count) christmas=$($lists.christmas.Count) epiphany=$($lists.epiphany.Count) lent=$($lists.lent.Count) easter=$($lists.easter.Count) otWeeks=$($lists.ot.Keys -join ',')"
