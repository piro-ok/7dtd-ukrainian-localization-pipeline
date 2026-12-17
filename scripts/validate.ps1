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
-MarkupExceptions: csv Key,en_token,ua_token,reason (default glossary/markup_exceptions.csv; D-058). A listed key may carry the
listed UA {cvar(name:format)} token instead of the EN one; every entry is checked as safe for a .NET custom numeric format
(same cvar name, same ';' sections, same '#' count per section, no 0-9 . , % \ ' " : [ ] or Latin E/e in the UA format), an
invalid entry is an ERROR and does not apply. Anything not listed byte-for-byte stays a "markup differs" ERROR.
-Layer pack (default vanilla): the pack layer's chunks (default folder: its chunks_ua). The EN source is the layer's merged pack EN
(-PackEn, default: the PackEnCsv of paths.ps1, written by extract.ps1 -Layer pack) instead of vanilla, so "unknown key" and "stale
EN" are checked against it; the NoTranslate flag is not checked (mods set it unreliably, the game ignores it); a key the pack layer
left English (_skipped.csv next to the EN source: POI names) is an ERROR with its reason; an 'extra' folder holds keys the pack's
XML asks for but no file defines (same rules as D-026, against the pack EN source). Two more warnings, against the vanilla layer's
UA: the same EN is translated differently there; a vanilla key whose EN the pack changed still carries the UA of the old EN.
-Exceptions: csv layer,key,rule,reason,ref,date (default glossary/validate_exceptions.csv; step V1). A WARN of this layer whose
exact key and rule are listed counts as `expected` (own counter in the summary, shown with -ShowExpected) instead of a warning.
Rules: term:<Term> (approved term not found), identical, same-en, spaces, crude:<word>, and in the pack layer vanilla-diff,
retranslate. same-en (the warning names no key): expected when every key of every UA variant but one is listed. An ERROR is never
excused. A listed key + rule that excuses nothing = WARN 'stale exception' (with -Path: only keys of the checked files); a row
with a bad layer, an empty key, an unknown rule, no reason or a duplicate = ERROR.
Read-only: writes nothing. Exit code 1 when there are errors. UTF-8 WITH BOM (contains Cyrillic).
.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1 -Path .\chunks_ua\UI\UI_001.csv -AllowEmpty
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\validate.ps1 -Layer pack
#>
param([string]$Path, [switch]$AllowEmpty, [int]$MaxShow = 60, [string]$Glossary, [ValidateSet('vanilla', 'pack')][string]$Layer = 'vanilla',
    [string]$PackEn, [string]$MarkupExceptions, [string]$Exceptions, [switch]$ShowExpected)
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
# Rule = the exception rule a WARN can be excused by (empty: never excusable); Note = the exception that excused it.
function Add-Issue($Level, $File, $Key, $Msg, $Rule = '') {
    $issues.Add([pscustomobject]@{ Level = $Level; File = $File; Key = $Key; Msg = $Msg; Rule = $Rule; Variants = $null; Expected = $false; Note = '' })
}

# Glossary: approved terms only. Forbidden UA form in a row whose EN has the term = ERROR; term not found in UA = WARN.
if (-not $Glossary) { $Glossary = $L.GlossaryJson }
$termCheck = $null
if (Test-Path -LiteralPath $Glossary) {
    $gl = Import-SdtdGlossary $Glossary
    foreach ($e in $gl.Errors) { Add-Issue 'ERROR' 'glossary' '' $e }
    $termCheck = New-SdtdTermChecker -Glossary $gl -Statuses @('approved')
}

# Markup exceptions (D-058). In {cvar(name:format)} the text after ':' is a .NET custom numeric format: sections split by ';'
# (positive;negative;zero), '#' = the number, other text is shown as is. Returns '' when the pair is safe, else the reason.
function Test-CvarFormatPair([string]$En, [string]$Ua) {
    $rx = '^\{cvar\(([^:(){}]+):([^(){}]*)\)\}$'
    $me = [regex]::Match($En, $rx); $mu = [regex]::Match($Ua, $rx)
    if (-not $me.Success) { return 'en_token is not a {cvar(name:format)} token' }
    if (-not $mu.Success) { return 'ua_token is not a {cvar(name:format)} token' }
    if ($me.Groups[1].Value -cne $mu.Groups[1].Value) { return 'cvar name differs' }
    if ($En -ceq $Ua) { return 'ua_token equals en_token (no exception needed)' }
    $fu = $mu.Groups[2].Value
    $bad = [regex]::Match($fu, '[0-9.,%\x5C''":\[\]Ee‰]')
    if ($bad.Success) { return ("unsafe character '{0}' in the UA format" -f $bad.Value) }
    $se = $me.Groups[2].Value.Split(';'); $su = $fu.Split(';')
    if ($se.Count -ne $su.Count) { return ('sections differ: EN {0}, UA {1}' -f $se.Count, $su.Count) }
    for ($i = 0; $i -lt $se.Count; $i++) {
        if ($se[$i].Split('#').Count -ne $su[$i].Split('#').Count) { return ("'#' count differs in section {0}" -f ($i + 1)) }
    }
    return ''
}
if (-not $MarkupExceptions) { $MarkupExceptions = Join-Path $L.Glossary 'markup_exceptions.csv' }
$markupEx = @{}      # key -> list of @{ en; ua }
if (Test-Path -LiteralPath $MarkupExceptions) {
    foreach ($x in Import-Csv -Encoding UTF8 -LiteralPath $MarkupExceptions) {
        $why = Test-CvarFormatPair ([string]$x.en_token) ([string]$x.ua_token)
        if (-not $why -and -not ([string]$x.reason).Trim()) { $why = 'no reason given' }
        if ($why) { Add-Issue 'ERROR' 'markup_exceptions' $x.Key ('invalid markup exception: ' + $why); continue }
        if (-not $markupEx.ContainsKey($x.Key)) { $markupEx[$x.Key] = New-Object System.Collections.Generic.List[object] }
        $markupEx[$x.Key].Add(@{ en = [string]$x.en_token; ua = [string]$x.ua_token })
    }
}

# Validator exceptions (step V1): layer + exact key + rule; the rule names one WARN kind, see the help above.
$fullRun = -not $PSBoundParameters.ContainsKey('Path')
if (-not $Exceptions) { $Exceptions = Join-Path $L.Glossary 'validate_exceptions.csv' }
$vex = @{}           # "key|rule" (rule lower-case) -> exception
$vexHeader = 'layer,key,rule,reason,ref,date'
if (Test-Path -LiteralPath $Exceptions) {
    $vexFirst = [string](Get-Content -LiteralPath $Exceptions -TotalCount 1 -Encoding UTF8)
    $vexFirst = $vexFirst.TrimStart([char]0xFEFF)
    if ($vexFirst -ne $vexHeader) { Add-Issue 'ERROR' 'validate_exceptions' '' ("header must be '{0}', found '{1}'" -f $vexHeader, $vexFirst) }
    else {
        foreach ($x in Import-Csv -Encoding UTF8 -LiteralPath $Exceptions) {
            $xl = ([string]$x.layer).Trim(); $xk = ([string]$x.key).Trim(); $xr = ([string]$x.rule).Trim()
            $why = ''
            if ($xl -ne 'vanilla' -and $xl -ne 'pack') { $why = "layer must be vanilla or pack, found '$xl'" }
            elseif ($xl -ne $Layer) { continue }
            elseif (-not $xk) { $why = 'empty key' }
            elseif ($xr -notmatch '^(term:\S.*|identical|same-en|spaces|vanilla-diff|retranslate|crude:\S+)$') { $why = "unknown rule '$xr'" }
            elseif (-not $isPack -and ($xr -eq 'vanilla-diff' -or $xr -eq 'retranslate')) { $why = "rule '$xr' exists only in the pack layer" }
            elseif (-not ([string]$x.reason).Trim()) { $why = 'no reason given' }
            $id = $xk + '|' + $xr.ToLowerInvariant()
            if (-not $why -and $vex.ContainsKey($id)) { $why = "duplicate exception (rule '$xr')" }
            if ($why) { Add-Issue 'ERROR' 'validate_exceptions' $xk ('invalid exception: ' + $why); continue }
            $vex[$id] = [pscustomobject]@{ Key = $xk; Rule = $xr; Reason = ([string]$x.reason).Trim(); Ref = ([string]$x.ref).Trim(); Used = $false }
        }
    }
}

$files = Get-SdtdChunkFiles $Path
if ($files.Count -eq 0) { Write-Host "No chunk files under $Path" -ForegroundColor Yellow; exit 0 }

$seen = @{}          # key -> file
$enToUa = @{}        # english -> @{ ua -> list of keys }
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
        if ($te -cne $tu -and $markupEx.ContainsKey($k)) {
            # D-058: a listed UA cvar token counts as its EN token, only when the EN really has that token
            $uaT = $ua
            foreach ($x in $markupEx[$k]) { if (([string]$v.english).Contains($x.en)) { $uaT = $uaT.Replace($x.ua, $x.en) } }
            $tu = Get-SdtdTokens $uaT
        }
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
        if ($m.Success) { Add-Issue 'WARN' $rel $k ("crude word '{0}' is above the register ceiling (disputes.md D-001): soften or open a dispute" -f $m.Value) ('crude:' + $m.Value.ToLowerInvariant()) }
        # D-040 B (user 2026-12-04): Twitch chat commands stay English: UA must equal EN, no glossary term check, no 'identical' warning.
        $isTwitchCmd = ($k -match '^TwitchAction_\w+Command$' -or $k -match '^TwitchCommand_')
        if ($termCheck -and -not $isTwitchCmd) { foreach ($p in @(Test-SdtdTermUse -Checker $termCheck -English $v.english -Ukrainian $uaWords)) {
                $tr = ''; if ($p.Level -eq 'WARN') { $tr = 'term:' + $p.Term }
                Add-Issue $p.Level $rel $k $p.Msg $tr
            }
        }
        $enLead = $v.english.Length - $v.english.TrimStart().Length; $uaLead = $ua.Length - $ua.TrimStart().Length
        $enTrail = $v.english.Length - $v.english.TrimEnd().Length; $uaTrail = $ua.Length - $ua.TrimEnd().Length
        if ($enLead -ne $uaLead -or $enTrail -ne $uaTrail) { Add-Issue 'WARN' $rel $k 'leading/trailing spaces differ from EN' 'spaces' }
        if ($isTwitchCmd) {
            if ($ua -cne $v.english) { Add-Issue 'ERROR' $rel $k 'Twitch chat command must stay English (disputes D-040 B): UA = EN' }
        }
        elseif ($ua -ceq $v.english -and $v.english -match '\p{L}{4,}') { Add-Issue 'WARN' $rel $k 'UA identical to EN' 'identical' }
        if ($isPack -and -not $isExtra) {
            # consistency with the vanilla layer: the same EN text, and a vanilla key whose EN the pack changed
            if ($vanUaByEn.ContainsKey($v.english) -and -not $vanUaByEn[$v.english].Contains($ua)) {
                Add-Issue 'WARN' $rel $k ('same EN translated differently in the vanilla layer: ' + ($vanUaByEn[$v.english] -join ' | ')) 'vanilla-diff'
            }
            if ([string]$v.class -like 'vanilla-changed*' -and $vanUaByKey.ContainsKey($k) -and $vanUaByKey[$k] -ceq $ua) {
                Add-Issue 'WARN' $rel $k 'UA equals the vanilla UA of the old EN (the pack changed this EN: re-translate)' 'retranslate'
            }
        }
        if (-not $enToUa.ContainsKey($en)) { $enToUa[$en] = @{} }
        if (-not $enToUa[$en].ContainsKey($ua)) { $enToUa[$en][$ua] = New-Object System.Collections.Generic.List[string] }
        $enToUa[$en][$ua].Add($k)
    }
}

