<#
.SYNOPSIS
Ukrainian text rules shared by validate.ps1 and glossary.ps1 (see .claude/rules/ua-style.md). Dot-source it.
UTF-8 WITH BOM (contains Cyrillic).
#>

# Forbidden calques, whole words, case-insensitive.
$script:SdtdCalqueRegex = New-Object regex ('(?<![\p{L}''])(' +
    'лут(?:а|у|ом|і|ати|аю|ає|аєш|аємо|аєте|ають|ай|айте|ання|ер\p{L}*)?' +
    '|крафт\p{L}*' +
    '|скіл(?:л)?(?:и|ів|ам|ами|ах|а|у|ом|і)?' +
    '|дамаг\p{L}*' +
    '|хіл(?:к\p{L}*|ити|ю|иш|ить|имо|ять|л\p{L}*)' +
    '|просунут(?:ий|ого|ому|им|ім|а|ої|ій|у|ою|е|і|их|ими)' +   # adjective "advanced" (Russian prodvinutyi); verb prosunuty (push through) passes
    ')(?![\p{L}])'), 'IgnoreCase'

# Letters that exist in Russian but not in Ukrainian.
$script:SdtdRussianRegex = New-Object regex '[ыэъёЫЭЪЁ]'

# Obscene words (мат): never allowed, whatever the register decision (glossary/disputes.md D-001). Word-start match, narrow on purpose:
# «страхуй», «ебонітовий», «бляха» must NOT match (checked in selftest).
$script:SdtdObsceneRegex = New-Object regex ('(?<![\p{L}''])(' +
    '(?:на|по|ні|о)?ху(?:й|я|є|ї|ю)\p{L}*' +
    '|\p{L}*пизд\p{L}*' +
    '|бля(?:д\p{L}*|ть)?(?![\p{L}])' +
    '|(?:за|від|при|на|до|по|роз|з|у|в|ви|пере|об|під)?(?:їб|єб)\p{L}*' +
    '|еба(?:т|н|л)\p{L}*' +
    ')'), 'IgnoreCase'

# Crude words above the agreed ceiling: a WARNING to review the line, not an error.
# Ceiling = glossary/disputes.md D-001 (decided 2026-11-27): variant B + срака, курва, бляха are allowed; гівно, сука, мудак are not.
$script:SdtdCrudeRegex = New-Object regex ('(?<![\p{L}''])(' +
    'гівн\p{L}*|сук(?:а|и|у|ою|о)(?![\p{L}])|мудак\p{L}*|мудил\p{L}*' +
    ')'), 'IgnoreCase'
