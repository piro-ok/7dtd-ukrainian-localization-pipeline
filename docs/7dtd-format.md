# 7 Days to Die: localization format and facts (public edition)

Facts the localization relies on, gathered 2026-11-26 … 2026-12-10 on game versions V 3.4.0 (b10) and V 3.5.0 (b16).
**[verified]** = confirmed before relying on it; **[in game]** = also seen in a game test, with the date. This is a shortened
edition of the workbench's own notes: local paths, test logs and per-decision references are left out.

## The game's localization file
- `Data/Config/Localization.csv`: UTF-8 without BOM, LF line ends, about 16.9 MB, about 25,950 rows. One row per key; columns:
  `Key`, `File` (source group), `Type`, the flags `UsedInMainMenu`, `NoTranslate`, `KeepLoaded`, then `english`, a context
  column for translators, then one column per shipped language. There is no Ukrainian column. [verified]
- `NoTranslate` = `x`: the row is not translated (test, debug and name rows). About 24,700 rows are translatable, about
  155,000 English words; about 22,400 distinct English texts (the rest repeat: translation memory pays off). [verified]
- Fields are quoted when they hold `,` or `"`, inner quotes are doubled. A line break inside a text is the two characters `\n`,
  never a real newline. [verified]
- The game has no plural forms: about 200 strings put a word right after a number the game fills in (`{0}`). Ukrainian needs
  three forms, so such strings get a neutral wording that reads right for any number. [verified]
- Biggest groups by rows: blocks (~8,700), UI incl. voice subtitles (~5,500), shapes (~2,300), items, progression, Twitch
  integration (~1,400 each), challenges (~800). [verified]

## Markup inside texts [verified]
Must survive translation unchanged (the same set as in English; order may change):
- colour tags `[RRGGBB]` … `[-]` (about 2,000 pairs), alpha tags `[AA]`;
- placeholders `{0}`, `{1}`, … (about 650), named ones like `{poi.name}` or `{cvar(...)}` filled by the game;
- key and button icons `[action:...]`, `[button:...]`, gamepad sprites `[sp=...]`, links `[url=...]`, underline `[u]`;
- the two-character line break `\n` (in about 1,140 rows).

Not markup, translated like any text: human words in brackets (sound cues and similar). A handful of rows start or end with
a space on purpose: kept.

## How a new language gets in [verified; in game 2026-11-27]
- A mod is a folder in the game's `Mods` with `ModInfo.xml` and `Config/Localization.csv`. Only this exact file name is
  read; a `Localization.txt` is ignored.
- The game loads its own file first, then the file of every mod, in alphabetical order of the mod folders. Localization is
  read at startup only, so a language change needs a restart (the game offers one).
- A mod file's header: the first cell is the key column; every other header cell must be plain letters or start with
  `context`, or the whole file is rejected. Columns are matched to the known ones without regard to case; an unknown name
  (`ukrainian`) becomes a new column.
- Merge is per cell: for an existing key only non-empty mod cells overwrite; empty cells keep the old value; a new key
  creates a row. Consequences:
  - another mod that redefines a key with only `english` does not erase the Ukrainian cell, whatever the load order;
  - our file must not fill `english` for the game's keys, or it would overwrite the game's English for every player (and
    go stale after a game update). It fills `english` only for the two keys the game uses but does not ship.
- Lookup: the cell of the current language; if empty, the `english` cell; if the key is missing, the key itself. So an
  untranslated key shows English, and an uninstalled mod falls back to English: uninstall = delete the folder.
- The language list in the options shows every language column to the right of `english` whose name has no space, under
  the names from the rows `languageNameEnglish` / `languageNameNative`. Our rows give «Ukrainian / Українська».
- The game's reader turns `\n` into a line break and treats CR or LF as a line end, skipping empty lines: the generated mod
  file uses LF, like the game's own file.
- `ModInfo.xml` (format V2): `Name` letters, digits, `_` and `-`, unique; `DisplayName` not empty; `Version` like `1.1.0`.

## Rendering [in game 2026-11-27]
- One font set for every language. All of `Ґґ Її Єє Іі`, both apostrophes `'` and `ʼ`, `«» — №` render in menus, tooltips
  and the journal, lower and upper case (upper-case menu buttons convert `ґ` to `Ґ` correctly).
- `«»` are plain text for the game: its markup is only in square brackets.
- The compass letters come from a texture named after the language; there is none for Ukrainian, so the letters vanish. The
  game's own option to show English compass letters brings them back; localization cannot fix it, a texture patch would work
  only where the server has it too.
- Long names in lists are not cut: the label shrinks the font, so names visible in lists are kept short.

## Multiplayer [verified; client-only case in game 2026-12-05]
- On joining, a server sends the client only the cells its own mods changed; the client merges them over its own text
  (empty cells never overwrite). Main-menu rows are never sent. After leaving, the client reloads its own text.
- Client has the mod, server does not (the common case): works on any server, including modded servers with EasyAntiCheat
  on; keys added by the server's mods show the server's English. [in game]
- Server has the mod, client does not: clients download the Ukrainian cells but keep their language; Ukrainian is not in
  their list (the language-name rows are main-menu rows and are not sent).
- Both have it: the server's cells win for in-game text, so a server with an older version overrides a newer client: the
  mod page tells server owners that a client-only install is enough and an installed server copy must be kept up to date.
- A server sends its own versions of the gameplay XML, so XML patches made only on the client are replaced: localization is
  the only channel that works client-only.
- EasyAntiCheat refuses only mods with custom code (DLL); a localization-only mod loads with it on. [in game]

## Updates of the game
- Every game version is kept as a separate read-only snapshot. A report compares the last two: new keys, changed English,
  removed keys, changed flags, each with its translation status. V 3.4.0 -> V 3.5.0: 26 new translatable strings, none
  changed or removed. [verified]
- Parts are cut by replaying all snapshots in order, so new keys land in new parts and the borders of translated parts
  never move. [verified]
- About 2,000 block keys are never shown by the game (no block uses them in a visible way); they are detected from the
  game's data and not translated. [verified]
