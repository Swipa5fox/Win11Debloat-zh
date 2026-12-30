<#
    .SYNOPSIS
        Returns the required language catalog names.

    .OUTPUTS
        System.String. The required catalog names.
#>
function Get-LanguageCatalogNames {
    return @('Chrome', 'Features', 'Categories', 'Apps')
}

<#
    .SYNOPSIS
        Lists language folders containing every required JSON catalog.

    .PARAMETER LanguagesPath
        The directory containing language folders. Defaults to $script:LanguagesPath.

    .OUTPUTS
        System.IO.DirectoryInfo. The available language folders.
#>
function Get-AvailableLanguageFolders {
    param([string]$LanguagesPath = $script:LanguagesPath)

    $catalogNames = Get-LanguageCatalogNames
    foreach ($folder in (Get-ChildItem -LiteralPath $LanguagesPath -Directory | Sort-Object Name)) {
        $missingCatalogs = @($catalogNames | Where-Object {
            -not (Test-Path -LiteralPath (Join-Path $folder.FullName "$_.json") -PathType Leaf)
        })
        if ($missingCatalogs.Count -eq 0) { $folder }
    }
}

<#
    .SYNOPSIS
        Resolves a language code to an available Config/Languages folder, or falls back to en-US.
#>
function Resolve-LanguageFolder {
    param(
        [Parameter(Mandatory)]
        [string]$LanguageCode,
        [string]$LanguagesPath = $script:LanguagesPath
    )

    $exactPath = Join-Path $LanguagesPath $LanguageCode
    if (Test-Path -LiteralPath $exactPath -PathType Container) {
        return $LanguageCode
    }

    $languagePrefix = ($LanguageCode -split '-')[0]
    # The filter below would read * and ? as wildcards and match an unrelated language
    if ($languagePrefix -match '[*?]') { return 'en-US' }

    # Hong Kong and Macau use Traditional Chinese, but the first zh-* folder is Simplified
    $folderFilter = if ($LanguageCode -match '^zh-(Hant|HK|MO)\b') { 'zh-TW' } else { "$languagePrefix-*" }
    $prefixMatch = Get-ChildItem -LiteralPath $LanguagesPath -Directory -Filter $folderFilter -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($prefixMatch) {
        return $prefixMatch.Name
    }

    return 'en-US'
}

<#
    .SYNOPSIS
        Loads Chrome/Features/Categories/Apps JSON for a language folder, or returns $null on failure.
#>
function Import-LanguageContent {
    param(
        [Parameter(Mandatory)]
        [string]$LanguageFolder,
        [string]$LanguagesPath = $script:LanguagesPath
    )

    $folderPath = Join-Path $LanguagesPath $LanguageFolder
    $catalogs = @{}
    foreach ($name in (Get-LanguageCatalogNames)) {
        $catalogs[$name] = Import-JsonFile -filePath (Join-Path $folderPath "$name.json")
    }
    if (@($catalogs.Values | Where-Object { -not $_ }).Count) { return $null }

    # Console.json is optional and not part of the required catalog list: only this fork ships one, so a
    # language folder without it has to load anyway. Get-ConsoleText falls back to the English source
    # text when the section is missing or lacks the key.
    $consolePath = Join-Path $folderPath 'Console.json'
    $console = if ([System.IO.File]::Exists($consolePath)) { Import-JsonFile -filePath $consolePath -optionalFile } else { $null }

    return [PSCustomObject]@{
        LanguageCode = $LanguageFolder
        Chrome       = $catalogs.Chrome
        Features     = $catalogs.Features.Features
        UiGroups     = $catalogs.Features.UiGroups
        Categories   = $catalogs.Categories
        Apps         = $catalogs.Apps
        Console      = $console
    }
}

<#
    .SYNOPSIS
        Loads the active language content, falling back to en-US when the requested language fails to load.
