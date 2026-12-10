<#
.SYNOPSIS
Validates UA chunks (default: all of chunks_ua). Errors block a commit/build; warnings are for review.
Errors: file encoding/header/field count; unknown, NoTranslate, fixed or duplicate key; EN text differs from vanilla (stale translation);
rows in a folder named 'extra' (D-026: keys the game needs but vanilla lacks): key now in vanilla, empty context or english;
empty UA (unless -AllowEmpty); markup tokens differ from EN; real newline in UA; forbidden calque; Russian-only letters; obscene word (ua_rules.ps1);
glossary errors; a `forbidden` form of an APPROVED glossary term in a row whose EN has that term;
Twitch chat command (TwitchAction_*Command, TwitchCommand_*) whose UA is not the EN command (D-040 B).
Warnings: crude word above the register ceiling (D-001); leading/trailing spaces differ from EN; UA identical to EN (except Twitch commands); same EN translated differently; LF instead of CRLF;
approved glossary term in EN but not found in UA (by its forms / auto stems).
-Glossary: glossary json (default glossary/glossary.json; a missing file = no term checks).
-Layer pack (default vanilla): the pack layer's chunks (default folder: its chunks_ua). The EN source is the layer's merged pack EN
(-PackEn, default: the PackEnCsv of paths.ps1, written by extract.ps1 -Layer pack) instead of vanilla, so "unknown key" and "stale
EN" are checked against it; the NoTranslate flag is not checked (mods set it unreliably, the game ignores it); a key the pack layer
left English (_skipped.csv next to the EN source: POI names) is an ERROR with its reason; an 'extra' folder holds keys the pack's
XML asks for but no file defines (same rules as D-026, against the pack EN source). Two more warnings, against the vanilla layer's
UA: the same EN is translated differently there; a vanilla key whose EN the pack changed still carries the UA of the old EN.
Read-only: writes nothing. Exit code 1 when there are errors. UTF-8 WITH BOM (contains Cyrillic).
.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1 -Path .\chunks_ua\UI\UI_001.csv -AllowEmpty
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1 -Layer pack
#>
param([string]$Path, [switch]$AllowEmpty, [int]$MaxShow = 60, [string]$Glossary, [ValidateSet('vanilla', 'pack')][string]$Layer = 'vanilla',
    [string]$PackEn)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
. "$PSScriptRoot\sdtd_lib.ps1"
$L = Get-SdtdLayout -Layer $Layer
if (-not $Path) { $Path = $L.ChunksUa }
$isPack = ($Layer -eq 'pack')

. "$PSScriptRoot\ua_rules.ps1"
$calqueRx = $script:SdtdCalqueRegex
$russianRx = $script:SdtdRussianRegex

# $vanilla = the EN source of the layer: key -> row with `english` (vanilla Localization.csv, or the pack EN source)
$vanilla = @{}
$skippedRef = @{}      # pack layer: key left English -> reason
$vanUaByEn = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([StringComparer]::Ordinal)   # pack layer: vanilla-layer EN (case-sensitive) -> distinct UA
$vanUaByKey = @{}      # pack layer: vanilla-layer key -> UA
if ($isPack) {
    if (-not $PackEn) { $PackEn = $L.PackEnCsv }
    if (-not (Test-Path -LiteralPath $PackEn)) { throw "Pack EN source not found: $PackEn (run extract.ps1 -Layer pack)" }
    foreach ($v in Import-Csv -Encoding UTF8 -LiteralPath $PackEn) { $vanilla[$v.Key] = $v }
    $skFile = Join-Path (Split-Path -Parent $PackEn) '_skipped.csv'
    if (Test-Path -LiteralPath $skFile) { foreach ($s in Import-Csv -Encoding UTF8 -LiteralPath $skFile) { $skippedRef[$s.Key] = [string]$s.reason } }
    foreach ($f in Get-SdtdChunkFiles $L.VanillaChunksUa) {
        foreach ($r in Import-Csv -Encoding UTF8 -LiteralPath $f.FullName) {
            if (-not $r.ukrainian) { continue }
            $en0 = [string]$r.english
            if (-not $vanUaByEn.ContainsKey($en0)) { $vanUaByEn[$en0] = New-Object System.Collections.Generic.List[string] }
            if (-not $vanUaByEn[$en0].Contains([string]$r.ukrainian)) { $vanUaByEn[$en0].Add([string]$r.ukrainian) }
            if (-not $vanUaByKey.ContainsKey($r.Key)) { $vanUaByKey[$r.Key] = [string]$r.ukrainian }
        }
    }
}
else { foreach ($v in Import-SdtdVanilla) { $vanilla[$v.Key] = $v } }

$issues = New-Object System.Collections.Generic.List[object]
function Add-Issue($Level, $File, $Key, $Msg) { $issues.Add([pscustomobject]@{ Level = $Level; File = $File; Key = $Key; Msg = $Msg }) }

