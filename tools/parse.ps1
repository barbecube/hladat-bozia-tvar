param([string]$Dir)
$books = [ordered]@{
 'Genesis'=@('GEN','Gn');'Exodus'=@('EXO','Ex');'Leviticus'=@('LEV','Lv');'Numbers'=@('NUM','Nm');'Deuteronomy'=@('DEU','Dt');
 'Joshua'=@('JOS','Joz');'Judges'=@('JDG','Sdc');'1 Samuel'=@('1SA','1 Sam');'2 Samuel'=@('2SA','2 Sam');'1 Kings'=@('1KI','1 Kr');
 '2 Kings'=@('2KI','2 Kr');'2 Chronicles'=@('2CH','2 Krn');'Job'=@('JOB','Jób');'Psalm'=@('PSA','Ž');'Proverbs'=@('PRO','Prís');
 'Ecclesiastes'=@('ECC','Kaz');'Isaiah'=@('ISA','Iz');'Jeremiah'=@('JER','Jer');'Lamentations'=@('LAM','Nár');'Ezekiel'=@('EZK','Ez');
 'Daniel'=@('DAN','Dan');'Hosea'=@('HOS','Oz');'Joel'=@('JOL','Joel');'Amos'=@('AMO','Am');'Jonah'=@('JON','Jon');'Micah'=@('MIC','Mich');
 'Nahum'=@('NAM','Nah');'Haggai'=@('HAG','Ag');'Zechariah'=@('ZEC','Zach');'Malachi'=@('MAL','Mal');'Matthew'=@('MAT','Mt');
 'Mark'=@('MRK','Mk');'Luke'=@('LUK','Lk');'John'=@('JHN','Jn');'Acts'=@('ACT','Sk');'Romans'=@('ROM','Rim');'1 Corinthians'=@('1CO','1 Kor');
 '2 Corinthians'=@('2CO','2 Kor');'Galatians'=@('GAL','Gal');'Ephesians'=@('EPH','Ef');'Philippians'=@('PHP','Flp');'Colossians'=@('COL','Kol');
 '1 Thessalonians'=@('1TH','1 Sol');'2 Thessalonians'=@('2TH','2 Sol');'1 Timothy'=@('1TI','1 Tim');'2 Timothy'=@('2TI','2 Tim');
 'Titus'=@('TIT','Tít');'Hebrews'=@('HEB','Hebr');'James'=@('JAS','Jak');'1 Peter'=@('1PE','1 Pt');'2 Peter'=@('2PE','2 Pt');
 '1 John'=@('1JN','1 Jn');'Jude'=@('JUD','Jud');'Revelation'=@('REV','Zjv')
}
function Norm($r) {
  $r = $r.Trim() -replace '^see\s+', '' -replace '^Genesis(\d)', 'Genesis $1'
  $r = $r -replace '^1 Pet\.', '1 Peter' -replace '^2 Sam\.', '2 Samuel' -replace '^2 Thess\.', '2 Thessalonians' -replace '^Psalms\b','Psalm'
  return $r
}
# returns list of ranges @{c1;v1;c2;v2} (v null = whole chapter)
function ParseRanges($rest) {
  $out = @(); $ch = $null
  foreach ($grp in ($rest -split ';')) {
    foreach ($tok in ($grp -split ',')) {
      $t = $tok.Trim() -replace '[a-c](?=$|-)', '' -replace '\s', ''
      if ($t -eq '') { continue }
      if ($t -match '^(\d+)$' -and $null -eq $ch) { $out += @{c1=[int]$t;v1=$null;c2=[int]$t;v2=$null}; continue }
      if ($t -match '^(\d+):(.+)$') { $ch = [int]$matches[1]; $t = $matches[2] }
      elseif ($grp -notmatch ':') { $out += @{c1=[int]$t;v1=$null;c2=[int]$t;v2=$null}; $ch=$null; continue }
      if ($t -match '^(\d+)-(\d+):(\d+)$') { $out += @{c1=$ch;v1=[int]$matches[1];c2=[int]$matches[2];v2=[int]$matches[3]}; $ch=[int]$matches[2] }
      elseif ($t -match '^(\d+)-(\d+)$') { $out += @{c1=$ch;v1=[int]$matches[1];c2=$ch;v2=[int]$matches[2]} }
      elseif ($t -match '^(\d+)$') { $out += @{c1=$ch;v1=[int]$t;c2=$ch;v2=[int]$t} }
      else { throw "cannot parse token '$t' in '$rest'" }
    }
  }
  return ,$out
}
$all = @(Get-Content "$Dir\days.json" -Raw -Encoding UTF8 | ConvertFrom-Json) + @(Get-Content "$Dir\extra.json" -Raw -Encoding UTF8 | ConvertFrom-Json)
$refs = @{}
foreach ($d in $all) { foreach ($p in $d.parts) { if ($p.ref -and $p.s -in 'Invitation','Bible Song','Bible Reading','Blessing') { $refs[$p.ref] = 1 } } }
$parsed = @{}; $chapters = @{}
foreach ($r in $refs.Keys) {
  $n = Norm $r
  $m = [regex]::Match($n, '^(\d?\s?[A-Za-z][A-Za-z ]*?)\s+(\d.*)$')
  $bk = $m.Groups[1].Value.Trim()
  if (-not $books.Contains($bk)) { throw "unknown book '$bk' in '$r'" }
  $ranges = ParseRanges $m.Groups[2].Value
  $parsed[$r] = @{ book = $bk; usfm = $books[$bk][0]; sk = $books[$bk][1]; ranges = $ranges }
  foreach ($x in $ranges) { $chapters["$($books[$bk][0]).$($x.c1)"] = 1; $chapters["$($books[$bk][0]).$($x.c2)"] = 1 }
}
$parsed | ConvertTo-Json -Depth 6 | Out-File "$Dir\parsed.json" -Encoding utf8
($chapters.Keys | Sort-Object) | ConvertTo-Json | Out-File "$Dir\chapters.json" -Encoding utf8
Write-Host "refs: $($refs.Count) chapters: $($chapters.Count)"