#>
function Import-LanguageFile {
    param(
        [string]$LanguageCode = ([System.Globalization.CultureInfo]::CurrentUICulture.Name),
        [string]$LanguagesPath = $script:LanguagesPath
    )

    $resolvedFolder = Resolve-LanguageFolder -LanguageCode $LanguageCode -LanguagesPath $LanguagesPath
    $content = Import-LanguageContent -LanguageFolder $resolvedFolder -LanguagesPath $LanguagesPath

    if (-not $content -and $resolvedFolder -ne 'en-US') {
        Write-Warning "Failed to load language '$resolvedFolder', falling back to en-US."
        $content = Import-LanguageContent -LanguageFolder 'en-US' -LanguagesPath $LanguagesPath
    }

    if (-not $content) {
        Write-Error "Unable to load the en-US language files. The GUI cannot continue without them."
        return $null
    }

    if ($content.LanguageCode -ne 'en-US') {
        $content | Add-Member -MemberType NoteProperty -Name 'Fallback' -Value (Import-LanguageContent -LanguageFolder 'en-US' -LanguagesPath $LanguagesPath)
    }

    return $content
}

<#
    .SYNOPSIS
        Returns the CLDR plural category ('one', 'other', etc.) for a count in the given language.

    .DESCRIPTION
        Each language's CLDR plural rule is its own case, keyed by language prefix ('en' matches
        both 'en-US' and 'en-GB'). A language without a case falls back to the English rule, which
        is also correct for Dutch and German but wrong for languages with 3+ plural categories or
        a different singular/plural split.
#>
function Get-PluralCategory {
    param(
        [Parameter(Mandatory)]
        [string]$LanguageCode,
        [Parameter(Mandatory)]
        [int]$Count
    )

    $languagePrefix = ($LanguageCode -split '-')[0].ToLowerInvariant()

    switch ($languagePrefix) {
        'zh' { return 'other' }
        # Portuguese CLDR rule: 'one' for 0 and 1, 'many' for positive multiples
        # of 1,000,000, and 'other' for every remaining count.
        'pt' {
            if ($Count -le 1) {
                return 'one'
            }

            if ($Count % 1000000 -eq 0) {
                return 'many'
            }

            return 'other'
        }
        # French CLDR rule: 'one' covers 0 and 1, 'other' every remaining count. CLDR also
        # defines 'many' for whole multiples of 1,000,000, but it is deliberately not
        # returned here: the catalogs ship no '_many' variants, and a category with no
        # matching key falls through to the bare key (which does not exist) rather than
        # to '_other', so returning 'many' would show the English text at that count.
        'fr' {
            if ($Count -le 1) {
                return 'one'
            }

            return 'other'
        }
        # Japanese CLDR rule: no grammatical plural, every count is 'other'.
        'ja' {
            return 'other'
        }
        # Russian CLDR rule for whole numbers: 'one' for 1, 21, 31... (not 11), 'few' for 2-4, 22-24...
        # (not 12-14), 'many' for every other count (0, 5-20, 25-30...).
        'ru' {
            $absoluteCount = [Math]::Abs($Count)
            $lastDigit = $absoluteCount % 10
            $lastTwoDigits = $absoluteCount % 100
            if ($lastDigit -eq 1 -and $lastTwoDigits -ne 11) {
                return 'one'
            }

            if ($lastDigit -ge 2 -and $lastDigit -le 4 -and ($lastTwoDigits -lt 12 -or $lastTwoDigits -gt 14)) {
                return 'few'
            }

            return 'many'
        }
        # Korean and Vietnamese have no grammatical plural, like Japanese, so every count is 'other'.
        'ko' {
            return 'other'
        }
        'vi' {
            return 'other'
        }
        # Hungarian CLDR rule: 'one' for exactly 1, 'other' for every remaining count.
        # Same split as English, listed explicitly so the rule is documented per language.
        'hu' {
            if ($Count -eq 1) {
                return 'one'
            }

            return 'other'
        }
        # Ukrainian CLDR rule for whole numbers: 'one' for counts ending in 1 (except 11),
        # 'few' for counts ending in 2-4 (except 12-14), 'many' for every other count.
        'uk' {
            $n = [Math]::Abs($Count)
            $mod10 = $n % 10
            $mod100 = $n % 100

            if ($mod10 -eq 1 -and $mod100 -ne 11) {
                return 'one'
            }

            if ($mod10 -in 2..4 -and $mod100 -notin 12..14) {
                return 'few'
            }

            return 'many'
        }
        # English CLDR rule: singular only for exactly 1, plural otherwise. Also correct for Dutch/German.
        default {
            if ($Count -eq 1) {
                return 'one'
            }

            return 'other'
        }
    }
}

