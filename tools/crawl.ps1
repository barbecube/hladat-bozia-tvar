param([string]$OutFile)
Add-Type -AssemblyName System.Web
$start = "https://seekinggodsface.org/advent/week-1/first-sunday-of-advent"
$url = $start
$days = New-Object System.Collections.ArrayList
$seen = @{}
while ($url -and -not $seen.ContainsKey($url)) {
  $seen[$url] = 1
  $html = $null
  for ($t = 0; $t -lt 3 -and -not $html; $t++) {
    try { $html = (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30).Content } catch { Start-Sleep 3 }
  }
  if (-not $html) { Write-Host "FAILED $url"; break }
  $h1 = [regex]::Match($html, '<h1[^>]*>\s*<a[^>]*>\s*([\s\S]*?)\s*</a>').Groups[1].Value
  $sub = [regex]::Match($html, '<p class="mt-2 italic">\s*([\s\S]*?)\s*</p>').Groups[1].Value
  $parts = @()
  foreach ($m in [regex]::Matches($html, '<h2 class="mb-default">\s*<span class="uppercase">\s*([\s\S]*?)\s*</span>([\s\S]*?)</h2>')) {
    $name = [System.Web.HttpUtility]::HtmlDecode($m.Groups[1].Value.Trim())
    $cite = [regex]::Match($m.Groups[2].Value, '<cite>([\s\S]*?)</cite>').Groups[1].Value
    $parts += [pscustomobject]@{ s = $name; ref = [System.Web.HttpUtility]::HtmlDecode($cite.Trim()) }
  }
  $next = [regex]::Match($html, 'href="(https://seekinggodsface.org/[^"]+)"[^>]*>\s*Next Day').Groups[1].Value
  [void]$days.Add([pscustomobject]@{
    url = $url
    title = [System.Web.HttpUtility]::HtmlDecode(($h1 -replace '\s+', ' ').Trim())
    sub = [System.Web.HttpUtility]::HtmlDecode(($sub -replace '\s+', ' ').Trim())
    parts = $parts
  })
  Write-Host ("{0} {1}" -f $days.Count, $url)
  $url = $next
  Start-Sleep -Milliseconds 400
}
$days | ConvertTo-Json -Depth 5 | Out-File -FilePath $OutFile -Encoding utf8
Write-Host "DONE $($days.Count) days; stopped at: $url"
