---
paths:
  - "chunks_ua/**"
  - "glossary/**"
  - "build/**"
---

# UA translation checklist (7 Days to Die)

## Voice
- Post-apocalyptic, harsh survival. Living, natural Ukrainian gamer language: no officialese (канцелярит), no Russian calques, no word-for-word MT.
- Forbidden calques (never in UA text): лут, лутати, крафт, крафтити, скіли, дамаг, хілка, просунутий (рос. «продвинутый»; user 2026-12-02), безумний (user 2026-12-18; `glossary/style_flags.txt`).
  Use: здобич / обшукувати, виготовлення / виготовити, навички, шкода, аптечка/лікування, передовий / вдосконалений / майстерний / хитрий.
- «Виглядати» in the sense «to look (like), to appear» is a calque (user 2026-12-10, D-050): «мати вигляд», «вигляд у тебе кепський»,
  «наганяйте страху», «додайте собі шику», «будьте як…», «виходить чудово». «Виглядати з вікна / когось» (peek, wait for) is fine. Check `glossary/glossary.json` first; never load `_reference_readonly/pz/glossary.json` whole (2.9 MB).
- A glossary term with status `approved` is locked: change its `ua` only through an item in `glossary/disputes.md` (ends with an empty
  `Decision:` line). Technical fields that change no text (`forms`, `context`, `note`, false-hit `forbidden`) are fixed without a dispute
  and logged in `disputes_archive.md`, section «Вирішено самостійно» (+ index line in `disputes.md`) (`docs/working-agreements.md`, "Autonomy").
- Keep UI strings short (UA runs ~1.2-1.5x longer than EN): buttons, tabs, HUD labels, item names.
- US units -> metric with natural rounding when the number is written in the string; a number filled in by code (`{0}`) keeps its value,
  only the unit word is translated.
- Plurals: the game has no plural forms. When a word follows a number filled in by code (`{0} days`, `Kill {0} zombies`), use a neutral
  form that reads right for any number: «Днів: {0}», «{0} д.», «Убити зомбі: {0}». Never pick one case form (днів/дні/день) for `{0}`.
- A level / tier number follows the noun: «рівня 5», «завдання рівня 1», «досвід до рівня 56», never «5 рівня» (applied at the
  LanguageTool pass 2026-12-03, 14 rows).
- Ukrainian apostrophe: `'` (U+0027) everywhere. The spike showed both `'` and `ʼ` render and look alike in the game font, so the plain one
  wins (easy to type and check). `ʼ` is not used.
  Quotes `«»` only where EN has quotes.

## Humor and crude language (user decision 2026-11-27)
7DTD is full of jokes: ironic item/perk descriptions, puns in names, folksy trader talk, crude bandit and quest-letter lines.
- Keep the joke, not the words: an EN pun or idiom gets a Ukrainian pun/idiom with the same effect («drunk as shit» -> «п'яний у дим»,
  «kick ass» -> by register). A flat literal translation that kills the joke is a defect, like a wrong term.
- No open obscenity: мат never appears (validator ERROR, `scripts/ua_rules.ps1`). Register ceiling (D-001, decided 2026-11-27):
  everyday swearing without мат — чорт, біс, трясця, капець, лайно, дупа, срака, курва, бляха, засранець, покидьок, виродок, падлюка,
  сучий син, «щоб ти здох», «до біса». Above the ceiling (validator WARNING, soften): гівно, сука, мудак/мудило.
- Keep the speaker's voice: bandits are rough, trader Bob is folksy, Jen is cheeky, quest letters from gangs are mocking. Rough within the
  ceiling is fine; neutral officialese is not.
- When the right level of roughness for a line (or a recurring word) is unclear, do not guess: open a dispute in `glossary/disputes.md`
  with 2-3 variants at different levels (A softest ... C roughest), a recommendation, and the keys it affects; translate with the
  recommendation meanwhile and list the key in the wave report.
- Store brands (Shamway, Pass-N-Gas, Working Stiffs, Crack-A-Book, Pop-N-Pills, Mo Power, Shotgun Messiah, Savage Country): creative pun
  translation (D-002 revised to C, 2026-12-01); names from the glossary (tag `brand`, D-020). The original Latin name goes in as a hint,
  because building textures show it: in a brand's own description, in brackets right after the first mention of the brand, no new `\n` (D-021 B):
  «…від «Скам-По» (на вивісках — Shamway).»; if the brand is not named, append «Бренд «…» (на вивісках — <EN>).» to the last
  paragraph, still without a new `\n`; where the
  item has no own description, per D-020 (Latin in brackets in sign / crate / POI names). Brand in «» next to a common noun, bare alone.