<#
    .SYNOPSIS
        Returns a language and its Fallback (if any) as an ordered lookup chain, skipping nulls.
#>
function Get-LanguageFallbackChain {
    param(
        [object]$Lang
    )

    return @($Lang, $Lang.Fallback) | Where-Object { $_ }
}

<#
    .SYNOPSIS
        Looks up a translated value from the active language, falling back to en-US, then to the key itself.

    .DESCRIPTION
        Chrome keys are flat strings, so -Section and -Field are omitted for those. Keys in the other
        sections (FeatureId/GroupId/CategoryId/AppId) resolve to an object, so -Field picks the property
        on it (Label, ToolTip, ApplyText, UndoLabel, ApplyUndoText for Features/UiGroups/Categories;
        FriendlyName, Description for Apps).

        When -Count is supplied, tries the plural-suffixed key ("$Key`_$category") before the bare key,
        so callers don't need to add a plural variant for every string, only the ones that need one.
    .OUTPUTS
        System.String. The translated string, or the original Key if no language has it.
#>
function Get-Translation {
    param(
        [Parameter(Mandatory)]
        [string]$Key,
        [string]$Field,
        [object]$Lang = $script:Lang,
        [Nullable[int]]$Count,
        [object[]]$FormatArgs,
        [ValidateSet('Chrome', 'Features', 'UiGroups', 'Categories', 'Apps')]
        [string]$Section = 'Chrome'
    )

    $resolved = $Key
    :language foreach ($language in $Lang, $Lang.Fallback) {
        $catalog = $language.$Section
        if (-not $catalog) { continue }

        # Each language has its own plural rule, so the fallback needs its own suffix.
        $names = if ($null -ne $Count) { "${Key}_$(Get-PluralCategory -LanguageCode $language.LanguageCode -Count $Count)", $Key } else { $Key }
        foreach ($name in $names) {
            $entry = $catalog.PSObject.Properties[$name]
            if ($entry -and $Field) { $entry = $entry.Value.PSObject.Properties[$Field] }
            if ($entry) {
                $resolved = [string]$entry.Value
                break language
            }
        }
    }

    if ($FormatArgs.Count -gt 0) {
        try {
            return $resolved -f $FormatArgs
        }
        catch {
            Write-Warning "Translation '$Key' has a placeholder mismatch with its format arguments: $($_.Exception.Message)"
        }
    }

    return $resolved
}

<#
    .SYNOPSIS
        Looks up a translated label for one value of a UiGroup, falling back to en-US, then to the feature ID.

    .DESCRIPTION
        UiGroups[GroupId].Values in the language files is a FeatureId -> Label map, one level deeper
        than Get-Translation's -Field lookup handles, so this has its own small fallback walk instead
        of overloading Get-Translation's flat-field shape.
#>
function Get-GroupValueTranslation {
    param(
        [Parameter(Mandatory)]
        [string]$GroupId,
        [Parameter(Mandatory)]
        [string]$FeatureId,
        [object]$Lang = $script:Lang
    )

    if (-not $Lang) {
        return $FeatureId
    }

    foreach ($candidateLang in (Get-LanguageFallbackChain -Lang $Lang)) {
        if (-not $candidateLang.UiGroups) { continue }

        $group = $candidateLang.UiGroups.$GroupId
        if (-not $group -or -not $group.Values) { continue }

        $valueEntry = $group.Values.PSObject.Properties[$FeatureId]
        if ($valueEntry) {
            return [string]$valueEntry.Value
        }
    }

    return $FeatureId
}

<#
    .SYNOPSIS
        Flattens a loaded language object into a sorted set of dotted key paths.

    .DESCRIPTION
        Chrome.json keys are already flat and are used as-is. Features/UiGroups/Categories/Apps
        keys are one level deeper (EntryId -> {Field: value}), so each field becomes its own
        "Section.EntryId.Field" path (e.g. "Features.DisableTelemetry.Label"). UiGroups' nested
        Values map becomes "UiGroups.GroupId.Values.FeatureId". Used by Get-LanguageKeyReport in
        Tools to diff one language's key set against another's.
