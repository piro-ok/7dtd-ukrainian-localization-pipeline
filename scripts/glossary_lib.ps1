<#
.SYNOPSIS
Glossary helpers (dot-sourced by sdtd_lib.ps1; do not dot-source alone). ASCII only on purpose (no BOM needed).
glossary/glossary.json = { "global_settings": {...}, "terms": { "<EN term>": { "ua": ..., "status": ..., ... } } }
Term fields (empty ones are omitted):
  ua         approved/proposed Ukrainian form (base form: nominative singular / infinitive)
  status     approved | candidate | disputed   (approved = locked: change only via glossary/disputes.md, then -Force)
  pos        noun | verb | adj | phrase ...
  forms      accepted UA stems; the term counts as used when ANY of them starts a word in UA. Without forms: every word of `ua`
             with 4+ letters must appear, matched by its first ~70% (auto stem)
  forbidden  UA forms that must not be used where the EN text has the term (word-prefix match, case-insensitive)
  alt_ua     competing variants (disputed terms)
  tags, context, note, source (pz | 7dtd | manual)
EN matching: whole words, case-insensitive, markup stripped, simple plural/possessive folding (zombies ~ zombie, batteries ~ battery).
PITFALL: never use $dict.Keys on a deserialized dictionary - an entry named "Keys" (PZ has one) shadows the property. Use GetEnumerator().
#>

$script:SdtdTermFields = @('ua', 'status', 'pos', 'forms', 'forbidden', 'alt_ua', 'tags', 'context', 'note', 'source')
$script:SdtdTermListFields = @('forms', 'forbidden', 'alt_ua', 'tags')
$script:SdtdTermStatuses = @('approved', 'candidate', 'disputed')

if (-not ('SdtdTermMatcher' -as [type])) {
    Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Text;
using System.Text.RegularExpressions;
public class SdtdTermMatcher
{
    readonly Dictionary<string, List<int>> byFirst = new Dictionary<string, List<int>>(StringComparer.Ordinal);
    readonly List<string[]> toks = new List<string[]>();
    readonly Regex markup;
    static readonly Regex possessive = new Regex("['\u2019]s\\b", RegexOptions.IgnoreCase);

    public SdtdTermMatcher(string[] terms, string markupPattern)
    {
        markup = new Regex(markupPattern);
        for (int i = 0; i < terms.Length; i++)
        {
            string[] t = Tokenize(terms[i]).ToArray();
            toks.Add(t);
            if (t.Length == 0 || !HasLetter(t)) continue;
            List<int> l;
            if (!byFirst.TryGetValue(t[0], out l)) { l = new List<int>(); byFirst[t[0]] = l; }
            l.Add(i);
        }
    }

    public int TermCount { get { return toks.Count; } }

    // Number of tokens a term has after folding (0 = can never match).
    public int TokenCount(int i) { return HasLetter(toks[i]) ? toks[i].Length : 0; }

    static bool HasLetter(string[] t)
    {
        foreach (string w in t) foreach (char c in w) if (char.IsLetter(c)) return true;
        return false;
    }

    public List<string> Tokenize(string text)
    {
        var res = new List<string>();
        if (string.IsNullOrEmpty(text)) return res;
        text = markup.Replace(text, " ");
        text = possessive.Replace(text, "");
        var sb = new StringBuilder();
        foreach (char ch in text + " ")
        {
            if (char.IsLetterOrDigit(ch)) sb.Append(char.ToLowerInvariant(ch));
            else if (sb.Length > 0) { res.Add(Fold(sb.ToString())); sb.Length = 0; }
        }
        return res;
    }

    // Symmetric folding: applied to term and text alike, so it only has to be consistent, not linguistically right.
    public static string Fold(string w)
    {
        if (w.Length > 3 && w.EndsWith("s") && !w.EndsWith("ss") && !w.EndsWith("us") && !w.EndsWith("is")) w = w.Substring(0, w.Length - 1);
        // final "e" goes only after i / ch / sh (zombie ~ zombies, batteries ~ battery, workbenches ~ workbench, headache ~ headaches);
        // elsewhere it stays, else mode ~ mod, note ~ not. Not after x: axe ~ axes must keep matching (box ~ boxes does not).
        if (w.Length > 3 && (w.EndsWith("ie") || w.EndsWith("che") || w.EndsWith("she"))) w = w.Substring(0, w.Length - 1);
        if (w.Length > 2 && w.EndsWith("y")) w = w.Substring(0, w.Length - 1) + "i";
        return w;
    }

    // Indices of the terms found in text, in order of first occurrence, each once.
    public int[] Match(string text)
    {
        var t = Tokenize(text);
        var found = new List<int>();
        var seen = new HashSet<int>();
        for (int i = 0; i < t.Count; i++)
        {
            List<int> l;
            if (!byFirst.TryGetValue(t[i], out l)) continue;
            foreach (int ti in l)
            {
                string[] tt = toks[ti];
                if (i + tt.Length > t.Count) continue;
                bool ok = true;
                for (int j = 1; j < tt.Length; j++) if (t[i + j] != tt[j]) { ok = false; break; }
                if (ok && seen.Add(ti)) found.Add(ti);
            }
        }
        return found.ToArray();
    }

    // Like Match, but the longest match wins: an occurrence lying wholly inside a longer matched occurrence of another term
    // does not count ("Head Torch" hides "Torch"). A term is returned when at least one of its occurrences is not
    // hidden (a standalone "Torch" elsewhere in the text still counts). Partial overlaps count for both terms.
    // Used by the validator's term check only (Test-SdtdTermUse); Match stays the plain one for counts and usage reports.
    public int[] MatchOuter(string text)
    {
        var t = Tokenize(text);
        var occ = new List<int[]>(); // {term index, start token, token count}
        for (int i = 0; i < t.Count; i++)
        {
            List<int> l;
            if (!byFirst.TryGetValue(t[i], out l)) continue;
            foreach (int ti in l)
            {
                string[] tt = toks[ti];
                if (i + tt.Length > t.Count) continue;
                bool ok = true;
                for (int j = 1; j < tt.Length; j++) if (t[i + j] != tt[j]) { ok = false; break; }
                if (ok) occ.Add(new int[] { ti, i, tt.Length });
            }
        }
        var found = new List<int>();
        var seen = new HashSet<int>();
        foreach (int[] a in occ)
        {
            bool hidden = false;
            foreach (int[] b in occ)
            {
                if (b[2] > a[2] && b[1] <= a[1] && b[1] + b[2] >= a[1] + a[2]) { hidden = true; break; }
            }
            if (!hidden && seen.Add(a[0])) found.Add(a[0]);
        }
        return found.ToArray();
    }
}
'@
}