# Glossary: approved terms only. Forbidden UA form in a row whose EN has the term = ERROR; term not found in UA = WARN.
if (-not $Glossary) { $Glossary = $L.GlossaryJson }
$termCheck = $null
if (Test-Path -LiteralPath $Glossary) {
    $gl = Import-SdtdGlossary $Glossary
    foreach ($e in $gl.Errors) { Add-Issue 'ERROR' 'glossary' '' $e }
    $termCheck = New-SdtdTermChecker -Glossary $gl -Statuses @('approved')
}

$files = Get-SdtdChunkFiles $Path
if ($files.Count -eq 0) { Write-Host "No chunk files under $Path" -ForegroundColor Yellow; exit 0 }

$seen = @{}          # key -> file
$enToUa = @{}        # english -> @{ ua -> key }
$rowCount = 0; $emptyCount = 0
$expectedHeader = $script:SdtdChunkColumns -join ','

foreach ($f in $files) {
    $rel = $f.FullName.Substring($L.Repo.Length + 1)
    $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { Add-Issue 'ERROR' $rel '' 'file has a BOM (must be UTF-8 without BOM)' }
    $text = (New-Object System.Text.UTF8Encoding($false)).GetString($bytes)
    if ($text -match "[^\r]\n") { Add-Issue 'WARN' $rel '' 'LF line endings (project files use CRLF: run normalize.ps1)' }
    $firstLine = ($text -split "`r?`n", 2)[0].TrimStart([char]0xFEFF)
    if ($firstLine -ne $expectedHeader) { Add-Issue 'ERROR' $rel '' "header must be '$expectedHeader', found '$firstLine'"; continue }

    $parsed = [SdtdGameCsv]::Parse($bytes)
    for ($i = 1; $i -lt $parsed.Count; $i++) {
        if ($parsed[$i].Length -ne $script:SdtdChunkColumns.Count) {
            Add-Issue 'ERROR' $rel $parsed[$i][0] ("row has {0} fields, expected {1} (CSV quoting?)" -f $parsed[$i].Length, $script:SdtdChunkColumns.Count)
        }
    }

    $isExtra = Test-SdtdExtraFile $f
    foreach ($r in Import-Csv -Encoding UTF8 -LiteralPath $f.FullName) {
        $rowCount++
        $k = $r.Key; $en = [string]$r.english; $ua = [string]$r.ukrainian
        if (-not $k) { Add-Issue 'ERROR' $rel '' 'empty key'; continue }
        if ($seen.ContainsKey($k)) { Add-Issue 'ERROR' $rel $k ('duplicate key, also in ' + $seen[$k]); continue }
        $seen[$k] = $rel
        if ($script:SdtdFixedKeys -contains $k) { Add-Issue 'ERROR' $rel $k 'fixed key: written by build.ps1, remove it from the chunk'; continue }
        if ($isExtra) {
            # D-026 B: key missing from vanilla; our own `english` is the reference for markup and glossary checks.
            if ($vanilla.ContainsKey($k)) {
                if ($isPack) { Add-Issue 'ERROR' $rel $k 'extra key now exists in the pack EN source (pack update?): move the row to its normal chunk with that EN'; continue }
                Add-Issue 'ERROR' $rel $k 'extra key now exists in vanilla Localization.csv (game update?): move the row to its normal chunk with the vanilla EN'; continue
            }
            if (-not ([string]$r.context).Trim()) { Add-Issue 'ERROR' $rel $k 'extra key needs the reason in `context` (which code asks for it)' }
            if (-not $en.Trim()) { Add-Issue 'ERROR' $rel $k 'extra key needs a reference text in `english`'; continue }
            $v = [pscustomobject]@{ english = $en }
        }
        elseif ($isPack) {
            if (-not $vanilla.ContainsKey($k)) {
                if ($skippedRef.ContainsKey($k)) { Add-Issue 'ERROR' $rel $k ('key is left English in the pack layer (' + $skippedRef[$k] + '): remove the row'); continue }
                Add-Issue 'ERROR' $rel $k 'key not in the pack EN source (pack update? re-run extract.ps1 -Layer pack; a key the pack XML needs but no file defines goes to an extra folder, as D-026)'; continue
            }
            $v = $vanilla[$k]
            if ($en -cne $v.english) { Add-Issue 'ERROR' $rel $k 'EN text differs from the pack EN source (stale translation: re-check and update english)' }
        }
        else {
            if (-not $vanilla.ContainsKey($k)) { Add-Issue 'ERROR' $rel $k 'key not in vanilla Localization.csv (a key the game needs but vanilla lacks goes to chunks_ua\extra, D-026)'; continue }
            $v = $vanilla[$k]
            if ($v.NoTranslate -eq 'x') { Add-Issue 'ERROR' $rel $k 'vanilla marks this key NoTranslate'; continue }
            if ($en -cne $v.english) { Add-Issue 'ERROR' $rel $k 'EN text differs from vanilla (stale translation: re-check and update english)' }
        }
        if (-not $ua) {
            $emptyCount++
            if (-not $AllowEmpty) { Add-Issue 'ERROR' $rel $k 'empty ukrainian' }
            continue
        }
        $te = Get-SdtdTokens $v.english; $tu = Get-SdtdTokens $ua
        if ($te -cne $tu) { Add-Issue 'ERROR' $rel $k ("markup differs | EN: {0} | UA: {1}" -f $te, $tu) }
        if ($ua -match "[\r\n]") { Add-Issue 'ERROR' $rel $k 'real line break in UA (use the two characters \n)' }
        # Word checks run on a copy where the two characters \n are a space: the 'n' is a letter, so a word right after \n had no
        # word start and calques / obscene words / glossary terms there went unseen (found 2026-11-28 on '\nНавезгейн').
        $uaWords = $ua.Replace('\n', ' ')
        $m = $calqueRx.Match($uaWords)
        if ($m.Success) { Add-Issue 'ERROR' $rel $k ("forbidden calque '{0}'" -f $m.Value) }
        $m = $russianRx.Match($uaWords)
        if ($m.Success) { Add-Issue 'ERROR' $rel $k ("Russian-only letter '{0}'" -f $m.Value) }
        $m = $script:SdtdObsceneRegex.Match($uaWords)
        if ($m.Success) { Add-Issue 'ERROR' $rel $k ("obscene word '{0}' (never allowed, see ua-style.md: Humor)" -f $m.Value) }
        $m = $script:SdtdCrudeRegex.Match($uaWords)
        if ($m.Success) { Add-Issue 'WARN' $rel $k ("crude word '{0}' is above the register ceiling (disputes.md D-001): soften or open a dispute" -f $m.Value) }
        # D-040 B (user 2026-12-04): Twitch chat commands stay English: UA must equal EN, no glossary term check, no 'identical' warning.
        $isTwitchCmd = ($k -match '^TwitchAction_\w+Command$' -or $k -match '^TwitchCommand_')
        if ($termCheck -and -not $isTwitchCmd) { foreach ($p in @(Test-SdtdTermUse -Checker $termCheck -English $v.english -Ukrainian $uaWords)) { Add-Issue $p.Level $rel $k $p.Msg } }
        $enLead = $v.english.Length - $v.english.TrimStart().Length; $uaLead = $ua.Length - $ua.TrimStart().Length
        $enTrail = $v.english.Length - $v.english.TrimEnd().Length; $uaTrail = $ua.Length - $ua.TrimEnd().Length
        if ($enLead -ne $uaLead -or $enTrail -ne $uaTrail) { Add-Issue 'WARN' $rel $k 'leading/trailing spaces differ from EN' }
        if ($isTwitchCmd) {
            if ($ua -cne $v.english) { Add-Issue 'ERROR' $rel $k 'Twitch chat command must stay English (disputes D-040 B): UA = EN' }
        }
        elseif ($ua -ceq $v.english -and $v.english -match '\p{L}{4,}') { Add-Issue 'WARN' $rel $k 'UA identical to EN' }
        if ($isPack -and -not $isExtra) {
            # consistency with the vanilla layer: the same EN text, and a vanilla key whose EN the pack changed
            if ($vanUaByEn.ContainsKey($v.english) -and -not $vanUaByEn[$v.english].Contains($ua)) {
                Add-Issue 'WARN' $rel $k ('same EN translated differently in the vanilla layer: ' + ($vanUaByEn[$v.english] -join ' | '))
            }
            if ([string]$v.class -like 'vanilla-changed*' -and $vanUaByKey.ContainsKey($k) -and $vanUaByKey[$k] -ceq $ua) {
                Add-Issue 'WARN' $rel $k 'UA equals the vanilla UA of the old EN (the pack changed this EN: re-translate)'
            }
        }
        if (-not $enToUa.ContainsKey($en)) { $enToUa[$en] = @{} }
        if (-not $enToUa[$en].ContainsKey($ua)) { $enToUa[$en][$ua] = $k }
    }
}

