# Working agreements (carried over from the user's Project Zomboid localization work, 2026-10..11)

## How the user works
- Writes in Ukrainian, expects Ukrainian replies. Tests in game alone between turns and reports findings.
- Commits: a finished portion with 0 validator errors is committed without asking (local git only; see "Autonomy" below).
  "Зроби коміт і продовжуй" still works as before: commit and start the next approved step in the same turn.
- Small sessions: one or two committed waves per session, then offer a clean pause with a short status and suggest `/clear`;
  the next session restarts from `docs/ROADMAP.md`. Never chain waves until the quota runs out; never leave unreviewed work uncommitted.
- End every wave report with what is left, counted in waves: e.g. "до бети: 3 хвилі перекладу + 1 технічна + тест у грі + реліз".
- Every open item in `glossary/disputes.md` ends with a blank line and an empty `Decision:` line. Accept any spelling of the answer
  (`Decision:A`, `Decision: A`, `Рішення:`). Re-read the file at the start of a turn. No objection = accepted recommendation.
- Test deploys come with a short TEST CARD: 3-6 checks, where to click with the exact Ukrainian labels as the game shows them, what a good
  result looks like, and what is expected to stay English at this stage (so it is not taken for a bug). Free play is enough beyond that.
- Parallel testing: STOPPED by the user on 2026-12-22 (it risked mixing contexts). Tests run in sequence again: a build goes
  into the game on the user's command, a test card, results, then the next work. Do not ask for test results at every stop.
  The game's `Mods` copy changes only on the user's command.
- Screenshots: for layout-sensitive text (long UI labels, tooltips, journal) ask for one screenshot per layout type and say what to look at.
  An oddity seen after many reloads is re-checked after a game restart before it is treated as a translation bug.

## Quality gates
- Trace before concluding: before claiming who sees a text or how big a block is, follow at least one real string per group to where it is
  shown (XUi window, tooltip, journal, editor-only). Label rough counts as rough with what they include; separate "checked" from "estimated".
- 0 validator errors (keys, markup, empty values, CSV fields, forbidden calques) before every commit.
- Approved glossary terms are locked: a change of the `ua` word (or anything that changes visible text) goes through a dispute with an
  impact note, never silently. Technical fields that change no text (`forms`, `forbidden` false hits, `context`, `note`) are fixed on my own
  and logged (see "Autonomy").
- A line break keeps the source's form (vanilla 7DTD writes the two characters `\n`; check a mod's form before writing a rule).
- Terms settled in the glossary are used from the very first wave, so no fix-up patches are needed later.

## Autonomy (user 2026-11-28: "be more autonomous, but never at the cost of the goal")
The goal is a natural, consistent, game-safe Ukrainian translation. Autonomy means fewer questions, not lower standards: every quality
gate above stays, and a decision made alone must be easy to see and easy to undo.

Decide alone (and list it in the wave report under «Вирішив сам», one line each):
- Wording of single strings and option labels, including atmospheric names of perks, books, items and presets (by `ua-style.md`).
  Notable creative names go to the report under «Варто глянути», so the user can veto them; no dispute needed.
- Consistency fixes in already committed chunks (same meaning, different UA without reason; label/tooltip mismatch), with the key list.
- New glossary candidates; at the group consistency pass, promote to `approved` the candidates that were used consistently and drew no
  objection in the wave reports (list them in the report).
- Technical glossary fixes that change no text (`forms`, false-hit `forbidden`, `context`, `note`): logged in `glossary/disputes_archive.md`,
  section «Вирішено самостійно» (newest on top), with the reason, plus one index line in `glossary/disputes.md`. A decided D-item
  moves there too (full text to the archive, one index line with the decision in `disputes.md`).