#>
function Get-LanguageKeyPaths {
    param(
        [Parameter(Mandatory)]
        [object]$Lang
    )

    $paths = New-Object System.Collections.Generic.List[string]

    foreach ($chromeKey in @($Lang.Chrome.PSObject.Properties.Name)) {
        if ([string]::IsNullOrEmpty($chromeKey)) { continue }
        $paths.Add($chromeKey)
    }

    foreach ($sectionName in 'Features', 'Categories', 'Apps') {
        $section = $Lang.$sectionName
        if (-not $section) { continue }

        foreach ($entryId in @($section.PSObject.Properties.Name)) {
            if ([string]::IsNullOrEmpty($entryId)) { continue }
            foreach ($field in @($section.$entryId.PSObject.Properties.Name)) {
                if ([string]::IsNullOrEmpty($field)) { continue }
                $paths.Add("$sectionName.$entryId.$field")
            }
        }
    }

    foreach ($groupId in @($Lang.UiGroups.PSObject.Properties.Name)) {
        if ([string]::IsNullOrEmpty($groupId)) { continue }
        $group = $Lang.UiGroups.$groupId
        foreach ($field in @($group.PSObject.Properties.Name)) {
            if ([string]::IsNullOrEmpty($field)) { continue }
            if ($field -eq 'Values') {
                foreach ($featureId in @($group.Values.PSObject.Properties.Name)) {
                    if ([string]::IsNullOrEmpty($featureId)) { continue }
                    $paths.Add("UiGroups.$groupId.Values.$featureId")
                }
                continue
            }
            $paths.Add("UiGroups.$groupId.$field")
        }
    }

    return @($paths | Sort-Object -Unique)
}

<#
    .SYNOPSIS
        Replaces %LANG:Key% markers with translated text or dynamic language resources.

    .DESCRIPTION
        Resolves Chrome catalog markers using the active language and its English fallback.
        Supports embedded text or dynamic resources for windows that allow language changes.
        Throws when a marker's key is missing from both languages.

    .PARAMETER Xaml
        The XAML text containing %LANG:Key% markers to replace.

    .PARAMETER Lang
        The loaded language object and its optional Fallback. Defaults to $script:Lang.

    .PARAMETER DynamicResources
        Uses DynamicResource references to Language_<key> resources for live language updates.
        The window must provide those resources. When omitted, embeds XML-escaped translated text.

    .OUTPUTS
        System.String. The XAML text with localization markers replaced.
#>
function ConvertTo-LocalizedXaml {
    param(
        [Parameter(Mandatory)]
        [string]$Xaml,
        [object]$Lang = $script:Lang,
        # For live windows, keep a resource reference instead of embedding the translated text.
        [switch]$DynamicResources
    )

    $missingKeys = New-Object System.Collections.Generic.List[string]

    $evaluator = [System.Text.RegularExpressions.MatchEvaluator]{
        param($match)
        $key = $match.Groups[1].Value
        $resolvesSomewhere = @(Get-LanguageFallbackChain -Lang $Lang) | Where-Object { $_.Chrome -and $_.Chrome.PSObject.Properties[$key] }
        if (-not $resolvesSomewhere) { $missingKeys.Add($key) }
        if ($DynamicResources) { return "{DynamicResource Language_$key}" }
        $value = if ($resolvesSomewhere) { Get-Translation -Key $key -Lang $Lang } else { $key }
        # Literal line breaks in XML attributes are normalized to spaces by the reader.
        # Character references preserve translated paragraphs in Text/ToolTip attributes.
        return [System.Security.SecurityElement]::Escape($value).Replace("`r", '&#xD;').Replace("`n", '&#xA;')
    }

    $result = [System.Text.RegularExpressions.Regex]::Replace($Xaml, '%LANG:([A-Za-z0-9_]+)%', $evaluator)

    if ($missingKeys.Count -gt 0) {
        throw "Unresolved localization marker(s) in XAML, key(s) not found in any language: $($missingKeys -join ', ')"
    }

    return $result
}