function Read-SdtdJsonFile {
    # Any JSON file -> Dictionary[string,object] / object[] (JavaScriptSerializer: fast, no size limit, keeps key order).
    param([Parameter(Mandatory = $true)][string]$Path)
    Add-Type -AssemblyName System.Web.Extensions
    $ser = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $ser.MaxJsonLength = [int]::MaxValue
    $ser.RecursionLimit = 100
    return , $ser.DeserializeObject([System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding($false))))
}

function ConvertTo-SdtdJsonString {
    param([string]$Value)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('"')
    foreach ($ch in $Value.ToCharArray()) {
        $c = [int]$ch
        if ($ch -eq '"') { [void]$sb.Append('\"') }
        elseif ($ch -eq '\') { [void]$sb.Append('\\') }
        elseif ($c -eq 10) { [void]$sb.Append('\n') }
        elseif ($c -eq 13) { [void]$sb.Append('\r') }
        elseif ($c -eq 9) { [void]$sb.Append('\t') }
        elseif ($c -lt 32) { [void]$sb.Append(('\u{0:x4}' -f $c)) }
        else { [void]$sb.Append($ch) }
    }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function ConvertTo-SdtdJsonValue {
    # Compact one-line JSON for strings, numbers, booleans, lists and dictionaries.
    param($Value)
    if ($null -eq $Value) { return 'null' }
    if ($Value -is [string]) { return ConvertTo-SdtdJsonString $Value }
    if ($Value -is [bool]) { if ($Value) { return 'true' } else { return 'false' } }
    if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]) { return ([string]$Value).Replace(',', '.') }
    if ($Value -is [System.Collections.IDictionary]) {
        $parts = foreach ($kv in $Value.GetEnumerator()) { (ConvertTo-SdtdJsonString ([string]$kv.Key)) + ': ' + (ConvertTo-SdtdJsonValue $kv.Value) }
        return '{' + (@($parts) -join ', ') + '}'
    }
    if ($Value -is [System.Collections.IEnumerable]) {
        $parts = foreach ($x in $Value) { ConvertTo-SdtdJsonValue $x }
        return '[' + (@($parts) -join ', ') + ']'
    }
    return ConvertTo-SdtdJsonString ([string]$Value)
}

function Test-SdtdHasKey {
    # OrderedDictionary has only Contains; Hashtable / Dictionary have ContainsKey.
    param($Dict, [string]$Key)
    if ($Dict -is [System.Collections.Specialized.OrderedDictionary]) { return $Dict.Contains($Key) }
    return $Dict.ContainsKey($Key)
}

