param([string]$OutFile)
Add-Type -AssemblyName System.Web
$base = "https://seekinggodsface.org"
$urls = @()
36..62 | ForEach-Object { $urls += "$base/epiphany/day-$_" }
1..7 | ForEach-Object { $urls += "$base/ordinary-time/week-27/day-$_" }
26..28 | ForEach-Object { $urls += "$base/advent/week-4/day-$_" }
$urls += "$base/ordinary-time/week-1/day-7"
$days = New-Object System.Collections.ArrayList
foreach ($url in $urls) {
  $html = $null
  try { $html = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30 -MaximumRedirection 0 -ErrorAction Stop).Content } catch { Write-Host "MISS $url"; continue }
  $h1 = [regex]::Match($html, '<h1[^>]*>\s*<a[^>]*>\s*([\s\S]*?)\s*</a>').Groups[1].Value
  $sub = [regex]::Match($html, '<p class="mt-2 italic">\s*([\s\S]*?)\s*</p>').Groups[1].Value
  $parts = @()
  foreach ($m in [regex]::Matches($html, '<h2 class="mb-default">\s*<span class="uppercase">\s*([\s\S]*?)\s*</span>([\s\S]*?)</h2>')) {
    $cite = [regex]::Match($m.Groups[2].Value, '<cite>([\s\S]*?)</cite>').Groups[1].Value
    $parts += [pscustomobject]@{ s = [System.Web.HttpUtility]::HtmlDecode($m.Groups[1].Value.Trim()); ref = [System.Web.HttpUtility]::HtmlDecode($cite.Trim()) }
  }
  [void]$days.Add([pscustomobject]@{ url = $url; title = [System.Web.HttpUtility]::HtmlDecode(($h1 -replace '\s+',' ').Trim()); sub = [System.Web.HttpUtility]::HtmlDecode(($sub -replace '\s+',' ').Trim()); parts = $parts })
  Write-Host "OK $url | $($parts.Count) parts"
  Start-Sleep -Milliseconds 400
}
$days | ConvertTo-Json -Depth 5 | Out-File -FilePath $OutFile -Encoding utf8
Write-Host "DONE $($days.Count)"
