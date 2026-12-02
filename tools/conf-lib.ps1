# Parses the confession references used in the "Prayer" part of seekinggodsface.org
# (the day's prayer is based on them) so the site can name the source in Slovak. Unit ids:  "HC 5", "BC 2", "WSC 7", "WLC 6", "WC 8.2", "CD 1.9", "CD 3/4.11", "NIC".
# Separators "/", "&", "," join units; "a-b" is a range; a bare number after a dotted
# unit (CD 1.13/14) keeps the chapter. "CD 3/4" is the combined Third/Fourth Head.
function ConfUnits([string]$ref) {
  $r = $ref.Trim()
  if ($r -match '^Nicene( Creed)?$') { return ,@('NIC') }
  # source typos, identified from the prayer texts: "CD 2.12" means III/IV.12; "CD 3.x" means III/IV.x
  # "WSC 194" means WLC 194 (WSC has 107 questions; the prayer is on the fifth petition)
  if ($r -eq 'CD 2.12') { $r = 'CD 3/4.12' }
  if ($r -eq 'WSC 194') { $r = 'WLC 194' }
  $r = $r -replace 'CD 3/4\.', 'CD 34.' -replace 'CD 3\.', 'CD 34.'
  $out = New-Object System.Collections.Generic.List[string]
  $doc = $null; $ch = $null
  foreach ($part in ($r -split '\s*(?:/|&|,)\s*')) {
    if ($part -eq '') { continue }
    if ($part -match '^(BC|CD|HC|WC|WLC|WSC)\s+(.+)$') { $doc = $matches[1]; $rest = $matches[2]; $ch = $null } else { $rest = $part }
    if (-not $doc) { throw "no document in '$ref'" }
    if ($rest -match '^(\d+)\.(\d+)(?:-(\d+))?$') { $ch = $matches[1]; $a = [int]$matches[2]; $b = $(if ($matches[3]) { [int]$matches[3] } else { $a }) }
    elseif ($rest -match '^(\d+)(?:-(\d+))?$') { $a = [int]$matches[1]; $b = $(if ($matches[2]) { [int]$matches[2] } else { $a }) }
    else { throw "cannot parse '$part' in '$ref'" }
    $dotted = $doc -in 'CD', 'WC'
    if (-not $dotted -and $ch) { throw "unexpected chapter in '$ref'" }
    for ($i = $a; $i -le $b; $i++) {
      if ($dotted -and -not $ch) { $out.Add("$doc $i") }   # whole chapter, e.g. "WC 14"
      elseif ($dotted) { $c = $(if ($ch -eq '34') { '3/4' } else { $ch }); $out.Add("$doc $c.$i") } else { $out.Add("$doc $i") }
    }
  }
  return ,$out.ToArray()
}

# Slovak caption for a whole reference, grouping units of one document:
# "HC 105-107" -> "Heidelberský katechizmus, otázky 105–107"; "HC 53/BC 8" -> two captions joined by "; "
function ConfSource([string]$ref) {
  $groups = [ordered]@{}
  foreach ($u in (ConfUnits $ref)) {
    $m = [regex]::Match($u, '^(\w+) (?:(.+)\.)?(\d+)$')
    $key = if ($m.Success -and $u -notmatch '^WC \d+$') { "$($m.Groups[1].Value)|$($m.Groups[2].Value)" } else { $u }
    if (-not $groups.Contains($key)) { $groups[$key] = New-Object System.Collections.Generic.List[string] }
    $groups[$key].Add($u)
  }
  $parts = foreach ($k in $groups.Keys) {
    $us = $groups[$k]
    if ($us.Count -eq 1) { ConfLabel $us[0]; continue }
    $nums = @($us | ForEach-Object { [int]([regex]::Match($_, '(\d+)$').Groups[1].Value) })
    $runs = @(); $i = 0
    while ($i -lt $nums.Count) { $j = $i; while ($j + 1 -lt $nums.Count -and $nums[$j + 1] -eq $nums[$j] + 1) { $j++ }
      if ($j - $i -ge 2) { $runs += "$($nums[$i])–$($nums[$j])" } else { $i..$j | ForEach-Object { $runs += "$($nums[$_])" } }; $i = $j + 1 }
    $list = if ($runs.Count -gt 1) { ($runs[0..($runs.Count - 2)] -join ', ') + ' a ' + $runs[-1] } else { $runs[0] }
    $one = ConfLabel $us[0]
    $one = $one -replace 'otázka \d+$', "otázky $list" -replace 'článok \d+$', "články $list" -replace 'bod \d+$', "body $list"
    $one
  }
  return ($parts -join '; ')
}

# Slovak caption for a unit id
function ConfLabel([string]$u) {
  if ($u -eq 'NIC') { return 'Nicejsko-carihradské vyznanie viery' }
  $m = [regex]::Match($u, '^(\w+) (.+)$'); $d = $m.Groups[1].Value; $n = $m.Groups[2].Value
  switch ($d) {
    'HC'  { return "Heidelberský katechizmus, otázka $n" }
    'BC'  { return "Belgické vyznanie, článok $n" }
    'WSC' { return "Westminsterský kratší katechizmus, otázka $n" }
    'WLC' { return "Westminsterský väčší katechizmus, otázka $n" }
    'WC'  { $p = $n -split '\.'; if ($p.Count -eq 1) { return "Westminsterské vyznanie viery, kapitola $n" }; return "Westminsterské vyznanie viery, kapitola $($p[0]), bod $($p[1])" }
    'CD'  { $i = $n.LastIndexOf('.'); $h = $n.Substring(0, $i) -replace '/', '. a '; return "Dordrechtské kánony, $h. kapitola, článok $($n.Substring($i + 1))" }
  }
  throw "unknown unit $u"
}