function New-SdtdTermEntry {
    # Normalizes a raw term dictionary into an ordered hashtable: known fields first (fixed order), list fields as string[],
    # empty values dropped, unknown fields kept after the known ones.
    param($Raw)
    $e = [ordered]@{}
    foreach ($f in $script:SdtdTermFields) {
        if (-not (Test-SdtdHasKey $Raw $f)) { continue }
        $v = $Raw[$f]
        if ($script:SdtdTermListFields -contains $f) {
            $list = @(@($v) | Where-Object { $null -ne $_ -and [string]$_ -ne '' } | ForEach-Object { [string]$_ })
            if ($list.Count -gt 0) { $e[$f] = [string[]]$list }
        }
        elseif ($null -ne $v -and [string]$v -ne '') { $e[$f] = [string]$v }
    }
    foreach ($kv in $Raw.GetEnumerator()) {
        if ($script:SdtdTermFields -notcontains $kv.Key -and $null -ne $kv.Value) { $e[$kv.Key] = $kv.Value }
    }
    return $e
}

function New-SdtdGlossaryObject {
    param([string]$Path)
    $settings = [ordered]@{
        target_language = 'uk-UA'
        schema          = 'terms: key = EN term (case-insensitive unique). Fields: ua, status (approved|candidate|disputed), pos, forms[], forbidden[], alt_ua[], tags[], context, note, source. Details: scripts/glossary_lib.ps1. Edit with scripts/glossary.ps1 (Add/Import), not by hand.'
        calques         = 'Forbidden calques are enforced everywhere by scripts/ua_rules.ps1 (see .claude/rules/ua-style.md).'
    }
    $terms = New-Object 'System.Collections.Generic.Dictionary[string,object]' ([System.StringComparer]::OrdinalIgnoreCase)
    return [pscustomobject]@{ Path = $Path; Settings = $settings; Terms = $terms; Errors = (New-Object System.Collections.Generic.List[string]) }
}

function Import-SdtdGlossary {
    # Returns @{ Path; Settings (ordered); Terms (case-insensitive Dictionary EN -> ordered entry); Errors }. A missing file gives an empty glossary.
    param([Parameter(Mandatory = $true)][string]$Path)
    $g = New-SdtdGlossaryObject $Path
    if (-not (Test-Path -LiteralPath $Path)) { return $g }
    try { $raw = Read-SdtdJsonFile $Path } catch { $g.Errors.Add("glossary.json is not valid JSON: $($_.Exception.Message)"); return $g }
    if ($raw -isnot [System.Collections.IDictionary]) { $g.Errors.Add('glossary.json: top level must be an object'); return $g }
    if ($raw.ContainsKey('global_settings') -and $raw['global_settings'] -is [System.Collections.IDictionary]) {
        $g.Settings = [ordered]@{}
        foreach ($kv in $raw['global_settings'].GetEnumerator()) { $g.Settings[$kv.Key] = $kv.Value }
    }
    if ($raw.ContainsKey('terms') -and $raw['terms'] -is [System.Collections.IDictionary]) {
        foreach ($kv in $raw['terms'].GetEnumerator()) {
            if ($kv.Value -isnot [System.Collections.IDictionary]) { $g.Errors.Add("term '$($kv.Key)': value must be an object"); continue }
            if ($g.Terms.ContainsKey($kv.Key)) { $g.Errors.Add("term '$($kv.Key)' appears twice (keys are case-insensitive)"); continue }
            $g.Terms[$kv.Key] = New-SdtdTermEntry $kv.Value
        }
    }
    return $g
}

function Save-SdtdGlossary {
    # One term per line, terms sorted case-insensitively: small, readable git diffs. UTF-8 without BOM, CRLF.
    param([Parameter(Mandatory = $true)]$Glossary)
    Assert-SdtdWritable $Glossary.Path
    $nl = "`r`n"
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('{').Append($nl).Append('  "global_settings": {').Append($nl)
    $sk = @($Glossary.Settings.GetEnumerator())
    for ($i = 0; $i -lt $sk.Count; $i++) {
        [void]$sb.Append('    ').Append((ConvertTo-SdtdJsonString ([string]$sk[$i].Key))).Append(': ').Append((ConvertTo-SdtdJsonValue $sk[$i].Value))
        if ($i -lt $sk.Count - 1) { [void]$sb.Append(',') }
        [void]$sb.Append($nl)
    }
    [void]$sb.Append('  },').Append($nl).Append('  "terms": {').Append($nl)
    $names = New-Object System.Collections.Generic.List[string]
    foreach ($kv in $Glossary.Terms.GetEnumerator()) { $names.Add($kv.Key) }
    $arr = $names.ToArray()
    [Array]::Sort($arr, [System.StringComparer]::OrdinalIgnoreCase)
    for ($i = 0; $i -lt $arr.Length; $i++) {
        [void]$sb.Append('    ').Append((ConvertTo-SdtdJsonString $arr[$i])).Append(': ').Append((ConvertTo-SdtdJsonValue $Glossary.Terms[$arr[$i]]))
        if ($i -lt $arr.Length - 1) { [void]$sb.Append(',') }
        [void]$sb.Append($nl)
    }
    [void]$sb.Append('  }').Append($nl).Append('}').Append($nl)
    $dir = Split-Path -Parent $Glossary.Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($Glossary.Path, $sb.ToString(), (New-Object System.Text.UTF8Encoding($false)))
}