<#
    .SYNOPSIS
        Returns the localized text for a console or log message, keyed by its English source text.

    .DESCRIPTION
        Console and log output is written as inline English literals all over the scripts, well
        before the GUI localization framework existed. Rather than inventing a semantic key for
        every one of those strings and parking them in Chrome.json (a GUI-shaped file), the English
        source text itself is the key: a Console.json in the active language folder maps English
        source -> localized text.

        Lookup walks the same chain as every other translation (active language, then en-US), and
        falls back to the English source text itself. That fallback is what keeps a partially
        translated or entirely missing Console.json printing readable English instead of a key
        name or an empty line.

        Callers that run without an active language (the standalone launcher and the background
        runspaces that load the apps list) resolve Console.json for the current UI culture on
        first use instead, so console text stays localized there too.

        -FormatArgs fills the {0}, {1}... placeholders in the resolved text. Call sites that used
        string interpolation convert their variables into placeholders in first-seen order, so the
        numbering here matches the order the call site passed them in.
#>
function Get-ConsoleText {
    param(
        [Parameter(Mandatory, Position = 0)]
        [string]$Text,
        [object[]]$FormatArgs = $null,
        [object]$Lang = $script:Lang
    )

    # $global:Win11DebloatConsoleLanguage pins console output to one language. The Pester suite sets
    # it so assertions can match the English source strings regardless of the machine's UI culture;
    # it is never set during a normal run.
    if ($global:Win11DebloatConsoleLanguage) {
        $Lang = Get-ConsoleFallbackLanguage
    }

    $chain = @(Get-LanguageFallbackChain -Lang $Lang)
    if ($chain.Count -eq 0) {
        $chain = @(Get-ConsoleFallbackLanguage)
    }

    $resolved = $Text

    foreach ($candidateLang in $chain) {
        if (-not $candidateLang.Console) { continue }

        $entry = $candidateLang.Console.PSObject.Properties[$Text]
        if ($entry) {
            $resolved = [string]$entry.Value
            break
        }
    }

    if ($null -ne $FormatArgs -and $FormatArgs.Count -gt 0) {
        try {
            return $resolved -f $FormatArgs
        }
        catch {
            # A malformed placeholder in a translation must never take down a console message.
            return $resolved
        }
    }

    return $resolved
}

<#
    .SYNOPSIS
        Lazily loads Console.json for the current UI culture, for callers with no active language.

    .DESCRIPTION
        Standalone launcher scripts and background runspaces print console text without ever calling
        Import-LanguageFile, so $script:Lang is empty there. Rather than making every such call site
        load a full language, Get-ConsoleText falls back to this: resolve the folder for the current
        UI culture (same exact/prefix/en-US rules) and read just Console.json. The result is cached
        per runspace, including the negative case, so a language without Console.json pays the
        directory probe only once.
#>
function Get-ConsoleFallbackLanguage {
    if (-not $script:ConsoleFallbackLoaded) {
        $script:ConsoleFallbackLoaded = $true
        $script:ConsoleFallbackLanguage = $null

        # $PSScriptRoot is Scripts/FileIO, so two levels up is the Win11Debloat root.
        $languagesPath = $script:LanguagesPath
        if (-not $languagesPath) {
            $languagesPath = Join-Path (Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent) 'Config\Languages'
        }

        if (Test-Path -LiteralPath $languagesPath -PathType Container) {
            $cultureName = if ($global:Win11DebloatConsoleLanguage) {
                [string]$global:Win11DebloatConsoleLanguage
            }
            else {
                [System.Globalization.CultureInfo]::CurrentUICulture.Name
            }

            $resolved = Resolve-LanguageFolder -LanguageCode $cultureName -LanguagesPath $languagesPath
            $consolePath = Join-Path (Join-Path $languagesPath $resolved) 'Console.json'

            $script:ConsoleFallbackLanguage = [PSCustomObject]@{
                LanguageCode = $resolved
                Console      = if ([System.IO.File]::Exists($consolePath)) { Import-JsonFile -filePath $consolePath } else { $null }
            }
        }
    }

    return $script:ConsoleFallbackLanguage
}