- Joke names of items/effects/perks that exist only as text: translate the pun within the ceiling (D-003 B: «Краплі "Капець"»,
  «Солодкі дупці», «Лайняна здобич», «Щасливий чортяка»).
- Names of perks, books, magazines, items (user 2026-11-27): atmosphere first. Look for the double meaning, pun or reference in the EN
  name and carry it over («Глибоке проникнення», «Мазутна мавпа», «У дрова»); use the known Ukrainian title of a referenced show or film
  («МастерШеф»). A plain literal name only when the EN name is plain. Never replace an EN reference with a Russian/Soviet meme or quote.
- Where it lives (2026-11-27 count, EN regex, rough): strong profanity in ~179 rows (UI_Subtitles 158, Quest letters 12, progression 4,
  items 3, buffs 2); mild crude humor in ~118 more (UI_Subtitles 90, the rest in items, twitch, progression, buffs).

## Words that look Russian (user 2026-12-02; reason given 2026-12-18)
- Why: Ukrainian players are almost all bilingual and read on autopilot. Letters only Ukrainian has (і, ї, є, ґ, ') tell the eye
  «this is Ukrainian»; a line without them is undecided until read. A word the same as, or close to, its Russian counterpart
  (безумний ~ безумный, Удача, Громила) then triggers «was this even translated?», and the line reads as a russism or as MT,
  even when the word is in the dictionary.
- So: when a good synonym exists that people know and use (not one that lives only in dictionaries), prefer it: Дубина -> Довбня /
  Дрюк; Удача -> Талан; Громила -> Здоровань / Викидайло; Костолом -> Кістколом; Порядок -> Лад; Слабак -> Хирляк; безумний ->
  несамовитий / божевільний, безумство -> божевілля / шаленство (D-070). Most weight in names, titles, ranks, slang, lore, short
  labels; in running text where a plain synonym fits as well. Looking alike is not by itself a reason to change a word.
- Safeguards: never for basic words (вода, рука, сила) or UI terms where clarity suffers; internationalisms stay (Ковбой, Сталкер,
  Самурай, Генерал, Атлет, Снайпер); no rare archaisms players will not understand. An `approved` glossary term changes only
  through a dispute. Already translated text is not rewritten silently: list candidates for the user, the user decides.
- If the rule causes harm (unclear words, churn, conflicts with the glossary), note it in the wave report.

## Markup and syntax (game-breaking if wrong)
- Keys identical to the source; no new/removed/renamed/duplicated keys; no empty UA values (leave the row out instead: the game falls back to English).
- Keep byte-for-byte: color tags `[DECEA3]`, `[FFB400]`, `[00FF00]`, any `[RRGGBB]` and the closing `[-]`; placeholders `{0}` `{1}` `{2}`
  (count and numbers must match EN, order may change); key bindings `[action:local:Activate]`, `[action:permanent:Activate]` and every other
  `[action:...]`; `{cvar(...)}`-style tokens. Only exception: a `{cvar(name:format)}` whose format text the player sees may carry
  a translated format when the exact EN -> UA pair is listed in `glossary/markup_exceptions.csv` (D-058; `validate.ps1` checks
  that the pair is safe: same name, same `;` sections and `#` count, no `0-9 . , % \ ' " : [ ] E e` in the UA format).
- Line break = the two characters backslash + `n` (`\n`) exactly as in EN; never a real newline inside a field unless EN has one.
- CSV: a field containing `,` `"` or a newline is wrapped in `"..."`, inner `"` doubled (`""`). Count of fields per row must match the header.
- Do not translate rows marked `NoTranslate` (`x`) in vanilla; editor/debug categories are lowest priority.

## Files
- UTF-8 without BOM, CRLF (`scripts/normalize.ps1 -Path <file>` after every Write: the Write tool produces LF).
- Final mod file: `build/<Mod>/Config/Localization.csv` (the game reads only this name), header `Key,english,ukrainian`, `english` filled only for
  `chunks_ua/extra` keys (D-028 B), LF like vanilla; generated by script from approved chunks, never edited by hand.