function New-SdtdTermMatcher {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$Terms)
    return [SdtdTermMatcher]::new([string[]]$Terms, [string]$script:SdtdMarkupRegex)
}

function Get-SdtdUaRegex {
    # Word-prefix regex for a UA stem / forbidden form (case-insensitive), cached.
    param([string]$Stem)
    if (-not $script:SdtdUaRxCache) { $script:SdtdUaRxCache = @{} }
    if (-not $script:SdtdUaRxCache.ContainsKey($Stem)) {
        $script:SdtdUaRxCache[$Stem] = New-Object regex ('(?<![\p{L}''])' + [regex]::Escape($Stem)), 'IgnoreCase'
    }
    return $script:SdtdUaRxCache[$Stem]
}

function Get-SdtdAutoStems {
    # Every word of `ua` with 4+ letters -> its first ceil(70%) letters (min 4).
    param([string]$Ua)
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($Ua, '\p{L}[\p{L}'']*')) {
        $w = $m.Value.TrimEnd("'")
        if ($w.Length -lt 4) { continue }
        $n = [Math]::Max(4, [int][Math]::Ceiling($w.Length * 0.7))
        if ($n -gt $w.Length) { $n = $w.Length }
        $out.Add($w.Substring(0, $n))
    }
    return $out.ToArray()   # unrolled: call as @(Get-SdtdAutoStems ...)
}

function New-SdtdTermChecker {
    # Precomputed matcher + per-term stems for the given statuses.
    param([Parameter(Mandatory = $true)]$Glossary, [string[]]$Statuses = @('approved'))
    $names = New-Object System.Collections.Generic.List[string]
    $info = New-Object System.Collections.Generic.List[object]
    foreach ($kv in $Glossary.Terms.GetEnumerator()) {
        $e = $kv.Value
        if ($Statuses -notcontains [string]$e['status']) { continue }
        $any = $false; $stems = @()
        if ($e.Contains('forms')) { $any = $true; $stems = @($e['forms']) } else { $stems = @(Get-SdtdAutoStems ([string]$e['ua'])) }
        $forb = @(); if ($e.Contains('forbidden')) { $forb = @($e['forbidden']) }
        $names.Add($kv.Key)
        $info.Add([pscustomobject]@{ Term = $kv.Key; Ua = [string]$e['ua']; Any = $any; Stems = $stems; Forbidden = $forb })
    }
    return [pscustomobject]@{ Matcher = (New-SdtdTermMatcher $names.ToArray()); Info = $info.ToArray() }
}

function Test-SdtdTermUse {
    # Problems for one row (call as @(Test-SdtdTermUse ...)): [pscustomobject]@{ Level; Term; Msg }. Forbidden form -> ERROR; term not found (by stems) -> WARN.
    param([Parameter(Mandatory = $true)]$Checker, [string]$English, [string]$Ukrainian)
    $res = New-Object System.Collections.Generic.List[object]
    if (-not $English -or -not $Ukrainian) { return }
    foreach ($i in $Checker.Matcher.MatchOuter($English)) {
        $t = $Checker.Info[$i]
        foreach ($f in $t.Forbidden) {
            $m = (Get-SdtdUaRegex $f).Match($Ukrainian)
            if ($m.Success) { $res.Add([pscustomobject]@{ Level = 'ERROR'; Term = $t.Term; Msg = ("glossary: '{0}' is forbidden for '{1}' (use '{2}')" -f $m.Value, $t.Term, $t.Ua) }) }
        }
        if ($t.Stems.Count -eq 0) { continue }
        $hits = @($t.Stems | Where-Object { (Get-SdtdUaRegex $_).IsMatch($Ukrainian) }).Count
        $ok = ($t.Any -and $hits -gt 0) -or (-not $t.Any -and $hits -eq $t.Stems.Count)
        if (-not $ok) { $res.Add([pscustomobject]@{ Level = 'WARN'; Term = $t.Term; Msg = ("glossary: '{0}' => '{1}' not found (stems: {2})" -f $t.Term, $t.Ua, ($t.Stems -join '|')) }) }
    }
    return $res.ToArray()
}
