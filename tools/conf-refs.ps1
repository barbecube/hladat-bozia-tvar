# Lists every confession unit referenced by the "Prayer" parts of all days.
# Usage: powershell -File tools\conf-refs.ps1 -Dir tools\data -Out tools\data\conf-units.json
param([string]$Dir, [string]$Out)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\conf-lib.ps1"
$all = @((Get-Content "$Dir\days.json" -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ }) +
       @((Get-Content "$Dir\extra.json" -Raw -Encoding UTF8 | ConvertFrom-Json) | ForEach-Object { $_ })
$refs = @{}
foreach ($d in $all) { foreach ($p in $d.parts) { if ($p.s -eq 'Prayer' -and $p.ref) { $refs[$p.ref] = 1 } } }
$units = New-Object System.Collections.Generic.SortedSet[string]
foreach ($r in $refs.Keys) { foreach ($u in (ConfUnits $r)) { [void]$units.Add($u) } }
$byDoc = $units | Group-Object { ($_ -split ' ')[0] } | ForEach-Object { "$($_.Name)=$($_.Count)" }
[IO.File]::WriteAllText($Out, (ConvertTo-Json @($units) -Compress), (New-Object Text.UTF8Encoding($false)))
Write-Host "refs: $($refs.Count) units: $($units.Count) ($($byDoc -join ', '))"
