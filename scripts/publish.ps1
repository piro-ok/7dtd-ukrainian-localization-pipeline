<#
.SYNOPSIS
Builds the public showcase repository from this private workbench: only what publish/<repo>/manifest.json allows, checked for
third-party text, personal data and forbidden code. Never pushes.

.DESCRIPTION
Adapted from lab_publish.ps1 of the author's Project Zomboid workbench (2026-12-10, with the user's OK); differences: third-party
sources are CSV / XML / plain text / JSON by format, a second check for runs of words (fragments, not only whole values), and
"forbidden_patterns". The workbench stays private; a public repository is a separate folder with its own git, filled only by
this script. -Repo <folder under publish\> or -Manifest <file>; -Action check without either checks every manifest (the gate).

Manifest fields:
  include / exclude          globs, repo-relative, forward slashes; exclude wins. Only files git tracks (or new, not ignored).
  replace                    [{from, to}]: a public variant file (from) published under another path (to), e.g. the README.
  path_map                   [{from, to}]: a path prefix replaced in the public copy.
  third_party_sources        [{glob, format: csv|xml|text|json, columns: [names] (csv only; default every column), runs: bool}]
  third_party_min_chars / third_party_min_words   whole-value index: a value this long or longer found in a file = ERROR.
  run_words                  N: any N consecutive words of a value from a source with "runs": true = WARNING (a fragment;
                             0 = off). Read every warning: a fragment of a game or mod line is still that line.
  forbidden_patterns         [{pattern, why}]: regex on every published file = ERROR (e.g. third-party code never published).
  allow                      [{file, pattern, why}]: a finding in a matching file whose matched text matches pattern = allowed.
  license                    "all-rights-reserved" = no LICENSE file on purpose; another value needs license_file.
  max_file_kb                bigger published file = warning.
  name / target              target folder (default: a folder named after "name" next to the workbench folder).

  -Action check     lists the published files and scans each one: (a) file from an excluded folder; (b) third-party text
                    (whole values = error, runs = warning); (c) personal data: e-mail, Windows user name and git user.name /
                    user.email (read at run time, never stored here), user profile paths, absolute local paths (drive letter or
                    Git Bash drive folder), SteamID64, password / token / secret assignments = error; (d) forbidden patterns =
                    error; (e) size = warning. Exit 1 on any error.
  -Action export    check, then refuses on errors, on uncommitted changes in published files or an empty "license"; copies
                    byte for byte into the target (outside the repo; empty, new, or a previous export with publish_report.md:
                    then everything but .git is replaced), writes publish_report.md (source commit, SHA-256 per file).
                    -Commit makes a local commit in the target (git init on first use). Never pushes.
  -Action selftest  made-up fixtures only (nothing from a game or a mod): every check fires and a clean file passes.
ASCII only.
.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\publish.ps1 -Action check
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\publish.ps1 -Action export -Repo 7dtd-ukrainian-localization-pipeline -Commit
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory = $true)][ValidateSet('check', 'export', 'selftest')][string]$Action,
    [Alias('Repo')][string]$PublicRepo,   # not $Repo: PowerShell names ignore case and $root is the workbench path
    [string]$Target,
    [switch]$Commit,
    [string]$Manifest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8 = New-Object Text.UTF8Encoding($false)
try { [Console]::OutputEncoding = $utf8 } catch { }