foreach ($en in $enToUa.Keys) {
    if ($enToUa[$en].Count -gt 1) {
        $variants = ($enToUa[$en].GetEnumerator() | ForEach-Object { '{0} ({1})' -f $_.Key, $_.Value }) -join ' | '
        Add-Issue 'WARN' '' '' ("same EN '{0}' translated differently: {1}" -f $en, $variants)
    }
}

$errors = @($issues | Where-Object Level -eq 'ERROR')
$warns = @($issues | Where-Object Level -eq 'WARN')
$show = @($errors) + @($warns) | Select-Object -First $MaxShow
foreach ($x in $show) {
    $color = 'Yellow'; if ($x.Level -eq 'ERROR') { $color = 'Red' }
    Write-Host ('{0} {1} {2}: {3}' -f $x.Level, $x.File, $x.Key, $x.Msg) -ForegroundColor $color
}
if ($issues.Count -gt $MaxShow) { Write-Host ('... {0} more not shown (-MaxShow)' -f ($issues.Count - $MaxShow)) }
$summary = 'Files: {0}, rows: {1}, empty UA: {2}, errors: {3}, warnings: {4}' -f $files.Count, $rowCount, $emptyCount, $errors.Count, $warns.Count
if ($errors.Count -gt 0) { Write-Host $summary -ForegroundColor Red; exit 1 }
Write-Host $summary -ForegroundColor Green
exit 0