foreach ($en in $enToUa.Keys) {
    if ($enToUa[$en].Count -gt 1) {
        $variants = ($enToUa[$en].GetEnumerator() | ForEach-Object { '{0} ({1})' -f $_.Key, $_.Value[0] }) -join ' | '
        Add-Issue 'WARN' '' '' ("same EN '{0}' translated differently: {1}" -f $en, $variants) 'same-en'
        $issues[$issues.Count - 1].Variants = @($enToUa[$en].Values | ForEach-Object { , $_.ToArray() })
    }
}

# Exceptions: mark excused warnings, then report exceptions that excuse nothing
function Get-VexNote($e) { $n = 'exception: ' + $e.Reason; if ($e.Ref) { $n += ' (' + $e.Ref + ')' }; return $n }
foreach ($x in $issues) {
    if ($x.Level -ne 'WARN' -or -not $x.Rule) { continue }
    if ($x.Rule -eq 'same-en') {
        # expected when all keys of all variants but one (the main one) are listed as same-en
        $vars = @($x.Variants)
        for ($mi = 0; $mi -lt $vars.Count -and -not $x.Expected; $mi++) {
            $all = $true
            for ($j = 0; $j -lt $vars.Count -and $all; $j++) {
                if ($j -eq $mi) { continue }
                foreach ($kk in $vars[$j]) { if (-not $vex.ContainsKey($kk + '|same-en')) { $all = $false; break } }
            }
            if ($all) { $x.Expected = $true; $x.Note = 'exception: same-en for every key but those of variant ' + ($mi + 1) }
        }
        # a partly covering same-en exception is in use (the warning stays and shows it), not stale
        foreach ($vv in $vars) { foreach ($kk in $vv) { if ($vex.ContainsKey($kk + '|same-en')) { $vex[$kk + '|same-en'].Used = $true } } }
        continue
    }
    $id = $x.Key + '|' + $x.Rule.ToLowerInvariant()
    if ($vex.ContainsKey($id)) { $x.Expected = $true; $vex[$id].Used = $true; $x.Note = Get-VexNote $vex[$id] }
}
foreach ($e in @($vex.Values | Sort-Object Key, Rule)) {
    if ($e.Used) { continue }
    if ($seen.ContainsKey($e.Key)) { Add-Issue 'WARN' 'validate_exceptions' $e.Key ("stale exception: rule '{0}' excuses nothing (fixed? remove the row)" -f $e.Rule) }
    elseif ($fullRun) { Add-Issue 'WARN' 'validate_exceptions' $e.Key ("stale exception: rule '{0}', key is in no chunk of this layer (remove the row)" -f $e.Rule) }
}