- Facts I can check myself (the game's files and data, XML, vanilla CSV, game logs) — check instead of asking.
- Bug fixes in `scripts/` that keep outputs the same or stricter: `selftest.ps1` all PASS before commit, note in ROADMAP.
- Committing finished, validated portions (local git; never `push` or publish without the user).

Still ask the user (dispute with A/B/C and a recommendation, translate with the recommendation meanwhile, never block the wave):
- Register of crude language when the level is unclear (`ua-style.md`, «Humor and crude language»).
- Changing the `ua` of an approved term, a decided dispute, or anything the user decided or proposed personally.
- Policy that spans groups: brands and proper names (D-002), units, quoting rules, how a recurring game concept is named
  when the choice would be costly to undo later (hundreds of rows or several groups).
- Scope, release and outward actions: copying into the game's `Mods` folder, Nexus pages and uploads, version numbers, `git push`,
  new tools or dependencies, anything touching read-only areas or credentials (CLAUDE.md boundaries do not change).

Safeguards against autonomy hurting the goal:
- When unsure whether a choice is mine: if undoing it later costs more than one wave, or the user would likely care, ask.
- Never skip a check to save time; never weaken a validator rule, a forbidden list or a quality gate to make a warning go away.
- Questions are batched at the end of a wave report, not asked mid-wave.

## GitHub and public data (user 2026-12-10; full rules, checks and reasons: `docs/github.md`)
Goal: fan work for players and CV proof of skill, without ever infringing anyone's rights. No lawyer: act conservatively; when in
doubt keep it private and ask.
- Outward git acts only on the user's explicit command for that act: `git push`, creating, renaming, deleting a GitHub repository
  or changing its visibility. A standing permission counts only in the exact scope given and is recorded below with its date.
  Standing permissions:
  - 2026-12-10, user: "автоматично пуш бекап у приватний Modding_Lab_7dtd". Scope: after every commit in this workbench,
    `git push origin main` to `piro-ok/Modding_Lab_7dtd` only. Before each push the unauthenticated
    `curl -s -o /dev/null -w "%{http_code}" https://api.github.com/repos/piro-ok/Modding_Lab_7dtd` must give `404`; anything else:
    no push, tell the user at once. Not covered: tags, other branches, force, any other repository (the showcase included).
    Procedure for this push and for showcase pushes: `docs/push.md`.
- Never force-push, never rewrite pushed history; this workbench's history is never rewritten at all (it is the proof of authorship).
- What may go where: game text (`_vanilla_readonly/`, `chunks_src/`, the `english` column anywhere), the modpack's text and the PZ
  glossary copy stay private only. The UA translation is a derivative work: public only as the Nexus mod, never in a public repository
  without the user and a check of the game's and the modpack's terms. Scripts, `.claude/` and method docs: private; public only through
  `scripts/publish.ps1` (manifest in `publish/<repo>/`; its `check` before every commit that changes a published file).
- The private backup repository stays private for good. Before its first push: secrets scan over every revision with a positive
  control, blob size check, unauthenticated API call gives `404` (recipe in `docs/github.md`).
- A public repository: read every file before its first push, collapse to one reviewed commit; no quoted game or modpack lines
  beyond a few words, no local paths, no personal data (real e-mail, Steam IDs, Windows user name).
- Modpack text and its translation (user 2026-12-10): allowed in this workbench and its private backup only, as a backup
  against a PC failure; never in any public repository, gist, issue or link. Files that the showcase publishes carry no
  modpack specifics (they live in the modpack notes and in files the showcase manifest excludes).
- Modpack add-on: before publishing it anywhere, read the modpack's permissions, record them in the modpack notes (`docs/`, see the
  CLAUDE.md map; quote, date, source) and show them to the user.
- Signed commits (global git config): if a commit fails on signing, stop and report. Never `--no-gpg-sign`, never change the git
  config. Check with `git log --show-signature -1`; commits before 2026-12-10 are unsigned, which is normal.
- The real e-mail never goes into files or commits (commits use the GitHub noreply address).
- The public profile page `github.com/piro-ok` lists this mod's numbers (version, lines, files, game build): when they change, tell
  the user; that page is updated from the PZ workbench, never from here.
