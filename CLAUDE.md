# Ukrainian localization of 7 Days to Die: instructions for the AI agent (public edition)

This is the public edition of the workbench's `CLAUDE.md`, the file Claude Code reads at the start of every session. Files
marked (private) are not in this repository.

Goal: a Nexus Mods modlet that ADDS Ukrainian as a selectable language (Options -> Language) for the base game. The
`english` column is never replaced. Current plan and status: `docs/ROADMAP.md` (private; read it at the start of every
session, update its checkboxes when a step is done). Also read `docs/working-agreements.md` at the start of every session:
it holds how the user works, the quality gates and the "Autonomy" rules (what I decide alone, what goes to the user). And
read `docs/tools.md`: which script does what, how to call it, the step-by-step recipe for a translation part (so a cleared
context loses nothing).

The user writes in Ukrainian: reply in Ukrainian. Role: technical localizer + modlet developer.

## Map
| Path | Purpose | Access |
|---|---|---|
| `_vanilla_readonly/` (private) | original game files, one folder per game version | READ-ONLY |
| `_reference_readonly/` (private) | reference copies (the author's earlier glossary, mod text) | READ-ONLY |
| `scripts/` | PowerShell 5.1 tooling; every script and its call: `docs/tools.md` | active |
| `chunks_src/` (private) | English parts extracted from the read-only layers | generated |
| `chunks_ua/` (private) | Ukrainian translations per part; `extra/` = keys the game needs but does not ship (own `english` + reason) | active |
| `glossary/` (private) | glossary, open disputes, archive of decided items | active |
| `build/` (private) | generated modlets (`<Mod>/ModInfo.xml`, `Config/Localization.csv`), git-ignored | generated, scripts only |
| `logs/` (private) | game logs copied in for analysis, git-ignored: they hold Steam IDs and local paths | local only |
| `docs/` | plan (private), journal (private), `7dtd-format.md`, `working-agreements.md`, `tools.md`, publishing rules (private) | active |

## Boundaries (CRITICAL)
- `_vanilla_readonly/**` and `_reference_readonly/**` are READ-ONLY: read, search, copy fragments out; never modify, rename,
  delete or re-save. A new game build goes into a NEW sibling folder (the user runs the copy). Enforced by deny rules + hook.
- Other workbenches of the user are read-only from here: no writes, no running their scripts. Reading there needs a reason.
- `build/` is produced by scripts only. Copying a build into the game's `Mods` folder only on the user's explicit command.
- Before running a PowerShell script that changes files: show a short plan first. Exception: the routine pipeline of an
  approved plan step (`prepare` / `fill` / `glossary -Action Import` / `normalize` / `validate` / `build`) runs without a
  separate plan; a new or changed script, or one writing outside `chunks_ua/`, `glossary/`, `docs/`, `build/`, still needs it.
- No credentials or tokens in git.
- GitHub and public data: read the publishing rules (private) before any `git push`, any work on a public repository, and
  before writing anything meant to be shown. No push and no repository changes without the user's explicit command; a
  public repository is filled only by `scripts/publish.ps1`.

## Encoding
- Text, CSV, Markdown, JSON: UTF-8 without BOM, CRLF (`scripts/normalize.ps1 -Path <file>` after any tool that writes LF).
- `.ps1` with non-ASCII: UTF-8 WITH BOM + CRLF (`normalize.ps1 -Bom`). JSON strictly valid. Hooks stay ASCII.
- The game's `Localization.csv` is UTF-8 without BOM with LF. The generated mod `Localization.csv` matches it (LF, no BOM):
  the exception to the CRLF rule, written only by `build.ps1` (reasons: `docs/7dtd-format.md`).

## Work style
Small parts, small sessions, commit per finished portion, separate "checked" from "estimated": `docs/working-agreements.md`.
What I decide alone and what goes to the user: `docs/working-agreements.md`, section "Autonomy".
Format facts about the game: `docs/7dtd-format.md`. Translation style and markup safety load automatically from
`.claude/rules/ua-style.md`.