$errors = @($issues | Where-Object Level -eq 'ERROR')
$warns = @($issues | Where-Object { $_.Level -eq 'WARN' -and -not $_.Expected })
$expectedW = @($issues | Where-Object { $_.Level -eq 'WARN' -and $_.Expected })
$show = @($errors) + @($warns) | Select-Object -First $MaxShow
foreach ($x in $show) {
    $color = 'Yellow'; if ($x.Level -eq 'ERROR') { $color = 'Red' }
    Write-Host ('{0} {1} {2}: {3}' -f $x.Level, $x.File, $x.Key, $x.Msg) -ForegroundColor $color
}
$shown = $errors.Count + $warns.Count
if ($shown -gt $MaxShow) { Write-Host ('... {0} more not shown (-MaxShow)' -f ($shown - $MaxShow)) }
if ($ShowExpected) { foreach ($x in $expectedW) { Write-Host ('EXPECTED {0} {1}: {2} [{3}]' -f $x.File, $x.Key, $x.Msg, $x.Note) -ForegroundColor DarkGray } }
$summary = 'Files: {0}, rows: {1}, empty UA: {2}, errors: {3}, warnings: {4}, expected: {5}' -f $files.Count, $rowCount, $emptyCount, $errors.Count, $warns.Count, $expectedW.Count
if ($errors.Count -gt 0) { Write-Host $summary -ForegroundColor Red; exit 1 }
Write-Host $summary -ForegroundColor Green
exit 0
