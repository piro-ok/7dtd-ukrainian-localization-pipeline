<#
.SYNOPSIS
Name-collision report for UA chunks: one UA text used for different EN texts, so the player cannot tell two blocks apart in the
creative menu or the inventory. Read-only and advisory: writes nothing except the -Out list, exit 0 whatever it finds.
Scope (-Path, default chunks_ua\blocks + chunks_ua\shapes): the rows compared with each other. Keys ending in 'Desc' are skipped
(descriptions repeat on purpose). Texts are compared trimmed, case-insensitive, runs of spaces folded.
-Chunk <name or file>: only collisions that involve rows of this chunk (the check after a wave); without it, every collision in scope.
A file outside the scope is added to it.
Each collision: the UA text, then "Key [EN] chunk" per row. "same object" = the rows are joined by keys that are equal once a leading
'shape' is dropped (blocks roadPaintDiagonal = shapes shaperoadPaintDiagonal: one model, the EN differs by a word): expected, no action.
"review" = two different things share one name: rename one (or note in the wave report why it is fine).
Last line: "collisions: N (same object: M, review: K); rows compared: R, rows of the chunk: C". R and C > 0 prove the check ran.
ASCII only.
.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\collisions.ps1 -Chunk blocks_021
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\collisions.ps1 -Path .\chunks_ua\blocks -Out $env:TEMP\collisions.txt
#>
[CmdletBinding(PositionalBinding = $false)]   # a stray argument must fail, never land in -Out
param([string[]]$Path, [string]$Chunk, [string]$Out)
$ErrorActionPreference = 'Stop'
# powershell -File passes "-Path a,b" as one string: split lists on commas
if ($Path) { $Path = @($Path | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
. "$PSScriptRoot\sdtd_lib.ps1"
$L = Get-SdtdLayout
$outFull = $null
if ($Out) {
    # same guard as deadkeys.ps1: never a read-only area; inside the repo only the writable folders
    $outFull = [System.IO.Path]::GetFullPath($Out)
    if ($outFull -match '(^|[\\/])(_vanilla_readonly|_reference_readonly)([\\/]|$)' -or $outFull -match '(^|[\\/])Modding_Lab([\\/]|$)') { throw "Refusing to write into a read-only area: $outFull" }
    $repoRoot = [System.IO.Path]::GetFullPath($L.Repo).TrimEnd('\') + '\'
    if ($outFull.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) { Assert-SdtdWritable $outFull }
}
if (-not $Path) { $Path = @((Join-Path $L.ChunksUa 'blocks'), (Join-Path $L.ChunksUa 'shapes')) }

$files = New-Object System.Collections.ArrayList
foreach ($p in $Path) { foreach ($f in Get-SdtdChunkFiles $p) { if (-not ($files | Where-Object { $_.FullName -eq $f.FullName })) { [void]$files.Add($f) } } }
$chunkFile = $null
if ($Chunk) {
    if (Test-Path -LiteralPath $Chunk -PathType Leaf) { $chunkFile = Get-Item -LiteralPath $Chunk }
    else {
        $hit = @($files | Where-Object { $_.BaseName -ieq $Chunk })
        if ($hit.Count -eq 0) { $hit = @(Get-SdtdChunkFiles $L.ChunksUa | Where-Object { $_.BaseName -ieq $Chunk }) }
        if ($hit.Count -ne 1) { throw "Chunk '$Chunk' not found (or ambiguous) in the scope or in chunks_ua." }
        $chunkFile = $hit[0]
    }
    if (-not ($files | Where-Object { $_.FullName -eq $chunkFile.FullName })) { [void]$files.Add($chunkFile) }
}

function Get-Norm([string]$s) { return (($s -replace '\s+', ' ').Trim()).ToLowerInvariant() }
function Get-ObjectKey([string]$k) { $n = $k.ToLowerInvariant(); if ($n.StartsWith('shape') -and $n.Length -gt 5) { $n = $n.Substring(5) }; return $n }

# UA (normalized) -> list of rows
$byUa = @{}
$rowsAll = 0; $rowsChunk = 0
foreach ($f in $files) {
    $isChunk = ($chunkFile -and $f.FullName -eq $chunkFile.FullName)
    foreach ($r in @(Import-Csv -Encoding UTF8 -LiteralPath $f.FullName)) {
        if (-not $r.ukrainian -or $r.Key -match 'Desc$') { continue }
        $rowsAll++
        if ($isChunk) { $rowsChunk++ }
        $u = Get-Norm $r.ukrainian
        if (-not $byUa.ContainsKey($u)) { $byUa[$u] = New-Object System.Collections.ArrayList }
        [void]$byUa[$u].Add([pscustomobject]@{ Key = $r.Key; En = $r.english; Ua = $r.ukrainian; Chunk = $f.BaseName; InChunk = $isChunk })
    }
}

$lines = New-Object System.Collections.ArrayList
$nSame = 0; $nReview = 0
foreach ($e in ($byUa.GetEnumerator() | Sort-Object Name)) {
    $rows = @($e.Value)
    $ens = @($rows | ForEach-Object { Get-Norm $_.En } | Sort-Object -Unique)
    if ($ens.Count -lt 2) { continue }
    if ($chunkFile -and -not ($rows | Where-Object { $_.InChunk })) { continue }
    # classes = one set of object keys per distinct EN; merge classes that share an object key
    $classes = New-Object System.Collections.ArrayList
    foreach ($en in $ens) {
        $set = New-Object 'System.Collections.Generic.HashSet[string]'
        foreach ($r in $rows) { if ((Get-Norm $r.En) -eq $en) { [void]$set.Add((Get-ObjectKey $r.Key)) } }
        [void]$classes.Add($set)
    }
    $merged = $true
    while ($merged -and $classes.Count -gt 1) {
        $merged = $false
        for ($i = 0; $i -lt $classes.Count -and -not $merged; $i++) {
            for ($j = $i + 1; $j -lt $classes.Count -and -not $merged; $j++) {
                if ($classes[$i].Overlaps($classes[$j])) { $classes[$i].UnionWith($classes[$j]); $classes.RemoveAt($j); $merged = $true }
            }
        }
    }
    if ($classes.Count -eq 1) { $kind = 'same object'; $nSame++ } else { $kind = 'review'; $nReview++ }
    $detail = ($rows | Sort-Object Chunk, Key | ForEach-Object { '{0} [{1}] {2}' -f $_.Key, $_.En, $_.Chunk }) -join ' | '
    [void]$lines.Add(('{0}: {1} => {2}' -f $kind, $rows[0].Ua, $detail))
}

$sorted = @($lines | Sort-Object { if ($_ -like 'review:*') { 0 } else { 1 } }, { $_ })
foreach ($x in $sorted) { Write-Output $x }
$summary = 'collisions: {0} (same object: {1}, review: {2}); rows compared: {3}, rows of the chunk: {4}' -f ($nSame + $nReview), $nSame, $nReview, $rowsAll, $(if ($chunkFile) { $rowsChunk } else { '-' })
Write-Output $summary
if ($Out) {
    [System.IO.File]::WriteAllLines($outFull, [string[]]($sorted + $summary), (New-Object System.Text.UTF8Encoding($false)))
}
exit 0