if (-not ('SdtdPublishIndex' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;

public class SdtdPublishHit { public int Line; public string Snippet; public string Source; public bool IsRun; }

// Third-party text index. Whole values: matched word by word (case-insensitive, punctuation and escapes ignored).
// Runs: every N consecutive words of a value, stored as 64-bit hashes (memory), reported once per line and source.
public class SdtdPublishIndex {
    static readonly Regex Word = new Regex("[\\p{L}\\p{N}]+", RegexOptions.Compiled);
    static readonly Regex Esc = new Regex("\\\\(u[0-9a-fA-F]{4}|.)", RegexOptions.Compiled);
    static readonly Regex JsonValue = new Regex("\"((?:[^\"\\\\]|\\\\.)*)\"", RegexOptions.Compiled);
    static readonly Regex XmlAttr = new Regex("=\\s*\"([^\"]*)\"|=\\s*'([^']*)'", RegexOptions.Compiled);
    static readonly Regex XmlText = new Regex(">([^<]+)<", RegexOptions.Compiled);
    static readonly Regex XmlComment = new Regex("<!--(.*?)-->", RegexOptions.Compiled | RegexOptions.Singleline);
    readonly int minChars, minWords, runWords;
    readonly Dictionary<string, List<string[]>> byHead = new Dictionary<string, List<string[]>>();
    readonly Dictionary<string, string> origin = new Dictionary<string, string>();
    readonly HashSet<string> seen = new HashSet<string>();
    readonly Dictionary<ulong, int> runs = new Dictionary<ulong, int>();
    readonly List<string> sources = new List<string>();
    public int Count { get { return seen.Count; } }
    public int RunCount { get { return runs.Count; } }
    public SdtdPublishIndex(int minChars, int minWords, int runWords) { this.minChars = minChars; this.minWords = minWords; this.runWords = runWords; }

    public static string Unescape(string s) {
        return Esc.Replace(s, m => {
            string g = m.Groups[1].Value;
            if (g.Length == 5 && g[0] == 'u') return ((char)int.Parse(g.Substring(1), NumberStyles.HexNumber)).ToString();
            if (g == "n" || g == "r" || g == "t") return " ";
            return g;
        });
    }
    static string[] Words(string s) {
        MatchCollection mc = Word.Matches(s);
        string[] r = new string[mc.Count];
        for (int i = 0; i < mc.Count; i++) r[i] = mc[i].Value.ToLowerInvariant();
        return r;
    }
    static ulong Hash(string[] w, int at, int n) {
        ulong h = 14695981039346656037UL;
        for (int k = 0; k < n; k++) {
            if (k > 0) { h ^= 32; h *= 1099511628211UL; }
            foreach (char c in w[at + k]) { h ^= c; h *= 1099511628211UL; }
        }
        return h;
    }
    static int Lettered(string[] w, int at, int n) {
        int c = 0;
        for (int k = at; k < at + n; k++) { foreach (char ch in w[k]) { if (char.IsLetter(ch)) { c++; break; } } }
        return c;
    }
    int SourceId(string source) {
        int i = sources.Count - 1;
        if (i >= 0 && sources[i] == source) return i;
        sources.Add(source); return sources.Count - 1;
    }

    public void AddValue(string value, string source, bool withRuns) {
        if (string.IsNullOrEmpty(value)) return;
        string v = Unescape(value);
        string[] w = Words(v);
        if (withRuns && runWords > 0 && w.Length >= runWords) {
            int sid = -1;
            for (int i = 0; i + runWords <= w.Length; i++) {
                if (Lettered(w, i, runWords) < runWords - 1) continue;   // numbers / tokens are not text
                int len = 0; for (int k = i; k < i + runWords; k++) len += w[k].Length;
                if (len < 18) continue;                                     // very short words only: too generic
                ulong h = Hash(w, i, runWords);
                if (!runs.ContainsKey(h)) { if (sid < 0) sid = SourceId(source); runs[h] = sid; }
            }
        }
        if (v.Trim().Length < minChars) return;
        if (w.Length < minWords || Lettered(w, 0, w.Length) < minWords) return;
        string all = string.Join(" ", w);
        if (!seen.Add(all)) return;
        string head = string.Join(" ", w, 0, minWords);
        List<string[]> l;
        if (!byHead.TryGetValue(head, out l)) { l = new List<string[]>(); byHead[head] = l; }
        l.Add(w);
        origin[all] = source;
    }

    // CSV with quoted fields, doubled quotes and line breaks inside quotes. columns == null: every column.
    public void AddCsv(string text, string source, string[] columns, bool withRuns) {
        List<List<string>> rows = ParseCsv(text);
        if (rows.Count == 0) return;
        List<int> idx = new List<int>();
        List<string> hdr = rows[0];
        for (int i = 0; i < hdr.Count; i++) {
            if (columns == null) { idx.Add(i); continue; }
            foreach (string c in columns) { if (string.Equals(c, hdr[i].Trim(), StringComparison.OrdinalIgnoreCase)) { idx.Add(i); break; } }
        }
        for (int r = 1; r < rows.Count; r++) {
            foreach (int i in idx) { if (i < rows[r].Count) AddValue(rows[r][i], source, withRuns); }
        }
    }
    public static List<List<string>> ParseCsv(string t) {
        List<List<string>> rows = new List<List<string>>();
        List<string> row = new List<string>();
        StringBuilder sb = new StringBuilder();
        bool q = false;
        for (int i = 0; i < t.Length; i++) {
            char c = t[i];
            if (q) {
                if (c == '"') { if (i + 1 < t.Length && t[i + 1] == '"') { sb.Append('"'); i++; } else q = false; }
                else sb.Append(c);
            }
            else if (c == '"') q = true;
            else if (c == ',') { row.Add(sb.ToString()); sb.Length = 0; }
            else if (c == '\n') { row.Add(sb.ToString()); sb.Length = 0; rows.Add(row); row = new List<string>(); }
            else if (c != '\r') sb.Append(c);
        }
        if (sb.Length > 0 || row.Count > 0) { row.Add(sb.ToString()); rows.Add(row); }
        return rows;
    }
    // XML: every attribute value, every text node, every comment.
    public void AddXml(string text, string source, bool withRuns) {
        foreach (Match m in XmlAttr.Matches(text)) AddValue(System.Net.WebUtility.HtmlDecode(m.Groups[1].Value + m.Groups[2].Value), source, withRuns);
        foreach (Match m in XmlText.Matches(text)) AddValue(System.Net.WebUtility.HtmlDecode(m.Groups[1].Value), source, withRuns);
        foreach (Match m in XmlComment.Matches(text)) AddValue(m.Groups[1].Value, source, withRuns);
    }
    public void AddLines(string text, string source, bool withRuns) {
        foreach (string line in text.Split('\n')) AddValue(line.TrimEnd('\r'), source, withRuns);
    }
    public void AddJson(string text, string source, bool withRuns) {
        foreach (Match m in JsonValue.Matches(text)) AddValue(m.Groups[1].Value, source, withRuns);
    }

    // Every indexed value that occurs in text (IsRun = false) and every run (IsRun = true); Line = 1-based line of the first word.
    public List<SdtdPublishHit> Scan(string text) {
        string t = Unescape(text);
        MatchCollection mc = Word.Matches(t);
        int n = mc.Count;
        string[] w = new string[n]; int[] line = new int[n];
        int ln = 1, pos = 0;
        for (int i = 0; i < n; i++) {
            int idx = mc[i].Index;
            for (; pos < idx; pos++) if (t[pos] == '\n') ln++;
            w[i] = mc[i].Value.ToLowerInvariant(); line[i] = ln;
        }
        List<SdtdPublishHit> hits = new List<SdtdPublishHit>();
        HashSet<string> reported = new HashSet<string>();
        for (int i = 0; i + minWords <= n; i++) {
            List<string[]> l;
            if (!byHead.TryGetValue(string.Join(" ", w, i, minWords), out l)) continue;
            foreach (string[] cand in l) {
                if (i + cand.Length > n) continue;
                bool ok = true;
                for (int k = minWords; k < cand.Length; k++) if (w[i + k] != cand[k]) { ok = false; break; }
                if (!ok) continue;
                string all = string.Join(" ", cand);
                if (!reported.Add(all + "@" + line[i])) continue;
                SdtdPublishHit h = new SdtdPublishHit();
                h.Line = line[i]; h.Snippet = all.Length > 70 ? all.Substring(0, 70) + "..." : all; h.Source = origin[all];
                hits.Add(h);
            }
        }
        if (runWords > 0) {
            for (int i = 0; i + runWords <= n; i++) {
                int sid;
                if (!runs.TryGetValue(Hash(w, i, runWords), out sid)) continue;
                if (!reported.Add("run@" + line[i] + "@" + sid)) continue;
                SdtdPublishHit h = new SdtdPublishHit();
                h.Line = line[i]; h.Snippet = string.Join(" ", w, i, runWords); h.Source = sources[sid]; h.IsRun = true;
                hits.Add(h);
            }
        }
        return hits;
    }
}
'@
}

function Convert-GlobToRegex([string]$g) {
    $sb = New-Object Text.StringBuilder('^')
    $i = 0
    while ($i -lt $g.Length) {
        $c = $g[$i]
        if ($c -eq '*') {
            if ($i + 1 -lt $g.Length -and $g[$i + 1] -eq '*') {
                if ($i + 2 -lt $g.Length -and $g[$i + 2] -eq '/') { [void]$sb.Append('(?:.*/)?'); $i += 3; continue }
                [void]$sb.Append('.*'); $i += 2; continue
            }
            [void]$sb.Append('[^/]*')
        }
        elseif ($c -eq '?') { [void]$sb.Append('[^/]') }
        elseif ($c -eq '{') { [void]$sb.Append('(?:') }
        elseif ($c -eq '}') { [void]$sb.Append(')') }
        elseif ($c -eq ',') { [void]$sb.Append('|') }
        else { [void]$sb.Append([regex]::Escape([string]$c)) }
        $i++
    }
    [void]$sb.Append('$')
    return $sb.ToString()
}
function Test-AnyGlob([string]$path, $regexes) {
    foreach ($r in $regexes) { if ($path -match $r) { return $true } }
    return $false
}
function Get-GitFiles([string]$dir) {
    $out = & git -C $dir ls-files --cached --others --exclude-standard
    if ($LASTEXITCODE -ne 0) { throw "git ls-files failed in $dir" }
    return @($out | Where-Object { $_ } | Sort-Object -Unique)
}

# Personal-data patterns. Names are read at run time (Windows user, git config), never written into this file.
function Get-PersonalRules([string]$dir) {
    $rules = New-Object System.Collections.Generic.List[object]
    $rules.Add(@{ Name = 'e-mail'; Rx = '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' })
    $rules.Add(@{ Name = 'user profile path'; Rx = '(?i)[A-Za-z]:[\\/]+Users[\\/]+[^\\/\s"''`]+' })
    $rules.Add(@{ Name = 'absolute local path'; Rx = '(?<![A-Za-z0-9])[A-Za-z]:[\\/][A-Za-z0-9_.-]{3,}' })
    $rules.Add(@{ Name = 'absolute local path (Git Bash)'; Rx = '(?<![\w.:/~$-])/[a-z]/[A-Za-z][A-Za-z0-9_.-]{2,}' })
    $rules.Add(@{ Name = 'SteamID64'; Rx = '(?<!\d)7656119\d{10}(?!\d)' })
    $rules.Add(@{ Name = 'secret assignment'; Rx = '(?i)(?<![$\w.-])(?:rcon_?password|password|passwd|secret|api[_-]?key|access[_-]?token|auth[_-]?token)\s*[=:]\s*["'']?(?![<$({%])[^\s"''<>]{4,}' })
    $names = @()
    if ($env:USERNAME) { $names += $env:USERNAME }
    foreach ($k in @('user.name', 'user.email')) {
        $v = & git -C $dir config --get $k 2>$null
        if ($LASTEXITCODE -eq 0 -and $v) { $names += ([string]$v).Trim() }
    }
    foreach ($nm in ($names | Where-Object { $_.Length -ge 3 } | Sort-Object -Unique)) {
        $rules.Add(@{ Name = 'personal name (user / git config)'; Rx = '(?i)(?<![A-Za-z0-9])' + [regex]::Escape($nm) + '(?![A-Za-z0-9])' })
    }
    return $rules
}

# Findings: @{ Kind = error|warning|allowed; File; Line; Text }
function Invoke-Scan($files, [string]$dir, $index, $personal, $forbidden, $allow, [int]$maxKb) {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($f in $files) {
        $full = Join-Path $dir ($f.Source -replace '/', '\')
        $rel = $f.Dest
        $len = (Get-Item -LiteralPath $full).Length
        if ($maxKb -gt 0 -and $len -gt $maxKb * 1024) { $res.Add(@{ Kind = 'warning'; File = $rel; Line = 0; Text = ('size ' + [int]($len / 1024) + ' KB > ' + $maxKb + ' KB') }) }
        $text = [IO.File]::ReadAllText($full, $utf8)
        $found = New-Object System.Collections.Generic.List[object]
        if ($index) {
            foreach ($h in $index.Scan($text)) {
                if ($h.IsRun) { $found.Add(@{ Line = $h.Line; What = 'third-party run'; Text = ($h.Snippet + '  [from ' + $h.Source + ']'); Match = $h.Snippet; Kind = 'warning' }) }
                else { $found.Add(@{ Line = $h.Line; What = 'third-party text'; Text = ($h.Snippet + '  [from ' + $h.Source + ']'); Match = $h.Snippet; Kind = 'error' }) }
            }
        }
        $lines = $text -split "`n"
        for ($i = 0; $i -lt $lines.Count; $i++) {
            foreach ($r in $personal) {
                foreach ($m in [regex]::Matches($lines[$i], $r.Rx)) { $found.Add(@{ Line = $i + 1; What = $r.Name; Text = $m.Value; Match = $m.Value; Kind = 'error' }) }
            }
            foreach ($fp in $forbidden) {
                foreach ($m in [regex]::Matches($lines[$i], $fp.Pattern)) { $found.Add(@{ Line = $i + 1; What = ('forbidden (' + $fp.Why + ')'); Text = $m.Value; Match = $m.Value; Kind = 'error' }) }
            }
        }
        foreach ($x in $found) {
            $kind = $x.Kind; $why = ''
            foreach ($a in $allow) {
                if ($rel -match $a.FileRx -and $x.Match -match $a.Pattern) { $kind = 'allowed'; $why = $a.Why; break }
            }
            $t = $x.What + ': ' + $x.Text
            if ($why) { $t += '  (allowed: ' + $why + ')' }
            $res.Add(@{ Kind = $kind; File = $rel; Line = $x.Line; Text = $t })
        }
    }
    return $res
}

function Read-Manifest([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) { throw "manifest not found: $path" }
    $m = [IO.File]::ReadAllText($path, $utf8) | ConvertFrom-Json
    $allow = @()
    foreach ($a in @($m.allow)) {
        if (-not $a) { continue }
        if (-not $a.file -or -not $a.pattern -or -not $a.why) { throw 'every "allow" entry needs file, pattern and why' }
        $allow += @{ FileRx = (Convert-GlobToRegex $a.file); Pattern = $a.pattern; Why = $a.why }
    }
    $forbidden = @()
    foreach ($fp in @($m.forbidden_patterns)) {
        if (-not $fp) { continue }
        if (-not $fp.pattern -or -not $fp.why) { throw 'every "forbidden_patterns" entry needs pattern and why' }
        $forbidden += @{ Pattern = $fp.pattern; Why = $fp.why }
    }
    foreach ($s in @($m.third_party_sources)) {
        if (-not $s) { continue }
        if (-not $s.glob -or @('csv', 'xml', 'text', 'json') -notcontains [string]$s.format) { throw 'every "third_party_sources" entry needs glob and format csv|xml|text|json' }
    }
    return @{ Raw = $m; Allow = $allow; Forbidden = $forbidden }
}

function Get-PublishSet([string]$dir, $m) {
    $inc = @($m.include | ForEach-Object { Convert-GlobToRegex $_ })
    $exc = @($m.exclude | ForEach-Object { Convert-GlobToRegex $_ })
    $all = Get-GitFiles $dir
    $set = New-Object System.Collections.Generic.List[object]
    $blocked = New-Object System.Collections.Generic.List[string]
    foreach ($p in $all) {
        if (-not (Test-AnyGlob $p $inc)) { continue }
        if (Test-AnyGlob $p $exc) { $blocked.Add($p); continue }
        if (-not (Test-Path -LiteralPath (Join-Path $dir $p))) { continue }   # deleted in the working tree
        $dest = $p
        foreach ($pm in @($m.path_map)) {
            if ($pm -and $dest.StartsWith([string]$pm.from, [StringComparison]::Ordinal)) { $dest = [string]$pm.to + $dest.Substring(([string]$pm.from).Length); break }
        }
        $set.Add(@{ Source = $p; Dest = $dest })
    }
    foreach ($r in @($m.replace)) {
        if (-not $r) { continue }
        if (-not (Test-Path -LiteralPath (Join-Path $dir $r.from))) { throw "replace source missing: $($r.from)" }
        $existing = @($set | Where-Object { $_.Dest -eq $r.to })
        foreach ($e in $existing) { [void]$set.Remove($e) }
        $set.Add(@{ Source = [string]$r.from; Dest = [string]$r.to })
    }
    return @{ Files = $set; Blocked = $blocked; All = $all }
}

function New-ThirdPartyIndex([string]$dir, $m, $all) {
    $runN = 0
    if ($m.run_words) { $runN = [int]$m.run_words }
    $idx = New-Object SdtdPublishIndex([int]$m.third_party_min_chars, [int]$m.third_party_min_words, $runN)
    $n = 0
    foreach ($s in @($m.third_party_sources)) {
        if (-not $s) { continue }
        $rx = Convert-GlobToRegex ([string]$s.glob)
        $cols = $null
        if ($s.columns) { $cols = [string[]]@($s.columns) }
        $withRuns = [bool]$s.runs
        foreach ($p in $all) {
            if ($p -notmatch $rx) { continue }
            $full = Join-Path $dir ($p -replace '/', '\')
            if (-not (Test-Path -LiteralPath $full)) { continue }
            $text = [IO.File]::ReadAllText($full, $utf8)
            switch ([string]$s.format) {
                'csv' { $idx.AddCsv($text, $p, $cols, $withRuns) }
                'xml' { $idx.AddXml($text, $p, $withRuns) }
                'text' { $idx.AddLines($text, $p, $withRuns) }
                'json' { $idx.AddJson($text, $p, $withRuns) }
            }
            $n++
        }
    }
    return @{ Index = $idx; Files = $n }
}

function Write-Findings($findings) {
    foreach ($k in @('error', 'warning', 'allowed')) {
        $sel = @($findings | Where-Object { $_.Kind -eq $k })
        if ($sel.Count -eq 0) { continue }
        Write-Output ''
        Write-Output ('== ' + $k.ToUpper() + ' (' + $sel.Count + ')')
        foreach ($x in $sel) { Write-Output ('  ' + $x.File + ':' + $x.Line + '  ' + $x.Text) }
    }
}

function Invoke-Check([string]$dir, [string]$manifestPath) {
    $man = Read-Manifest $manifestPath
    $m = $man.Raw
    $ps = Get-PublishSet $dir $m
    Write-Output ('Published files: ' + $ps.Files.Count + '; excluded by the deny list: ' + $ps.Blocked.Count)
    $bi = New-ThirdPartyIndex $dir $m $ps.All
    Write-Output ('Third-party values indexed: ' + $bi.Index.Count + ', runs of ' + [int]$m.run_words + ' words: ' + $bi.Index.RunCount + ', from ' + $bi.Files + ' files')
    $personal = Get-PersonalRules $dir
    $findings = New-Object System.Collections.Generic.List[object]
    foreach ($x in @(Invoke-Scan $ps.Files $dir $bi.Index $personal $man.Forbidden $man.Allow ([int]$m.max_file_kb))) { $findings.Add($x) }
    $excRx = @($m.exclude | ForEach-Object { Convert-GlobToRegex $_ })
    foreach ($f in $ps.Files) {
        if ((Test-AnyGlob $f.Source $excRx) -and $f.Source -notmatch '^publish/') { $findings.Add(@{ Kind = 'error'; File = $f.Dest; Line = 0; Text = 'file from an excluded folder' }) }
    }
    Write-Findings $findings
    $err = @($findings | Where-Object { $_.Kind -eq 'error' }).Count
    $warn = @($findings | Where-Object { $_.Kind -eq 'warning' }).Count
    return @{ Errors = $err; Warnings = $warn; Set = $ps; Manifest = $m }
}

function Get-Manifests {
    if ($Manifest) { return @([IO.Path]::GetFullPath($Manifest)) }
    if ($PublicRepo) { return @(Join-Path $root ('publish\' + $PublicRepo + '\manifest.json')) }
    return @(Get-ChildItem -Path (Join-Path $root 'publish') -Filter manifest.json -Recurse -ErrorAction SilentlyContinue |
        Sort-Object FullName | ForEach-Object { $_.FullName })
}

switch ($Action) {
    'check' {
        $manifests = @(Get-Manifests)
        if ($manifests.Count -eq 0) { throw 'no manifest: give -Repo <folder under publish\> or -Manifest <file>' }
        $errs = 0; $warns = 0
        foreach ($mf in $manifests) {
            Write-Output ''
            Write-Output ('### ' + $mf)
            $out = @(Invoke-Check $root $mf)
            $r = $out[-1]
            $out[0..($out.Count - 2)] | ForEach-Object { Write-Output $_ }
            $errs += $r.Errors; $warns += $r.Warnings
        }
        Write-Output ''
        if ($errs -gt 0) { Write-Output ('PUBLISH CHECK FAILED: ' + $errs + ' error(s), ' + $warns + ' warning(s) in ' + $manifests.Count + ' repo(s)'); exit 1 }
        Write-Output ('PUBLISH CHECK OK: ' + $manifests.Count + ' repo(s), ' + $warns + ' warning(s) (read every warning)'); exit 0
    }
    'export' {
        $manifests = @(Get-Manifests)
        if ($manifests.Count -ne 1 -or -not ($PublicRepo -or $Manifest)) { throw 'export needs exactly one repo: -Repo <folder under publish\>' }
        $out = @(Invoke-Check $root $manifests[0])
        $r = $out[-1]
        $out[0..($out.Count - 2)] | ForEach-Object { Write-Output $_ }
        if ($r.Errors -gt 0) { Write-Output ''; Write-Output ('EXPORT REFUSED: the check found ' + $r.Errors + ' error(s)'); exit 1 }
        $m = $r.Manifest
        if (-not $m.license) { Write-Output 'EXPORT REFUSED: "license" in the manifest is empty (the user chooses it)'; exit 1 }
        $lic = $null   # "all-rights-reserved" = no LICENSE file on purpose; any other value needs its text
        if ($m.license -ne 'all-rights-reserved') {
            if (-not $m.license_file) { Write-Output 'EXPORT REFUSED: license_file is empty'; exit 1 }
            $lic = Join-Path $root (([string]$m.license_file) -replace '/', '\')
            if (-not (Test-Path -LiteralPath $lic)) { Write-Output ('EXPORT REFUSED: the license text is missing: ' + $m.license_file); exit 1 }
        }
        $paths = @($r.Set.Files | ForEach-Object { $_.Source })
        $dirty = & git -C $root status --porcelain -- $paths
        if ($dirty) { Write-Output 'EXPORT REFUSED: uncommitted changes in published files:'; $dirty | ForEach-Object { Write-Output ('  ' + $_) }; exit 1 }
        if (-not $Target) { $Target = [string]$m.target }
        if (-not $Target) {
            $tn = [string]$m.name
            if (-not $tn) { throw 'manifest needs "name" (or give -Target)' }
            $Target = Join-Path (Split-Path -Parent $root) $tn
        }
        $Target = [IO.Path]::GetFullPath($Target)
        $rootFull = [IO.Path]::GetFullPath($root).TrimEnd('\') + '\'
        if (($Target.TrimEnd('\') + '\').StartsWith($rootFull, [StringComparison]::OrdinalIgnoreCase)) { throw "target is inside the workbench: $Target" }
        if ($Target -match '(^|[\\/])(_vanilla_readonly|_reference_readonly|Modding_Lab)([\\/]|$)') { throw "target is in a read-only area: $Target" }
        if (Test-Path -LiteralPath $Target) {
            $items = @(Get-ChildItem -LiteralPath $Target -Force | Where-Object { $_.Name -ne '.git' })
            if ($items.Count -gt 0 -and -not (Test-Path -LiteralPath (Join-Path $Target 'publish_report.md'))) {
                throw "target is not empty and is not a previous export (no publish_report.md): $Target"
            }
            foreach ($it in $items) { Remove-Item -LiteralPath $it.FullName -Recurse -Force }
        }
        else { [void](New-Item -ItemType Directory -Path $Target) }
        $rows = New-Object System.Collections.Generic.List[string]
        $copy = New-Object System.Collections.Generic.List[object]
        foreach ($f in $r.Set.Files) { $copy.Add($f) }
        if ($lic) { $copy.Add(@{ Source = ([string]$m.license_file); Dest = 'LICENSE' }) }
        foreach ($f in ($copy | Sort-Object { $_.Dest })) {
            $src = Join-Path $root ($f.Source -replace '/', '\')
            $dst = Join-Path $Target ($f.Dest -replace '/', '\')
            $dd = Split-Path -Parent $dst
            if (-not (Test-Path -LiteralPath $dd)) { [void](New-Item -ItemType Directory -Path $dd) }
            [IO.File]::Copy($src, $dst, $true)
            $h = (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash.ToLower()
            $rows.Add('| ' + $f.Dest + ' | ' + $h + ' |')
        }
        $head = (& git -C $root rev-parse --short HEAD).Trim()
        $rep = @('# Export report', '', ('Exported by publish.ps1 from workbench commit ' + $head + '. Files: ' + $copy.Count + '. License: ' + $m.license + '.'), '',
            '| File | SHA-256 |', '|---|---|') + $rows
        [IO.File]::WriteAllText((Join-Path $Target 'publish_report.md'), (($rep -join "`r`n") + "`r`n"), $utf8)
        Write-Output ('EXPORTED ' + $copy.Count + ' files -> ' + $Target)
        if ($Commit) {
            if (-not (Test-Path -LiteralPath (Join-Path $Target '.git'))) { & git -C $Target init -q -b main; if ($LASTEXITCODE -ne 0) { throw 'git init failed' } }
            & git -C $Target add -A
            $st = & git -C $Target status --porcelain
            if (-not $st) { Write-Output 'Nothing changed since the last export commit.' }
            else {
                & git -C $Target commit -q -m ('Export from workbench ' + $head)
                if ($LASTEXITCODE -ne 0) { throw 'git commit failed in the target (signing? stop and report)' }
                Write-Output ('Committed locally in the target (not pushed): ' + (& git -C $Target log --oneline -1))
            }
        }
        exit 0
    }
    'selftest' {
        $script:fail = 0
        function Assert([bool]$ok, [string]$what) { if ($ok) { Write-Output ('  ok    ' + $what) } else { Write-Output ('  FAIL  ' + $what); $script:fail++ } }
        # Made-up "third-party" sources: nothing here comes from a game or a mod.
        $idx = New-Object SdtdPublishIndex(25, 4, 6)
        $csv = 'Key,File,english,german' + "`n" + 'kOne,ui,"The purple lighthouse hums softly, at seven o''clock",' + "`n" +
            'kTwo,ui,Short line,' + "`n" + 'kThree,ui,"Line one\nline two of the zebra almanac is here",Der lila Leuchtturm summt leise um sieben Uhr abends'
        $idx.AddCsv($csv, 'fixture.csv', $null, $true)
        Assert ($idx.Count -eq 3) ('csv: long values of every column indexed (3), got ' + $idx.Count)
        $idx2 = New-Object SdtdPublishIndex(25, 4, 6)
        $idx2.AddCsv($csv, 'fixture.csv', [string[]]@('english'), $false)
        Assert ($idx2.Count -eq 2) ('csv: -columns english only (2), got ' + $idx2.Count)
        $xml = '<items><!-- the copper kettle sings when the night watchman sleeps --><item name="x"><property name="Desc" value="A velvet umbrella that only opens on rainy Tuesdays"/></item><t>Seven quiet pebbles rolled down the marble staircase</t></items>'
        $idx.AddXml($xml, 'fixture.xml', $true)
        Assert ($idx.Count -eq 6) ('xml: attribute value, text node and comment indexed (6), got ' + $idx.Count)
        $idx.AddJson('{ "K_Num": "%1 %2 %3 %4 <LINE> %5 %6 %7 %8 %9" }', 'fixture.json', $true)
        Assert ($idx.Count -eq 6) 'json: a value of numbers and tokens only is not indexed'
        $h = @($idx.Scan("# notes`r`nWrite-Host 'the PURPLE lighthouse hums softly at seven o''clock'`r`n"))
        Assert ($h.Count -ge 1 -and $h[0].Line -eq 2 -and -not $h[0].IsRun) 'whole value caught (case and punctuation ignored), line 2'
        Assert (@($idx.Scan("Line one`r`nline two of the zebra`r`n  almanac is here") | Where-Object { -not $_.IsRun }).Count -eq 1) 'value wrapped over two lines caught'
        $frag = @($idx.Scan('As a joke: it opens a velvet umbrella that only opens on Sundays.'))
        Assert ($frag.Count -eq 1 -and $frag[0].IsRun) 'a 6-word fragment of a value is caught as a run'
        Assert (@($idx2.Scan('yes, the purple lighthouse hums softly at night')).Count -eq 0) 'runs off for a source without "runs"'
        Assert (@($idx.Scan('yes, the purple lighthouse hums softly at night')).Count -eq 1) 'same fragment caught where "runs" is on'
        Assert (@($idx.Scan('the purple lighthouse hums, then stops')).Count -eq 0) 'a short overlap is not a hit'
        Assert (@($idx.Scan('function Get-Thing { return 42 }')).Count -eq 0) 'a clean file passes'
        $rows = [SdtdPublishIndex]::ParseCsv('a,"b ""q"", c",d' + "`r`n" + '"multi' + "`n" + 'line",x,')
        Assert ($rows.Count -eq 2 -and $rows[0][1] -eq 'b "q", c' -and $rows[1][0] -eq ("multi`nline") -and $rows[1].Count -eq 3) 'csv parser: quotes, doubled quotes, line break in quotes, empty last field'
        # personal-data rules on made-up samples, glued from pieces so this file itself stays clean for the check
        $rules = Get-PersonalRules $root
        $samples = @(
            @{ T = ('mail: someone' + '@' + 'example.org'); Want = 'e-mail' },
            @{ T = ('path C' + ':\Users\someone\Desktop'); Want = 'user profile path' },
            @{ T = ('see Q' + ':\Games\Thing'); Want = 'absolute local path' },
            @{ T = ('cd /' + 'q/Games/Thing'); Want = 'absolute local path (Git Bash)' },
            @{ T = ('id 7656119' + '0000000000'); Want = 'SteamID64' },
            @{ T = ('RCONPass' + 'word=hunter22'); Want = 'secret assignment' }
        )
        foreach ($s in $samples) {
            $hit = $false
            foreach ($r in $rules) { if ($r.Name -eq $s.Want -and $s.T -match $r.Rx) { $hit = $true } }
            Assert $hit ('personal rule fires: ' + $s.Want)
        }
        Assert (@($rules | Where-Object { $_.Name -like 'personal name*' }).Count -ge 1) 'personal names read at run time (Windows user / git config)'
        $quiet = @('HKCU:\Software\Valve', '$env:TEMP\collisions.txt', 'password = $env:RCON', 'https://example.org/x/abcd',
            "-replace '/n/', ' '", 'a/b/c.json', '%APPDATA%\7DaysToDie\logs')
        foreach ($q in $quiet) {
            $any = $false
            foreach ($r in $rules) { if ($r.Name -notlike 'personal name*' -and $q -match $r.Rx) { $any = $true } }
            Assert (-not $any) ('no false alarm: ' + $q)
        }
        # end to end: one temp file through Invoke-Scan (forbidden pattern, third-party text and run, allowed personal finding)
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('sdtd_publish_selftest_' + [Guid]::NewGuid().ToString('N'))
        [void](New-Item -ItemType Directory -Path $tmp)
        try {
            $body = "# demo`r`npublic static class FooReader { }`r`nthe purple lighthouse hums softly at seven o'clock`r`nmail: someone" + '@' + "example.org`r`n"
            [IO.File]::WriteAllText((Join-Path $tmp 'a.txt'), $body, $utf8)
            $fb = @(@{ Pattern = 'static class \w+Reader'; Why = 'demo code' })
            $al = @(@{ FileRx = (Convert-GlobToRegex 'a.txt'); Pattern = '^someone@'; Why = 'demo' })
            $res = @(Invoke-Scan @(@{ Source = 'a.txt'; Dest = 'a.txt' }) $tmp $idx $rules $fb $al 0)
            $e1 = @($res | Where-Object { $_.Kind -eq 'error' -and $_.Text -like 'forbidden (demo code)*' -and $_.Line -eq 2 }).Count
            $e2 = @($res | Where-Object { $_.Kind -eq 'error' -and $_.Text -like 'third-party text*' -and $_.Line -eq 3 }).Count
            $w1 = @($res | Where-Object { $_.Kind -eq 'warning' -and $_.Text -like 'third-party run*' }).Count
            $a1 = @($res | Where-Object { $_.Kind -eq 'allowed' -and $_.Text -like 'e-mail*' -and $_.Line -eq 4 }).Count
            Assert ($e1 -eq 1 -and $e2 -eq 1 -and $w1 -ge 1 -and $a1 -eq 1) ('Invoke-Scan: forbidden + third-party = errors, run = warning, e-mail allowed (got ' + $e1 + '/' + $e2 + '/' + $w1 + '/' + $a1 + ')')
        }
        finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        Assert ('scripts/a.ps1' -match (Convert-GlobToRegex 'scripts/*.ps1')) 'glob * matches a file'
        Assert (-not ('scripts/sub/a.ps1' -match (Convert-GlobToRegex 'scripts/*.ps1'))) 'glob * stays in one folder'
        Assert ('refs/pack-2026-01-01/x/Config/a.xml' -match (Convert-GlobToRegex 'refs/pack-*/**/*.xml')) 'glob **/ matches nested'
        Assert ('docs/x.md' -match (Convert-GlobToRegex 'docs/{x,y}.md')) 'glob {a,b} alternatives'
        if ($script:fail -gt 0) { Write-Output ('PUBLISH SELFTEST FAILED: ' + $script:fail); exit 1 }
        Write-Output 'PUBLISH SELFTEST PASSED'
        exit 0
    }
}
