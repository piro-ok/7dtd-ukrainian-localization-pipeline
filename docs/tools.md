# Tools for Claude: scripts, calls, wave recipe

> Written so a fresh session (after `/clear`) can work without rediscovering anything. Read it before a translation wave or any
> script work (not at every session start); `docs/working-agreements.md` holds the tool pitfalls. Each script's header (`.SYNOPSIS`)
> is the full reference; this file says which one to use when, and how to call it from the Bash tool.

## Calling from the Bash tool
- From the repo root: `powershell -NoProfile -File scripts/<name>.ps1 <args>`; redirect with `2>&1`, never `*>&1` (pitfall list).
- Cyrillic output is readable for the scripts that set UTF-8 output: `validate`, `lengths`, `spellcheck`, `selftest`, `lookup`,
  `collisions`, `wavectx`, `wavecheck`, `draftlint`, `glossary -Action Subset/Usage`. Other PowerShell one-liners print mojibake: write their output to a file with
  `Out-File -Encoding utf8` (or `[IO.File]::WriteAllLines`) and read that file.
- `powershell -File` does not pass arrays: `lookup.ps1` / `collisions.ps1` take a list as ONE comma-joined string
  (`-Exclude blocks_020,blocks_021`, `-Path "a,b"`); `validate` / `lengths` / `spellcheck` take one file or folder.
- Cyrillic argument values worked (2026-12-03/04: `glossary.ps1 -Action Add -Forms "...", lookup.ps1 -Ua "..."`); for many values use a file
  (`glossary.ps1 -Action Import -From <csv>`, `fill.ps1 -Tsv <file>`).
- Scratch files: the session scratchpad (path in the system prompt). Scratch `.ps1` with Cyrillic need a BOM: write with the Write tool,
  then `normalize.ps1 -Path <file> -Bom`, or prepend `printf '\xEF\xBB\xBF'`.
- Chunk arguments: `prepare.ps1 -Chunk blocks_022`, `glossary.ps1 -Action Subset -Chunk blocks_022` and `collisions.ps1 -Chunk blocks_022`
  take the NAME; `fill.ps1 -Chunk`, `spellcheck.ps1 -Path`, `lengths.ps1 -Path`, `validate.ps1 -Path` take a FILE path.

