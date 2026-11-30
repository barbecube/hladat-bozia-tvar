# Extracts the English (public-domain) text of every needed confession unit.
# Sources (download first, into a folder of their own):
#   creeds3.xml  https://ccel.org/ccel/s/schaff/creeds3.xml   (Schaff, Creeds of Christendom III, PD)
#   creeds2.xml  https://ccel.org/ccel/s/schaff/creeds2.xml   (Schaff, vol. II, Nicene Creed)
#   wlc.html     https://www.ccel.org/creeds/westminster-larger-cat.html
# Usage: powershell -File tools\conf-extract.ps1 -Src <folder> -Units tools\data\conf-units.json -Out tools\data\conf-en.json
param([string]$Src, [string]$Units, [string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web

function Clean([string]$s) {
  $s = $s -replace '<note\b[\s\S]*?</note>', '' -replace '<pb\b[^>]*/>', '' -replace '<br\s*/?>', ' ' -replace '<[^>]+>', ''
  $s = [System.Web.HttpUtility]::HtmlDecode($s) -replace '\bfake upon him\b', 'take upon him'   # OCR slip in WC 8.2
  return ($s -replace '\s+', ' ').Trim()
}
function Roman([string]$r) {
  $v = @{I=1;V=5;X=10;L=50;C=100}; $n = 0
  for ($i = 0; $i -lt $r.Length; $i++) { $a = $v[[string]$r[$i]]; $b = if ($i + 1 -lt $r.Length) { $v[[string]$r[$i+1]] } else { 0 }; if ($a -lt $b) { $n -= $a } else { $n += $a } }
  return $n
}
function IsCaps([string]$l) { $letters = ($l -replace '[^\p{L}]', ''); return $letters.Length -gt 3 -and $letters -ceq $letters.ToUpper() }
# English cells of a two-column section, one line per cell
function EnglishCells([string]$seg) {
  $lines = foreach ($m in [regex]::Matches($seg, '<(td|th)\b([^>]*)>([\s\S]*?)</\1>')) {
    if ($m.Groups[2].Value -match '\blang=') { continue }
    if ($m.Groups[3].Value -match '^\s*<span lang=') { continue }
    $t = Clean $m.Groups[3].Value; if ($t) { $t }
  }
  return ,@($lines)
}
function Section([string[]]$lines, [int]$from, [int]$to) { return ($lines[($from - 1)..($to - 1)] -join "`n") }
# Splits a line stream at a marker regex (group 1 = number); returns hashtable number -> text lines
function SplitAt([string[]]$lines, [string]$rx, [switch]$RomanNo) {
  $res = @{}; $cur = $null
  foreach ($l in $lines) {
    $m = [regex]::Match($l, $rx)
    if ($m.Success) { $cur = if ($RomanNo) { Roman $m.Groups[1].Value } else { [int]$m.Groups[1].Value }; $res[$cur] = New-Object System.Collections.Generic.List[string]; $rest = $l.Substring($m.Length).Trim(); if ($rest) { $res[$cur].Add($rest) }; continue }
    if ($null -ne $cur) { $res[$cur].Add($l) }
  }
  return $res
}
function JoinBody($ls) { return (($ls | Where-Object { -not (IsCaps $_) }) -join ' ' -replace '\s+', ' ').Trim() }
function QA($ls, [string]$ans) {
  $t = JoinBody $ls; $m = [regex]::Match($t, "^(.*?)\s*$ans\s*(.*)$")
  if (-not $m.Success) { throw "no answer marker in: $t" }
  return [ordered]@{ q = $m.Groups[1].Value.Trim(); a = $m.Groups[2].Value.Trim() }
}

$x3 = [IO.File]::ReadAllLines("$Src\creeds3.xml", [Text.Encoding]::UTF8)
$need = Get-Content $Units -Raw | ConvertFrom-Json
$en = [ordered]@{}

# Heidelberg Catechism (iv.vi): German | English
$hc = SplitAt (EnglishCells (Section $x3 14019 16733)) '^\(?Question\s*(\d+)\.'
# Belgic Confession (iv.viii): French | English, headed "Art. I." + title in capitals
$bcLines = EnglishCells (Section $x3 17245 18465)
$bc = SplitAt $bcLines '^Art\. ([IVXLC]+)\.' -RomanNo
# Westminster Confession (iv.xvii.ii): English | Latin; "Chapter I." + italic title, sections "I. ..."
$wc = SplitAt (EnglishCells (Section $x3 23365 25616)) '^Chapter ([IVXLC]+)\.' -RomanNo
# Westminster Shorter Catechism (iv.xviii): English | Latin
$wsc = SplitAt (EnglishCells (Section $x3 25638 26896)) '^(?:Question|Ques)\.\s*(\d+)\.'
# Canons of Dort (iv.xvi): English paragraphs after "FIRST HEAD OF DOCTRINE."
$cdSeg = Section $x3 21684 23344
$cdSeg = $cdSeg.Substring($cdSeg.LastIndexOf('<p', $cdSeg.IndexOf('FIRST HEAD OF DOCTRINE.')))
$cdLines = @(foreach ($m in [regex]::Matches($cdSeg, '<p\b[^>]*>([\s\S]*?)</p>')) { $t = Clean $m.Groups[1].Value; if ($t) { $t } })
$heads = [ordered]@{}; $h = $null
foreach ($l in $cdLines) {
  if ($l -match '^(FIRST|SECOND|THIRD AND FOURTH|FIFTH) HEADS? OF DOCTRINE') { $h = @{FIRST='1';SECOND='2';'THIRD AND FOURTH'='3/4';FIFTH='5'}[$matches[1]]; $heads[$h] = New-Object System.Collections.Generic.List[string]; continue }
  if ($h) { $heads[$h].Add($l) }
}
# Larger Catechism (CCEL creeds page)
$wlcText = Clean ([IO.File]::ReadAllText("$Src\wlc.html", [Text.Encoding]::UTF8))
$wlc = @{}
foreach ($m in [regex]::Matches($wlcText, 'Question (\d+):\s*(.*?)\s*Answer:\s*(.*?)(?=\s*Question \d+:|$)')) { $wlc[[int]$m.Groups[1].Value] = [ordered]@{ q = $m.Groups[2].Value; a = $m.Groups[3].Value } }

foreach ($u in $need) {
  $p = $u -split ' ', 2; $doc = $p[0]; $id = if ($p.Count -gt 1) { $p[1] } else { '' }
  switch ($doc) {
    'HC'  { $en[$u] = QA $hc[[int]$id] 'Answer\.' }
    'WSC' { $en[$u] = QA $wsc[[int]$id] '(?:Answer|Ans)\.' }
    'WLC' { $en[$u] = $wlc[[int]$id] }
    'BC'  { $ls = $bc[[int]$id]; $title = ($ls | Where-Object { IsCaps $_ } | Select-Object -First 1); $en[$u] = [ordered]@{ title = $title; text = JoinBody $ls } }
    'WC'  {
      $c = $id -split '\.'; $ls = $wc[[int]$c[0]]
      $title = ($ls | Where-Object { $_ -match '^Of ' } | Select-Object -First 1)
      $body = @($ls | Where-Object { $_ -ne $title })
      if ($body[0] -notmatch '^[IVXLC]+\.\s') { $body[0] = "I. $($body[0])" }   # first section is printed without "I."
      $secs = SplitAt $body '^([IVXLC]+)\.\s' -RomanNo
      if ($c.Count -eq 1) { $en[$u] = [ordered]@{ title = $title; sections = @($secs.Keys | Sort-Object | ForEach-Object { [ordered]@{ n = $_; text = JoinBody $secs[$_] } }) } }
      else { $en[$u] = [ordered]@{ title = $title; text = JoinBody $secs[[int]$c[1]] } }
    }
    'CD'  {
      $i = $id.LastIndexOf('.'); $head = $id.Substring(0, $i); $art = [int]$id.Substring($i + 1)
      $arts = SplitAt $heads[$head] '^A[re]t\.\s*([IVXLC]+)\.' -RomanNo   # "Aet." is an OCR slip in the source (I.12)
      $en[$u] = [ordered]@{ text = JoinBody $arts[$art] }
    }
    # Niceno-Constantinopolitan Creed, "Received Text of the Protestant Churches" (Schaff II, iv.i.ii; editorial brackets removed)
    'NIC' { $en[$u] = [ordered]@{ text = "I believe in one God the Father Almighty; Maker of heaven and earth, and of all things visible and invisible. And in one Lord Jesus Christ, the only-begotten Son of God, begotten of the Father before all worlds, God of God, Light of Light, very God of very God, begotten, not made, being of one substance with the Father; by whom all things were made; who, for us men and for our salvation, came down from heaven, and was incarnate by the Holy Ghost of the Virgin Mary, and was made man; and was crucified also for us under Pontius Pilate; he suffered and was buried; and the third day he rose again, according to the Scriptures; and ascended into heaven, and sitteth on the right hand of the Father; and he shall come again, with glory, to judge both the quick and the dead; whose kingdom shall have no end. And I believe in the Holy Ghost, the Lord and Giver of Life; who proceedeth from the Father and the Son; who with the Father and the Son together is worshiped and glorified; who spake by the Prophets. And I believe one Holy Catholic and Apostolic Church. I acknowledge one Baptism for the remission of sins; and I look for the resurrection of the dead, and the life of the world to come. Amen." } }
  }
  if (-not $en[$u]) { throw "missing $u" }
}

# Scanning slips in the sources and leftovers of the German column / page separators
$fixes = [ordered]@{
  '\s*—{2,}.*$' = ''; '\bns\b' = 'us'; '\beo earthly\b' = 'no earthly'; '\barid\b' = 'and'; '\bsp strictly\b' = 'so strictly'
  '\bthon\b' = 'thou'; '\bChristi ascension\b' = "Christ's ascension"; '\bbefore trod\b' = 'before God'; '\bday\. of rest\b' = 'day of rest'
  '\bcommandmen;' = 'commandment;'; '\bby Mm\b' = 'by him'; '\bthe month of his holy prophets\b' = 'the mouth of his holy prophets'
  '\bnpon\b' = 'upon'; '\btbeir\b' = 'their'; '\btheii\b' = 'their'; '\bsonls\b' = 'souls'; '\bJesns\b' = 'Jesus'; '\bbelie vers\b' = 'believers'
  '\btum away\b' = 'turn away'; '\bhe a merciful\b' = 'be a merciful'; '\bshall he born\b' = 'shall be born'; '\bassumer to\b' = 'assume to'
  '\btruer Church\b' = 'true Church'; '\bPROM\b' = 'FROM'; '\bOP\b' = 'OF'; "CHRIST' INTERCESSION" = "CHRIST'S INTERCESSION"
  ',?:\s+What\b' = ' what'; ',?:\s+How\b' = ' how'; '\bto Answer: his call\b' = 'to answer his call'; 'superiors\.\?' = 'superiors?'
  '\s+\?' = '?'; '\s+;' = ';'; '\s{2,}' = ' '
}
function Fix($v) {
  if ($v -is [string]) { $s = $v; foreach ($k in $fixes.Keys) { $s = $s -creplace $k, $fixes[$k] }; return $s.Trim() }
  if ($v -is [System.Collections.IDictionary]) { foreach ($k in @($v.Keys)) { $v[$k] = Fix $v[$k] }; return $v }
  if ($v -is [array]) { return @($v | ForEach-Object { Fix $_ }) }
  return $v
}
foreach ($k in @($en.Keys)) { $en[$k] = Fix $en[$k] }
$en | ConvertTo-Json -Depth 6 | Out-File $Out -Encoding utf8
Write-Host "extracted $($en.Count) units"
