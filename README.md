# 7 Days to Die Ukrainian localization: how the work is done

*Українська версія — нижче.*

A showcase of the workbench behind the Ukrainian localization of 7 Days to Die. It shows how the work is organised and
checked. The full pipeline and the translation data stay in the author's private repository; access can be given on request.

The mod itself: [Ukrainian Localization on Nexus Mods](https://www.nexusmods.com/7daystodie/mods/14422).

## Results (measured 2026-12-10)

| | |
|---|---|
| Release | 1.1.0 for game version V 3.5.0 (b16); first release 1.0.0 on 2026-12-08, 12 days after the work started |
| Scope | 22,755 strings, about 142,000 English words translated into about 125,000 Ukrainian words (words counted as runs of letters, without tags and placeholders): all player-visible text of the base game (menus, items, blocks, skills, quests, challenges, loading tips, NPC and bandit voice lines, Twitch integration, editor tools). About 2,000 block keys that the game never displays were identified from its data and left out |
| Terminology | glossary of 952 terms (916 approved); 49 terminology and style questions decided by the author and logged with the reasons |
| Game updates | V 3.5.0 handled on 2026-12-10 (26 new strings, release 1.1.0): a diff between game snapshots finds new, changed and removed strings; part borders never move, so translated files stay stable |
| Compatibility | adds Ukrainian as a selectable language and never replaces English; client-only, works with EasyAntiCheat on and on servers that do not have the mod (checked in game) |

This is an unofficial fan translation, not affiliated with or endorsed by The Fun Pimps.

## How the work is organised

- **Small parts with fixed gates.** The game text is cut into parts of up to 250 strings or 2,000 words. A part is translated with its
  glossary subset and references to earlier decisions, then checked: the validator (keys, placeholders, colour tags, key
  bindings, line breaks, CSV fields, stale English, forbidden calques, Russian-only letters, register), spelling and grammar
  (offline Hunspell and LanguageTool, advisory), name collisions and string length. A part with validator errors is not
  committed.
- **The translator decides.** Approved glossary terms are locked: changing one goes through a written dispute with options,
  a recommendation and the affected strings, and the author decides. The AI agent decides only small things alone, lists
  each such decision in its report and keeps every quality gate (`docs/working-agreements.md`, "Autonomy").
- **A style guide, not a word list.** Natural Ukrainian gamer language; jokes and puns carried over, not translated word
  for word; an agreed ceiling for crude language; neutral forms where the game fills in numbers it cannot inflect; store
  brands translated as puns with the original name kept as a hint (`.claude/rules/ua-style.md`).
- **Engine facts verified in the game.** How a new language is discovered, how mods merge, what reaches a client on a
  multiplayer server, which glyphs render: verified and recorded before relying on them (`docs/7dtd-format.md`).
- **AI use, stated openly.** AI agents (Claude Code) draft translations and run the checks; terminology, decisions, the final
  review and testing in the game are the author's.
- **Respect for others' work.** Game text is never embedded in the tools: they read it from the player's own copy of the
  game. This repository was built by `scripts/publish.ps1`, which refuses to publish any file that contains text from the
  game or other mods, personal data, or third-party code.

## What is in this repository

| Path | What it shows |
|---|---|
| `CLAUDE.md` | how the AI agent is instructed: boundaries, read-only areas, encoding rules |
| `docs/working-agreements.md` | the working method: gates, what the agent decides alone and what goes to the author, lessons learned |
| `docs/tools.md` | every script of the pipeline, how it is called, the recipe for a translation part and for a game update |
| `docs/7dtd-format.md` | verified facts about the game's localization format and loading |
| `.claude/` | the style guide and coding rules, a hook that blocks writes to reference data |
| `scripts/validate.ps1`, `ua_rules.ps1`, `glossary_lib.ps1` | the validation gate, Ukrainian text rules, the glossary format and term matcher |
| `scripts/collisions.ps1`, `diff.ps1` | the name-collision report, the game-update report |
| `scripts/publish.ps1` | the export that keeps third-party text and personal data out of public repositories |

The scripts here are excerpts (Windows PowerShell 5.1): they depend on the rest of the private pipeline and on data that is
not published, so they are meant to be read, not run.

## License

Copyright (c) 2026 Bohdan Plotnikov (plofis). All rights reserved: no license is granted. The code is published to be read;
copying, modifying or redistributing it needs the author's permission.

---

# Українська локалізація 7 Days to Die: як влаштована робота

Вітрина робочого середовища, у якому створено українську локалізацію 7 Days to Die. Тут видно, як організовано й
перевіряється робота. Повний конвеєр і дані перекладу лишаються в приватному репозиторії автора; доступ — на запит.

Сам мод: [Ukrainian Localization на Nexus Mods](https://www.nexusmods.com/7daystodie/mods/14422).

## Результати (виміряно 2026-12-10)

| | |
|---|---|
| Реліз | 1.1.0 для версії гри V 3.5.0 (b16); перший реліз 1.0.0 — 2026-12-08, через 12 днів після початку роботи |
| Обсяг | 22 755 рядків, близько 142 000 англійських слів, у перекладі — близько 125 000 українських (словом вважається послідовність літер, без тегів і плейсхолдерів): увесь текст базової гри, який бачить гравець (меню, предмети, блоки, навички, завдання, випробування, поради на завантаженні, репліки NPC і бандитів, інтеграція з Twitch, інструменти редактора). Близько 2 000 ключів блоків, яких гра ніколи не показує, визначено за її даними й не перекладено |
| Термінологія | глосарій на 952 терміни (916 затверджено); 49 питань термінології та стилю вирішив автор, рішення записано з причинами |
| Оновлення гри | V 3.5.0 опрацьовано 2026-12-10 (26 нових рядків, реліз 1.1.0): порівняння знімків гри знаходить нові, змінені й видалені рядки; межі частин не зсуваються, тож перекладені файли лишаються стабільними |
| Сумісність | додає українську як окрему мову й ніколи не замінює англійську; лише на клієнті, працює з увімкненим EasyAntiCheat і на серверах без мода (перевірено в грі) |

Це неофіційний фанатський переклад, не пов'язаний із The Fun Pimps і не схвалений ними.

## Як організовано роботу

- **Невеликі частини з незмінними перевірками.** Текст гри поділено на частини до 250 рядків або 2 000 слів. Частину перекладають із її
  витягом із глосарія та посиланнями на попередні рішення, далі — перевірки: валідатор (ключі, плейсхолдери, теги кольору,
  клавіші, переноси рядків, поля CSV, застаріла англійська, заборонені кальки, російські літери, регістр лайки), правопис і
  граматика (офлайн Hunspell і LanguageTool, як підказки), однакові назви для різних речей і довжина рядків. Частина з
  помилками валідатора не потрапляє в коміт.
- **Рішення за перекладачем.** Затверджені терміни глосарія заблоковано: зміна проходить через письмову суперечку з
  варіантами, рекомендацією й переліком рядків, вирішує автор. AI-агент сам ухвалює лише дрібні рішення, перелічує кожне у
  звіті й не пропускає жодної перевірки (`docs/working-agreements.md`, розділ «Autonomy»).
- **Посібник зі стилю, а не список слів.** Жива українська мова гравців; жарти й каламбури передано, а не перекладено
  дослівно; погоджена межа грубої лексики; нейтральні форми там, де гра підставляє числа без відмінювання; назви
  магазинів — каламбурами з оригінальною назвою як підказкою (`.claude/rules/ua-style.md`).
- **Факти про рушій перевірено в грі.** Як гра знаходить нову мову, як зливаються моди, що отримує клієнт на сервері, які
  гліфи відображаються: перевірено й записано, перш ніж на це спиратися (`docs/7dtd-format.md`).
- **Відкрито про AI.** AI-агенти (Claude Code) готують чернетки перекладу й запускають перевірки; термінологія, рішення,
  фінальна вичитка й тестування в грі — за автором.
- **Повага до чужої праці.** Текст гри не вбудовано в інструменти: вони читають його з копії гри самого гравця. Цей
  репозиторій зібрано скриптом `scripts/publish.ps1`, який відмовляється публікувати файл із текстом гри чи інших модів,
  особистими даними або чужим кодом.

## Що в цьому репозиторії

| Шлях | Що показує |
|---|---|
| `CLAUDE.md` | інструкції для AI-агента: межі, зони лише для читання, правила кодування |
| `docs/working-agreements.md` | метод роботи: перевірки, що агент вирішує сам і що — автор, винесені уроки |
| `docs/tools.md` | усі скрипти конвеєра, як їх викликати, порядок роботи з частиною перекладу й з оновленням гри |
| `docs/7dtd-format.md` | перевірені факти про формат локалізації гри та її завантаження |
| `.claude/` | посібник зі стилю й правила коду, хук, що блокує запис у довідкові дані |
| `scripts/validate.ps1`, `ua_rules.ps1`, `glossary_lib.ps1` | валідатор, правила українського тексту, формат глосарія й пошук термінів |
| `scripts/collisions.ps1`, `diff.ps1` | звіт про однакові назви, звіт про оновлення гри |
| `scripts/publish.ps1` | експорт, що не пускає чужий текст і особисті дані в публічні репозиторії |

Скрипти тут — фрагменти (Windows PowerShell 5.1): вони залежать від решти приватного конвеєра й від неопублікованих
даних, тож їх можна читати, але не запускати.

## Ліцензія

Copyright (c) 2026 Bohdan Plotnikov (plofis). Усі права застережено: ліцензію не надано. Код опубліковано для читання;
копіювання, зміна чи поширення — лише з дозволу автора.
