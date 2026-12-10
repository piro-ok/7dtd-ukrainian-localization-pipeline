---
paths:
  - "**/*.ps1"
---

# PowerShell conventions

- Target runtime: Windows PowerShell 5.1. No `&&`/`||`, no ternary, no `??`/`?.`, no `ConvertFrom-Json -AsHashtable`.
- Run: `powershell -NoProfile -ExecutionPolicy Bypass -File <script>`.
- Encoding: `.ps1` containing non-ASCII -> UTF-8 WITH BOM + CRLF; ASCII-only hooks in `.claude/hooks/` stay BOM-less. Never change a file's
  BOM/EOL as a side effect of an edit (check `git diff --stat` for whole-file diffs). Normalize with `scripts/normalize.ps1`
  (`-Bom` for a `.ps1` with any non-ASCII byte; without `-Bom` it STRIPS the BOM and breaks Cyrillic scripts).
- No hardcoded paths: every script takes its folders from one layout module (`scripts/paths.ps1`, `Get-SdtdLayout`; create it with the first tool).
  Machine paths (game install, spell tools) live only there, overridable by parameter.
- Scripts must refuse to write into `_vanilla_readonly/`, `_reference_readonly/` and anything under the old PZ repo folder `Modding_Lab`.
- Scripts that write produce output in `chunks_src/`, `chunks_ua/`, `glossary/` or `build/` only; `build/` is fully regenerated, never hand-edited.
- In a script with a `param` block, local variable names must not equal a parameter name case-insensitively (`$src` vs `[string]$Src`).
- Reading CSV: `Import-Csv -Encoding UTF8` handles quoted multi-line fields; writing localization CSV needs a custom writer
  (quote a field only when it contains `,` `"` or a newline; double inner quotes), because `Export-Csv` quotes everything and adds a type header on 5.1.
