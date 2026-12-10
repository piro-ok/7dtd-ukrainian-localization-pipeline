<#
.SYNOPSIS
Game update report (ROADMAP step 9): compares two vanilla snapshots' Localization.csv and says what an update wave must do.
Default: the last two snapshots listed in paths.ps1 ($SdtdVanillaSnapshots); -Old / -New take any two Localization.csv files.
Reports: ADDED keys (translatable or not, chunk from chunks_src after extract.ps1), REMOVED keys (and whether chunks_ua holds them:
those rows must go), EN CHANGED (with our current UA: re-translate, the validator flags them as stale), FLAGS CHANGED (NoTranslate /
File / UsedInMainMenu), header change. Exit code 0 always: it is a report.
Read-only, writes nothing except -Out. Cyrillic readable in the Bash tool. ASCII only.
.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\diff.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\diff.ps1 -Old <old Localization.csv> -New <game Data\Config\Localization.csv>
#>
[CmdletBinding(PositionalBinding = $false)]   # a stray argument must fail, never land in -Out
param([string]$Old, [string]$New, [string]$Out)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
. "$PSScriptRoot\sdtd_lib.ps1"
$L = Get-SdtdLayout
$outFull = $null
if ($Out) {
    $outFull = [System.IO.Path]::GetFullPath($Out)
    if ($outFull -match '(^|[\\/])(_vanilla_readonly|_reference_readonly)([\\/]|$)' -or $outFull -match '(^|[\\/])Modding_Lab([\\/]|$)') { throw "Refusing to write into a read-only area: $outFull" }
    $repoRoot = [System.IO.Path]::GetFullPath($L.Repo).TrimEnd('\') + '\'
    if ($outFull.StartsWith($repoRoot, [System.StringComparison]::OrdinalIgnoreCase)) { Assert-SdtdWritable $outFull }
}
$hist = @($L.VanillaCsvHistory)
if (-not $New) { $New = $hist[-1] }
if (-not $Old) {
    if ($hist.Count -lt 2) { throw 'Only one snapshot in paths.ps1: give -Old.' }
    $Old = $hist[-2]
}

function Read-Snapshot([string]$p) {
    $h = @{}; $i = 0
    foreach ($r in Import-Csv -Encoding UTF8 -LiteralPath $p) { $i++; $h[$r.Key] = [pscustomobject]@{ Row = $r; Index = $i } }
    return $h
}
$o = Read-Snapshot $Old
$n = Read-Snapshot $New
# where each key lives now: chunks_ua (with UA) and chunks_src (chunk name)
$ua = @{}
foreach ($f in Get-SdtdChunkFiles $L.ChunksUa) {
    foreach ($r in Import-Csv -Encoding UTF8 -LiteralPath $f.FullName) { $ua[$r.Key] = [pscustomobject]@{ Chunk = $f.BaseName; ua = $r.ukrainian } }
}
$src = @{}
if (Test-Path -LiteralPath $L.ChunksSrc) {
    foreach ($f in Get-SdtdChunkFiles $L.ChunksSrc) { foreach ($r in Import-Csv -Encoding UTF8 -LiteralPath $f.FullName) { $src[$r.Key] = $f.BaseName } }
}

$lines = New-Object System.Collections.Generic.List[string]
$added = @($n.Keys | Where-Object { -not $o.ContainsKey($_) } | Sort-Object { $n[$_].Index })
$removed = @($o.Keys | Where-Object { -not $n.ContainsKey($_) } | Sort-Object { $o[$_].Index })
$changed = New-Object System.Collections.Generic.List[string]
$flags = New-Object System.Collections.Generic.List[string]
foreach ($k in ($n.Keys | Where-Object { $o.ContainsKey($_) } | Sort-Object { $n[$_].Index })) {
    $a = $o[$k].Row; $b = $n[$k].Row
    if ([string]$a.english -cne [string]$b.english) { $changed.Add($k) }
    if ([string]$a.NoTranslate -ne [string]$b.NoTranslate -or [string]$a.File -ne [string]$b.File -or [string]$a.UsedInMainMenu -ne [string]$b.UsedInMainMenu) { $flags.Add($k) }
}
$lines.Add("OLD $Old : $($o.Count) rows")
$lines.Add("NEW $New : $($n.Count) rows")
$lines.Add(("ADDED {0} (translatable {1})" -f $added.Count, @($added | Where-Object { $n[$_].Row.NoTranslate -ne 'x' }).Count))
foreach ($k in $added) {
    $r = $n[$k].Row; $ch = '(run extract.ps1)'; if ($src.ContainsKey($k)) { $ch = $src[$k] }
    $lines.Add(("  + {0} [{1}|{2}|NT={3}] -> {4} = {5}" -f $k, $r.File, $r.Type, $r.NoTranslate, $ch, $r.english))
}
$lines.Add(("REMOVED {0} (in chunks_ua: {1})" -f $removed.Count, @($removed | Where-Object { $ua.ContainsKey($_) }).Count))
foreach ($k in $removed) {
    $in = ''; if ($ua.ContainsKey($k)) { $in = ' [in chunks_ua ' + $ua[$k].Chunk + ': remove the row]' }
    $lines.Add(("  - {0} [{1}] = {2}{3}" -f $k, $o[$k].Row.File, $o[$k].Row.english, $in))
}
$lines.Add(("EN CHANGED {0} (in chunks_ua: {1})" -f $changed.Count, @($changed | Where-Object { $ua.ContainsKey($_) }).Count))
foreach ($k in $changed) {
    $in = '(not translated)'; if ($ua.ContainsKey($k)) { $in = '[' + $ua[$k].Chunk + ']' }
    $lines.Add(("  * {0} [{1}|NT={2}] {3}" -f $k, $n[$k].Row.File, $n[$k].Row.NoTranslate, $in))
    $lines.Add('      old: ' + $o[$k].Row.english)
    $lines.Add('      new: ' + $n[$k].Row.english)
    if ($ua.ContainsKey($k)) { $lines.Add('      ua : ' + $ua[$k].ua) }
}
$lines.Add("FLAGS CHANGED (NoTranslate / File / UsedInMainMenu) $($flags.Count)")
foreach ($k in $flags) {
    $a = $o[$k].Row; $b = $n[$k].Row
    $lines.Add(("  ~ {0}: NT '{1}'->'{2}' File '{3}'->'{4}' Menu '{5}'->'{6}'" -f $k, $a.NoTranslate, $b.NoTranslate, $a.File, $b.File, $a.UsedInMainMenu, $b.UsedInMainMenu))
}
$ho = Get-Content -LiteralPath $Old -TotalCount 1 -Encoding UTF8
$hn = Get-Content -LiteralPath $New -TotalCount 1 -Encoding UTF8
if ($ho -ceq $hn) { $lines.Add('HEADER unchanged') } else { $lines.Add('HEADER CHANGED: ' + $hn) }

if ($outFull) { [System.IO.File]::WriteAllLines($outFull, $lines, (New-Object System.Text.UTF8Encoding($false))); Write-Host "Report: $outFull" }
else { $lines | ForEach-Object { Write-Output $_ } }