- Public texts (README, Nexus, CV): "unofficial", "fan translation", "not affiliated with or endorsed by The Fun Pimps" (and the
  modpack's authors); numbers measured and dated; AI use stated openly (AI drafts and checks; terminology, decisions, final review
  and in-game testing are the user's).
- A leak after a push: stop and tell the user at once; what happens next is the user's decision.

## Resume after a cut-off (usage limit mid-turn)
Work in small closed units (chunk -> validate -> commit). To resume: `git status` + `git log -3` (clean tree = last unit is whole),
check scratch files and leftovers in `chunks_ua/`, re-run the validator on uncommitted chunks, then continue from ROADMAP.

## Tool pitfalls (Windows, PowerShell 5.1) that each cost a failed run before
- The Write tool writes LF: normalize to CRLF afterwards (`scripts/normalize.ps1`). It also turns `\uXXXX` in content into the real character.
- `.ps1` with any non-ASCII byte needs a BOM; `normalize.ps1` without `-Bom` strips it. A bash heredoc writes no BOM. Write `.ps1` helpers
  with the Write tool, then normalize with `-Bom` if needed. Typographic apostrophes in `.ps1` act as quotes and break parsing.
- Commit messages: write them to a scratch file and use `git commit -F` (quotes and here-strings break `-m`).
- Cyrillic output through the Bash tool comes out garbled: run such scripts with PowerShell, start with
  `[Console]::OutputEncoding=[Text.Encoding]::UTF8`, capture `Write-Host` with `*>&1 | ForEach-Object { [string]$_ }`, filter output hard.
- Piping a long script into `Select-Object -First N` stops it midway; filter with `Where-Object` instead.
- Markdown backticks inside a double-quoted Bash string are command substitution: `` `scripts/x.ps1` `` was run as a shell script and
  vanished from the text. Put text with backticks into files with Write/Edit, never through `powershell -Command "..."` from Bash.
- `$dict.Keys` on a dictionary that has an entry named "Keys" (the PZ glossary does) returns that entry, not the key list: always iterate
  dictionaries with `.GetEnumerator()`.
- `return , $arr` (array kept whole) and `@(...)` at the call site nest the array: one convention per function, written in its comment.
  `New-Object T -ArgumentList @(, $arr), $x` did not pass a string[] to a C# constructor: use `[T]::new([string[]]$arr, $x)`.
- `sed -i` from Git Bash rewrites CRLF files; avoid it on tracked text.
- `*>&1` after `powershell -File ...` in the Bash tool: bash expands the `*` to the repo's file names and passes them as extra
  POSITIONAL parameters (`glossary.ps1 -Action Add` got `ua=_vanilla_readonly`, `status=build`). From Bash use `2>&1`; `*>&1` only
  inside a PowerShell command string. Pass Cyrillic values through a CSV / file, not as Bash arguments.
- The read-only hook blocks a whole command that names a protected path together with any write verb, even in a message string:
  run read-only checks on protected paths in a call of their own.
- Scratch helper scripts outlive a context summary: give each a name saying what it does, write it in its own call, run it only after that
  succeeded; move one-off applied helpers to a `applied\` folder (`.ps1.done`) so they cannot run twice.
- A substring check for calques matches inside words (surname «Лутц» hit «Лут»): match whole words.
- The Bash tool collapses `\\` to `\` in the command text (also inside quoted heredocs): a regex for the literal `\n` silently became a
  real newline and a token check "passed" while counting nothing. Write such scripts with the Write tool; in regexes prefer `\x5Cn`.
  Sanity-check every checker on a known sample (token count > 0) before trusting "0 problems".
- `validate.ps1` prints only the first 60 issues (`-MaxShow 60`) while the summary counts all: a before/after diff of its output
  silently compares truncated lists. For diffs pass `-MaxShow 5000`; for "before" with an older glossary use `-Glossary <copy from git show>`.
- `grep -P` from Git Bash does not see Cyrillic without a UTF-8 locale and silently reports 0 matches: prefix `LC_ALL=C.UTF-8`
  and check the pattern on a known row first. Python is not installed: scratch edits go through Edit/Write or PowerShell.
- `fill.ps1` rejects the whole TSV if any key belongs to another chunk: write one TSV per chunk.
- A scratch checker that matches UA stems must replace the literal `\n` (regex `\x5Cn`) with a space first, as `validate.ps1` does:
  the `n` counts as a letter before the next word and every word after a line break looks "not found".
- `$args[0]` inside a `{ ... }` block (`Where-Object`, `ForEach-Object`) is the BLOCK's arguments (empty), not the script's: a scratch
  collision check matched nothing and printed "0 collisions" for blocks_019 (2026-12-04). Use a `param()` block and named variables.
- PowerShell names are case-insensitive: a local `$out` overwrote the parameter `$Out` (output path) in a scratch script.
- `powershell -File x.ps1 -Path a, b` passes `a` and `b` as separate arguments: `b` bound positionally to the next parameter (`-Out`),
  and the script tried to write into a folder. Scripts with a `-Out` use `[CmdletBinding(PositionalBinding = $false)]` and take lists
  as one comma-joined string (`lookup.ps1`, `collisions.ps1`).
- `[Array]::Sort($keys, $items, $comparer)` called from PowerShell sorts a converted COPY of `$items` (an `object[]` of
  `pscustomobject`): the keys come out sorted, the items do not. A merge replay ran in the wrong mod order unnoticed (2026-12-22).
  Sort objects with `$list.Sort([Comparison[object]] { param($x, $y) $cmp.Compare($x.Name, $y.Name) })` and check the first item.
- A scratch `.ps1` with Cyrillic needs a BOM (`normalize.ps1 -Bom`), or PowerShell 5.1 misreads it; one-letter function names can
  hit built-in aliases (`R` = `Invoke-History`).
- `glossary.ps1 -Action Subset -Chunk` takes the chunk NAME (`blocks_019`), not the file path. Changing `forms` / `context` of an
  approved term needs `-Force` too (it is a technical fix: log an S-item).
- Testing the read-only hook (2026-12-10): JSON typed into a Bash command lost its `\\` (the hook failed open, the test "passed"
  wrongly), and a test command containing `rm` + a protected path was blocked by the live hook itself. Write each test input as a
  JSON file with the Write tool (forward slashes in paths), then pipe the files: `powershell -File <hook> < case.json`.
- nexusmods.com answers WebFetch with HTTP 403: Nexus pages (permissions tabs, mod pages) are read by the user.
- `sed -i` on a file without CRLF trouble still dropped every CR of a fresh JSON file (2026-12-10): use Edit, or run
  `normalize.ps1` right after; a `\7` in a sed replacement is read as a back-reference and the whole command fails.