## Scripts
| Script | Writes | Use it for | Typical call |
|---|---|---|---|
| `extract.ps1` | `chunks_src` (`-Layer pack`: the pack chunk folder) | cut vanilla into EN chunks; replays the snapshots of `paths.ps1` so borders never move (new keys = new chunks). `-Layer pack`: the pack's text merged as the game does it (+ `.txt`-only keys, phrase keys), grouped by `<pack ChunksUa>/_groups.csv` (mod -> group), POI names and `_skip.csv` keys left English (listed in `_skipped.csv`), EN source `_pack_en.csv` | `extract.ps1`, `extract.ps1 -Layer pack` (never `-Fresh` with translations) |
| `diff.ps1` | -Out only | game update report: added / removed / EN-changed keys between the last two snapshots, with chunk and our UA | `diff.ps1 [-Out <file>]` |
| `prepare.ps1` | `chunks_ua` (`-Layer pack`: the pack UA folder) | start a chunk: copy EN, pre-fill identical EN from translation memory (listed as `review:`; the pack layer reads its own UA, then vanilla's); an EN the memory translates two ways inside one layer stays empty and is listed as `left empty (memory conflict …)`: translate those rows by hand | `prepare.ps1 -Chunk blocks_022 -SkipDead` (`-SkipDead` only blocks / shapes, required there) |
| `deadkeys.ps1` | -Out only | which blocks / shapes keys the game never shows (D-036 A) | `deadkeys.ps1 [-Group shapes] [-Out <file>]` |
| `glossary.ps1` | `glossary` | `Subset` term sheet of a chunk; `Usage` where a term lives; `Add` / `Import` terms; `Check` sanity | `glossary.ps1 -Action Subset -Chunk blocks_022` |
| `wavectx.ps1` | -Out only | wave context in one file (rows, same / similar EN already translated, glossary sheet, next chunk and the merge advice): replaces recipe steps 2-3. `-Layer pack`: memory of both layers, `-- mod / type / context` headers, phrase rows as `= \| EN` (key = EN), `^ vanilla before` for vanilla keys whose EN the pack changed | `wavectx.ps1 -Chunk items_008 -Out <scratch>/ctx_items_008.txt`, then read the file |
| `lookup.ps1` | -Out only | how a word / block family was already translated (references before drafting); `-Compact` = `Key \| EN \| UA`, repeats collapsed, long texts cut; `-Layer pack` searches both layers | `lookup.ps1 -En "Restaurant Booth" -Exclude blocks_020,blocks_021 -Compact` (regex alternation works too) |
| `fill.ps1` | `chunks_ua` | put a TSV `Key<TAB>ukrainian` into chunks (one chunk with `-Chunk <file>`, or by key over all chunks of the layer: `-Layer pack`) | `fill.ps1 -Tsv <scratch>/wave.tsv` |
| `validate.ps1` | nothing | 0 errors before every commit; warnings for review. Term check: the longest approved term wins (`Torch` inside a found `Head Torch` is not checked; a standalone `Torch` in the same row still is). Markup exceptions (a translated `{cvar(name:format)}`, D-058): `glossary/markup_exceptions.csv`, checked for safety, override with `-MarkupExceptions`. `-Layer pack`: EN source = the layer's merged pack EN, NoTranslate not checked, left-English keys = error with reason, warnings where the UA differs from the vanilla layer's for the same EN or keeps the vanilla UA of a changed EN. Exceptions (step V1): `glossary/validate_exceptions.csv` (`layer,key,rule,reason,ref,date`; override with `-Exceptions`): a WARN whose exact key + rule is listed counts as `expected` (own counter in the summary, `-ShowExpected` prints them with the reason); rules `term:<Term>`, `identical`, `same-en` (excused when every key of every UA variant but one is listed), `spaces`, `crude:<word>`, pack only `vanilla-diff`, `retranslate`; an ERROR is never excused; an exception that excuses nothing = WARN «stale exception», a row without a reason / with an unknown rule = ERROR. I add or remove rows myself only with a line in the wave report | `validate.ps1 -MaxShow 5000 > <scratch>/v_after.txt`; `validate.ps1 -ShowExpected -MaxShow 0` |
| `spellcheck.ps1` | -Out only | Hunspell on a wave (`-Deep` = LanguageTool, group passes); exceptions in `glossary/spell_exceptions.txt` | `spellcheck.ps1 -Path chunks_ua/blocks/blocks_022.csv` |
| `lengths.ps1` | nothing | short UI strings where UA >= 1.8x EN | `lengths.ps1 -Path chunks_ua/blocks/blocks_022.csv` |
| `collisions.ps1` | -Out only | one UA name for different EN (blocks / shapes); `same object` = expected, `review` = rename or explain | `collisions.ps1 -Chunk blocks_022` |
| `draftlint.ps1` | nothing | draft defects other checks do not see: a word repeated within one line, a number of the EN missing in the UA, «ти» and «ви» in one line, words of `glossary/style_flags.txt` (the user may add lines); dashes are only counted. Pointers, not rulings; runs inside `wavecheck`, alone for old chunks (`-Only number,flag`; a whole layer takes ~2 min) | `draftlint.ps1 -Path chunks_ua/items/items_008.csv` |
| `wavecheck.ps1` | -Save / -OutDir only | (`-Layer pack` for both calls) the five checks above in one call: validate (all ERROR + WARN new since the baseline), spellcheck, lengths, collisions, draftlint on the wave files; one summary line | before: `wavecheck.ps1 -Save <scratch>/v_before.txt`; after fill: `wavecheck.ps1 -Path "<file>,<file>" -Baseline <scratch>/v_before.txt` |
| `packscan.ps1` | -Out / -KeysOut only (outside the repo or `build/`: they hold the pack's text) | modpack analysis: mods merged as the game merges them (load order, per cell, case-insensitive keys, rejected headers, `.txt` ignored), key classes against vanilla + our UA memory, order-sensitive keys, conflicts, XML text without a key (estimate) | `packscan.ps1 -Out <scratch>/packscan.txt -KeysOut <scratch>/packscan_keys.csv` (pack folder: `paths.ps1`) |
| `xmltext.ps1` | -Out only; `-Extra`: the pack layer's `extra/xml_keys.csv` | modpack XML text the game shows without a localization key: one row per site with the XPath in the merged XML, the consumer (the game element that shows the text) and the key attribute it also reads, class a (already localized) / b (same EN under an existing key) / c (needs our own key) / d (never shown); `-Extra` writes the class-c rows (own keys `uaxml_*`, kept UA, stale rows listed). `build -Layer pack` turns b / c into XPath patches that ADD the key, never replace the text. Consumers include perk levels (`desc_base` -> `desc_key`) and XUi template parameters (`textcontent` -> `ua_textkey` on the instance + one patch per template label, `docs/7dtd-format.md`) | `xmltext.ps1 -Out <scratch>/xmltext.csv`, `xmltext.ps1 -Extra` (then translate the empty rows) |
| `defnames.ps1` | -Out only (it holds the pack's names: scratch or `build/`) | item / block / item_modifier definitions of the pack whose name has no localization key (the game shows the internal name), by who sees them: `V` creative menu (`CreativeMode` unset / All / Player; never inherited through `Extends`), `R` hidden there but reachable (recipe, loot, trader, quest, drop, downgrade of a broken lock, variant of a reachable helper, a block prompt that shows the name), `D` dev-only, `H` hidden, `case` key only in another letter case, `shape` a shapes block whose material key `material<id>` is missing. An estimate: XML per file, no XPath replay | `defnames.ps1 -Out <scratch>/defnames.csv` |
| `session_cost.ps1` | -Out only | token numbers per Claude Code session from the local transcripts (calls, start / peak context, cache share, rough cost units), never message text | `session_cost.ps1 -Last 5` |
| `normalize.ps1` | the file | CRLF / BOM after every Write tool or `sed -i` on a tracked file (`-Bom` for `.ps1` with Cyrillic) | `normalize.ps1 -Path <file>` |
| `build.ps1` | `build` | the mod folder (`ModInfo.xml` + `Config/Localization.csv` only, no README since 1.1.0); `-Zip` = release archive `build/<Mod>-<ver>.zip`; copying into the game only on the user's command. `-Layer pack`: the add-on of the pack layer (mod name and `ModInfo` texts from `paths.ps1`), rows in the merged pack EN order, no `languageName*` rows, `english` filled only for keys no loaded file defines (`.txt`-only, phrase, extra). Startup-crash guard (game merge: key in another letter case + our new column, `docs/7dtd-format.md`): empty case-alias rows (`$SdtdCaseAliases` in `sdtd_lib.ps1`); `-Layer pack` also adds empty rows for every other case the pack uses, replays the whole merge (`Test-SdtdLocMerge`; `-Pack` / `-MergeBase` / `-VanillaMod`, the vanilla mod must be built first) and moves keys that a pack mod created with a `UsedInMainMenu` mark into a second folder `build\!<Mod>_Columns` (loads first, header `ukrainian` + every column the pack adds, so the keys can be translated; replay in both candidate orders, with and without that folder; a key that still crashes stays English: `build\<Mod>_merge_skipped.txt`); `-Zip` packs both folders. `-Layer pack` also copies hand-written look patches (appearance only, no text: `<Source>\xui_look\<file path in the mod>.xml`) after the XPath patches of `xmltext`; an XPath that matches no node in the snapshot stops the build | `build.ps1 -Version 1.0.1 -Zip`, `build.ps1 -Layer pack -Version 0.1.0` |
| `publish.ps1` | export target only (outside the repo) | showcase gate (`docs/github.md`): `check` = third-party text (whole values = error, 6-word runs = warning: read each), personal data, `forbidden_patterns`; `export` copies the manifest's files to the target, never pushes | `publish.ps1 -Action check` before every commit that changes a published file; `-Action export -Repo <name> [-Commit]` only in a G-step |
| `selftest.ps1` | temp, removed | after any change in `scripts/`: all PASS before commit | `selftest.ps1` (a few minutes; regenerates `chunks_src`, which must come out identical) |
Libraries (dot-sourced, never run): `paths.ps1` (layout, `Assert-SdtdWritable`; `Get-SdtdLayout -Layer vanilla|pack` picks
the chunk folders and mod name of a layer, default vanilla), `sdtd_lib.ps1` (CSV, chunk files, dead keys), `pack_lib.ps1` (modpack
merge as the game does it: mod list, load order, per-cell merge; XML scan; the pack layer's rows; used by `packscan` and
`extract -Layer pack`), `glossary_lib.ps1` (glossary format,
matcher), `ua_rules.ps1` (calques, Russian letters, crude words), `spell_lib.ps1`.

## Wave recipe: blocks / shapes (step 5, item 7)
1. `git status` clean; `prepare.ps1 -Chunk <c> -SkipDead`. A chunk with few live rows (< ~120) joins the next one in the same wave
   (up to ~250 live rows); check the `review:` keys it pre-filled.
   Right after it: `wavecheck.ps1 -Save <scratch>/v_before.txt` (validate baseline for step 6).
2. Rows, memory and glossary sheet in one file: `wavectx.ps1 -Chunk <c> -Out <scratch>/ctx_<c>.txt`; read the file (its NEXT
   section says whether the next chunk joins this wave).
3. References beyond `wavectx`: `lookup.ps1 -En "<families>" -Exclude <c> -Compact` (same family already done,
   shapes twins `shape<key>`); `glossary/blocks_dictionary.md` (modifiers, colours by gender, word order). Unclear object (colour of
   what? a switch or a pipe?): read the block in `_vanilla_readonly/Data/Config/blocks.xml` (`Extends`, `Model`, `CreativeMode`,
   `TintColor`) in a read-only call of its own.
4. Draft: a scratch `.ps1` (BOM) with a colour map per gender (fem / masc / plural), regex patterns per family and a `$fix` table
   for one-off names, writing `Key<TAB>ukrainian`. Then read EVERY drafted line and fix by hand (word order, agreement, naturalness).
5. `fill.ps1 -Tsv <tsv>` (several chunks: no `-Chunk`).
6. `wavecheck.ps1 -Path "<files>" -Baseline <scratch>/v_before.txt` (validate + spellcheck + lengths + collisions, one call): every
   new warning is either fixed, or expected and named in the report (glossary `forms` gap -> technical fix + S-item; deliberate
   same-EN difference). The single scripts stay for a closer look (`validate.ps1 -MaxShow 5000`, `spellcheck.ps1 -Deep`).
7. From the same output: spelling 0 unknown or an exception with a reason; length risks looked at; collisions `review:` lines need action.
8. New recurring words -> glossary candidates (`glossary.ps1 -Action Add -Status candidate -Tags block ...`), re-run validate (no new
   warnings). New modifier or rule -> a row in `glossary/blocks_dictionary.md`.
9. Docs: ROADMAP status paragraph + move the ▶; a line in `docs/history.md` (journal table); S-items in `glossary/disputes_archive.md`
   (newest on top) + index line in `glossary/disputes.md`. `normalize.ps1` on every touched file, `validate.ps1` once more, commit.
10. Report to the user in Ukrainian: done, «Вирішив сам», «Варто глянути», questions (only per "Autonomy"), what is left.

## Game update recipe (ROADMAP step 9; first run 3.4.0 -> 3.5.0, 2026-12-10)
1. Facts first: `appmanifest_251570.acf` buildid, version line in the newest `%APPDATA%\7DaysToDie\logs` client log (copy it to
   `logs/<date>_v<ver>/`: mod loaded? exceptions?), SHA256 of the game `Localization.csv` vs the current snapshot.
2. The USER copies the new snapshot (read-only area) into `_vanilla_readonly/v<ver>-b<build>/` with:
   `robocopy "<game>\Data\Config" "<repo>\_vanilla_readonly\v<ver>-b<build>\Data\Config" /E /XF Localization.csv` and
   `robocopy "<game>\Data\Config" "<repo>\_vanilla_readonly\v<ver>-b<build>" Localization.csv` (in the message to the user both
   placeholders are filled with the real paths); I check every file by SHA256.
3. Append the folder name to `$SdtdVanillaSnapshots` in `scripts/paths.ps1` (the last entry = the current game).
4. `diff.ps1` (report), then `extract.ps1`: new keys land in new chunks (`<group>_NNN` after the group's last); selftest checks borders.
5. New chunks: `prepare.ps1` (blocks / shapes with `-SkipDead`) -> wave recipe. Removed keys: delete their rows from `chunks_ua`.
   EN changed: the validator reports the row as stale; update `english` and re-translate. Changed `Data/Config` XML: read the diff
   (new items / blocks may need context; dead-key rules read the current snapshot).
6. `validate` (0 errors, no new warnings), `spellcheck`, `lengths`, `selftest`; `build.ps1 -Version 1.<n+1>.0 -Zip`; changelog line in
   `docs/release/nexus.md`; commit; tag `v1.<n+1>.0`. Copy into `Mods` and upload to Nexus only on the user's word.
