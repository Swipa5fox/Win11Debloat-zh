<#
    .SYNOPSIS
        Builds versioned runtime release assets.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^\d{4}\.\d{2}\.\d{2}(?:-r[1-9]\d*)?$')]
    [string]$Version,
    [Parameter(Mandatory)]
    [string]$OutputDirectory,
    [string]$SourcePath
)

$ErrorActionPreference = 'Stop'

# $PSScriptRoot is still empty while an advanced script binds its parameters, so a default
# written in the param block silently becomes ''. Resolve it here, where the script scope exists.
if ([string]::IsNullOrWhiteSpace($SourcePath)) {
    $SourcePath = Split-Path -Parent $PSScriptRoot
}

$null = [datetime]::ParseExact($Version.Substring(0, 10), 'yyyy.MM.dd', [cultureinfo]::InvariantCulture)
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory)
New-Item -ItemType Directory -Path $outputPath -Force | Out-Null
foreach ($name in 'Win11Debloat.zip', 'SHA256SUMS', 'Get.ps1') {
    if (Test-Path -LiteralPath (Join-Path $outputPath $name)) {
        throw "Output already exists: $name. Use a fresh output directory."
    }
}

$workPath = Join-Path $outputPath ('staging-' + [guid]::NewGuid().ToString('N'))
$packageName = "Win11Debloat-$Version"
$packagePath = Join-Path $workPath $packageName
$archivePath = Join-Path $outputPath 'Win11Debloat.zip'
# The repository keeps every upstream locale so that merging upstream never conflicts over
# translations this fork does not maintain. Only the two shipped languages reach the archive,
# and the list is discovered rather than hardcoded so a new upstream locale is excluded too.
$retainedLanguageFolders = @('en-US', 'zh-CN')
$excludedPaths = @(
    '.git', '.github', '.gitattributes', '.gitignore', 'Tests', 'Tools', 'Logs', 'Backups',
    'LastUsedSettings.json', 'Config/LastUsedSettings.json',
    'Scripts/Get.ps1' # Published as a separate asset, the package does not use it
)
$languagesPath = Join-Path $SourcePath 'Config/Languages'
if (Test-Path -LiteralPath $languagesPath) {
    $excludedPaths += Get-ChildItem -LiteralPath $languagesPath -Directory |
        Where-Object { $_.Name -notin $retainedLanguageFolders } |
        ForEach-Object { "Config/Languages/$($_.Name)" }
}

# Prune excluded directories before descending, including output staged inside the source tree.
function Copy-ReleaseDirectory([string]$Path, [string]$RelativePath = '') {
    foreach ($item in Get-ChildItem -LiteralPath $Path -Force) {
        $relativeItemPath = ($RelativePath + '/' + $item.Name).TrimStart('/')
        if ($relativeItemPath -in $excludedPaths -or $item.FullName -in @($outputPath, $workPath)) { continue }
        $destination = Join-Path $packagePath $relativeItemPath
        if ($item.PSIsContainer) {
            New-Item -ItemType Directory -Path $destination -Force | Out-Null
            Copy-ReleaseDirectory $item.FullName $relativeItemPath
        }
        else {
            Copy-Item -LiteralPath $item.FullName -Destination $destination
        }
    }
}

try {
    New-Item -ItemType Directory -Path $packagePath -Force | Out-Null
    Copy-ReleaseDirectory $SourcePath
    $scriptPath = Join-Path $packagePath 'Win11Debloat.ps1'
    $text = [IO.File]::ReadAllText($scriptPath)
    $versionPattern = '(?m)^\$script:Version = "[^"\r\n]+"\r?$'
    if ([regex]::Matches($text, $versionPattern).Count -ne 1) {
        throw 'Expected exactly one script version assignment.'
    }
    $text = [regex]::Replace($text, $versionPattern, ('$script:Version = "' + $Version + '"'))
    [IO.File]::WriteAllText($scriptPath, $text, [Text.UTF8Encoding]::new($true))

    Compress-Archive -LiteralPath $packagePath -DestinationPath $archivePath
    $hash = (Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::WriteAllText((Join-Path $outputPath 'SHA256SUMS'), "$hash  Win11Debloat.zip`n", [Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath (Join-Path $SourcePath 'Scripts/Get.ps1') -Destination (Join-Path $outputPath 'Get.ps1')
}
finally {
    # Only remove this invocation's generated staging directory inside the output directory.
    $resolvedWorkPath = [IO.Path]::GetFullPath($workPath)
    if ($resolvedWorkPath.StartsWith($outputPath.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $resolvedWorkPath)) {
        Remove-Item -LiteralPath $resolvedWorkPath -Recurse -Force
    }
}
