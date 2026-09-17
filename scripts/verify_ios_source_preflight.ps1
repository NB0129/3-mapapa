[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"

function Assert-True {
    param(
        [Parameter(Mandatory = $true)]
        [bool]$Condition,

        [Parameter(Mandatory = $true)]
        [string]$Message
    )

    if (-not $Condition) {
        throw $Message
    }
}

function Get-QuotedSetting {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Block,

        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    $pattern = '(?m)^{0}="([^"]*)"$' -f [Regex]::Escape($Key)
    $match = [Regex]::Match($Block, $pattern)
    if (-not $match.Success) {
        throw "Missing quoted export setting: $Key"
    }
    return $match.Groups[1].Value
}

function Get-RawSetting {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Block,

        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    $pattern = '(?m)^{0}=(.+)$' -f [Regex]::Escape($Key)
    $match = [Regex]::Match($Block, $pattern)
    if (-not $match.Success) {
        throw "Missing export setting: $Key"
    }
    return $match.Groups[1].Value.Trim()
}

function Get-RelativePathNormalized {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,

        [Parameter(Mandatory = $true)]
        [string]$FullName
    )

    $prefix = $Root.TrimEnd('\') + '\'
    if (-not $FullName.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Path is outside project root."
    }
    return $FullName.Substring($prefix.Length).Replace('\', '/')
}

function Get-TrackedSourceInventory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Root,

        [Parameter(Mandatory = $true)]
        [string]$Git
    )

    $trackedPaths = @(& $Git -C $Root -c core.quotepath=false ls-files --cached)
    Assert-True -Condition ($LASTEXITCODE -eq 0) -Message "git ls-files failed."
    Assert-True -Condition ($trackedPaths.Count -gt 0) -Message "Git tracked source set is empty."

    $files = [Collections.Generic.List[IO.FileInfo]]::new()
    foreach ($relative in $trackedPaths) {
        if ([string]::IsNullOrWhiteSpace($relative)) {
            continue
        }
        $fullPath = Join-Path $Root $relative.Replace('/', '\')
        Assert-True -Condition (Test-Path -LiteralPath $fullPath -PathType Leaf) -Message "Tracked source is missing: $relative"
        $files.Add((Get-Item -LiteralPath $fullPath))
    }
    return @($files | Sort-Object FullName)
}

function Get-Sha256OfText {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text
    )

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
        return ([BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '')
    } finally {
        $sha.Dispose()
    }
}

try {
    $projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
    $git = (Get-Command git -ErrorAction Stop).Source
    $head = (& $git -C $projectRoot rev-parse --verify 'HEAD^{commit}').Trim()
    Assert-True -Condition ($LASTEXITCODE -eq 0 -and $head -match '^[0-9A-Fa-f]{40,64}$') -Message "Git HEAD commit was not found."

    $status = @(& $git -C $projectRoot status --porcelain=v1 --untracked-files=all)
    Assert-True -Condition ($LASTEXITCODE -eq 0) -Message "git status failed."
    Assert-True -Condition ($status.Count -eq 0) -Message "Git working tree must be clean before iOS handoff. Commit the exact source set first."

    $sourceInventory = Get-TrackedSourceInventory -Root $projectRoot -Git $git
    $forbiddenTracked = @($sourceInventory | Where-Object {
        $relative = Get-RelativePathNormalized -Root $projectRoot -FullName $_.FullName
        $relative -match '^(?:\.godot|\.import|android|builds|outputs|keystore|iOSBuild)/' -or
            $_.Extension.ToLowerInvariant() -in @('.aab', '.apk', '.ipa', '.p12', '.pfx', '.jks', '.keystore', '.mobileprovision')
    })
    Assert-True -Condition ($forbiddenTracked.Count -eq 0) -Message "Tracked build, cache, output, or signing material is present."

    $presetPath = Join-Path $projectRoot "export_presets.cfg"
    $presetText = Get-Content -LiteralPath $presetPath -Raw -Encoding UTF8

    $iosMatch = [Regex]::Match($presetText, '(?ms)^\[preset\.0\].*?(?=^\[preset\.1\])')
    $androidMatch = [Regex]::Match($presetText, '(?ms)^\[preset\.1\].*\z')
    Assert-True -Condition $iosMatch.Success -Message "iOS preset block was not found."
    Assert-True -Condition $androidMatch.Success -Message "Android preset block was not found."
    $ios = $iosMatch.Value
    $android = $androidMatch.Value

    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "name") -eq "iOS") -Message "Preset 0 must be iOS."
    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "platform") -eq "iOS") -Message "Preset 0 platform must be iOS."
    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "application/short_version") -eq "1.0.4") -Message "iOS Marketing Version must be 1.0.4."
    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "application/version") -eq "10") -Message "iOS Build Number must be 10."
    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "application/bundle_identifier") -eq "com.nb0129.mapapa3") -Message "Unexpected iOS bundle identifier."
    $team = Get-QuotedSetting -Block $ios -Key "application/app_store_team_id"
    Assert-True -Condition (-not [string]::IsNullOrWhiteSpace($team)) -Message "iOS Team must be present."
    Assert-True -Condition ((Get-RawSetting -Block $ios -Key "architectures/arm64") -eq "true") -Message "iOS arm64 must remain enabled."
    Assert-True -Condition ((Get-RawSetting -Block $ios -Key "application/targeted_device_family") -eq "2") -Message "Godot targeted device family must remain iPhone and iPad (enum 2 / Xcode 1,2)."
    Assert-True -Condition ((Get-QuotedSetting -Block $ios -Key "application/min_ios_version") -eq "14.0") -Message "Minimum iOS must remain 14.0."
    Assert-True -Condition ((Get-RawSetting -Block $ios -Key "application/export_project_only") -eq "true") -Message "iOS Export Project Only must remain enabled."

    foreach ($line in ($ios -split "`r?`n")) {
        if ($line -match '^capabilities/.+=true$') {
            throw "An iOS capability was enabled unexpectedly."
        }
        if ($line -match '^privacy/(?:tracking_enabled|collected_data/.+/(?:collected|linked_to_user|used_for_tracking))=true$') {
            throw "An iOS privacy collection or tracking flag was enabled unexpectedly."
        }
    }
    Assert-True -Condition ($ios -match '(?m)^capabilities/additional=PackedStringArray\(\)$') -Message "Additional iOS capabilities must remain empty."
    Assert-True -Condition ($ios -match '(?m)^entitlements/increased_memory_limit=false$') -Message "Increased-memory entitlement must remain disabled."
    Assert-True -Condition ($ios -match '(?m)^entitlements/game_center=false$') -Message "Game Center entitlement must remain disabled."
    Assert-True -Condition ($ios -match '(?m)^entitlements/push_notifications="Disabled"$') -Message "Push notification entitlement must remain disabled."
    Assert-True -Condition ($ios -match '(?m)^entitlements/additional=""$') -Message "Additional entitlements must remain empty."

    $iconResource = Get-QuotedSetting -Block $ios -Key "icons/icon_1024x1024"
    Assert-True -Condition ($iconResource -eq "res://icon.appstore1024.png") -Message "Unexpected iOS 1024 icon path."
    $iconPath = Join-Path $projectRoot $iconResource.Substring(6).Replace('/', '\')
    Add-Type -AssemblyName System.Drawing
    $bitmap = [System.Drawing.Bitmap]::new($iconPath)
    try {
        Assert-True -Condition ($bitmap.Width -eq 1024 -and $bitmap.Height -eq 1024) -Message "iOS icon must be 1024x1024."
        $nonOpaque = 0
        for ($y = 0; $y -lt $bitmap.Height; $y++) {
            for ($x = 0; $x -lt $bitmap.Width; $x++) {
                if ($bitmap.GetPixel($x, $y).A -ne 255) {
                    $nonOpaque++
                }
            }
        }
        Assert-True -Condition ($nonOpaque -eq 0) -Message "iOS App Store icon contains alpha."
    } finally {
        $bitmap.Dispose()
    }

    $iosExclude = Get-QuotedSetting -Block $ios -Key "exclude_filter"
    $androidExclude = Get-QuotedSetting -Block $android -Key "exclude_filter"
    Assert-True -Condition ($iosExclude -eq $androidExclude) -Message "iOS and Android release exclude_filter values differ."
    $excludedPaths = @($iosExclude -split ',' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $excludedTests = @($excludedPaths | Where-Object { $_.StartsWith('tests/', [StringComparison]::Ordinal) } | Sort-Object)
    $excludedLegacy = @($excludedPaths | Where-Object { -not $_.StartsWith('tests/', [StringComparison]::Ordinal) } | Sort-Object)
    $testRoot = Join-Path $projectRoot "tests"
    $testFiles = @(Get-ChildItem -LiteralPath $testRoot -Recurse -File | ForEach-Object {
        Get-RelativePathNormalized -Root $projectRoot -FullName $_.FullName
    } | Sort-Object)
    Assert-True -Condition ($testFiles.Count -eq 57) -Message "Expected exactly 57 test files in the source tree."
    Assert-True -Condition ($excludedTests.Count -eq 57) -Message "Expected exactly 57 excluded test files."
    Assert-True -Condition (@(Compare-Object -ReferenceObject $testFiles -DifferenceObject $excludedTests).Count -eq 0) -Message "iOS exclude_filter does not cover the exact test file set."
    Assert-True -Condition ($excludedLegacy.Count -eq 12) -Message "Expected exactly 12 excluded legacy candidate files."
    foreach ($relative in $excludedPaths) {
        Assert-True -Condition (Test-Path -LiteralPath (Join-Path $projectRoot $relative.Replace('/', '\')) -PathType Leaf) -Message "Excluded path is missing: $relative"
    }

    $runtimeExtensions = @('.gd', '.tscn', '.tres', '.godot')
    $runtimeFiles = @($sourceInventory | Where-Object {
        $relative = Get-RelativePathNormalized -Root $projectRoot -FullName $_.FullName
        $runtimeExtensions -contains $_.Extension.ToLowerInvariant() -and
            $relative -notmatch '^tests/'
    })
    $runtimeTexts = @($runtimeFiles | ForEach-Object {
        [PSCustomObject]@{
            Path = Get-RelativePathNormalized -Root $projectRoot -FullName $_.FullName
            Text = Get-Content -LiteralPath $_.FullName -Raw -Encoding UTF8
        }
    })
    $legacyBases = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($legacyPath in $excludedLegacy) {
        [void]$legacyBases.Add(($legacyPath -replace '\.import$', ''))
    }
    foreach ($legacyBase in $legacyBases) {
        foreach ($runtimeSource in $runtimeTexts) {
            if ($runtimeSource.Text.IndexOf($legacyBase, [StringComparison]::Ordinal) -ge 0) {
                throw "Runtime source references excluded legacy candidate $legacyBase from $($runtimeSource.Path)."
            }
        }
    }

    $literalReferences = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($runtimeSource in $runtimeTexts) {
        foreach ($match in [Regex]::Matches($runtimeSource.Text, 'res://[^"''\s\)\],]+')) {
            [void]$literalReferences.Add($match.Value)
        }
    }
    foreach ($reference in $literalReferences) {
        $relativeReference = $reference.Substring(6).Replace('/', '\')
        if ($relativeReference -match '%0?\d*d') {
            $wildcardRelative = [Regex]::Replace($relativeReference, '%0?\d*d', '*')
            $dynamicMatches = @(Get-ChildItem -Path (Join-Path $projectRoot $wildcardRelative) -File -ErrorAction SilentlyContinue)
            Assert-True -Condition ($dynamicMatches.Count -gt 0) -Message "Dynamic runtime resource pattern has no files: $reference"
        } else {
            Assert-True -Condition (Test-Path -LiteralPath (Join-Path $projectRoot $relativeReference)) -Message "Runtime resource is missing: $reference"
        }
    }

    $nativeExtensions = @('.gdextension', '.a', '.dylib', '.plugin')
    $nativeFiles = @($sourceInventory | Where-Object { $nativeExtensions -contains $_.Extension.ToLowerInvariant() })
    $nativeBundles = @($sourceInventory | Where-Object {
        $relative = Get-RelativePathNormalized -Root $projectRoot -FullName $_.FullName
        $relative -match '(?i)(^|/)[^/]+\.(?:framework|xcframework)(?:/|$)'
    })
    Assert-True -Condition ($nativeFiles.Count -eq 0 -and $nativeBundles.Count -eq 0) -Message "Native iOS plugin or framework material is present."

    $canonicalLines = [Collections.Generic.List[string]]::new()
    $logicalBytes = [int64]0
    foreach ($file in $sourceInventory) {
        $relative = Get-RelativePathNormalized -Root $projectRoot -FullName $file.FullName
        $sha256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        $logicalBytes += [int64]$file.Length
        $canonicalLines.Add(('{0}|{1}|{2}' -f $relative, $file.Length, $sha256))
    }
    $canonicalText = ($canonicalLines -join "`n") + "`n"
    $sourceSetSha256 = Get-Sha256OfText -Text $canonicalText

    Assert-True -Condition ((Get-QuotedSetting -Block $android -Key "version/name") -eq "1.0.2") -Message "Android versionName changed unexpectedly."
    Assert-True -Condition ((Get-RawSetting -Block $android -Key "version/code") -eq "19") -Message "Android versionCode changed unexpectedly."
    Assert-True -Condition ((Get-QuotedSetting -Block $android -Key "package/unique_name") -eq "com.sanmapapa") -Message "Android package changed unexpectedly."
    $projectText = Get-Content -LiteralPath (Join-Path $projectRoot "project.godot") -Raw -Encoding UTF8
    Assert-True -Condition ($projectText -match '(?m)^config/version="1\.0\.2"$') -Message "Project version must be 1.0.2."

    $purposeKeys = @(
        "privacy/camera_usage_description",
        "privacy/microphone_usage_description",
        "privacy/photolibrary_usage_description"
    )
    $blankPurposeKeys = @($purposeKeys | Where-Object { [string]::IsNullOrEmpty((Get-QuotedSetting -Block $ios -Key $_)) })
    $excludeSha256 = Get-Sha256OfText -Text $iosExclude

    Write-Output "iOS settings PASS|marketing_version=1.0.4|build=10|bundle=com.nb0129.mapapa3|team_present=1|arm64=1|device_family=1,2|min_ios=14.0"
    Write-Output "Release exclude PASS|exact_android_match=1|tests=57|legacy=12|total=69|sha256=$excludeSha256"
    Write-Output "Runtime closure PASS|source_files=$($runtimeFiles.Count)|literal_refs=$($literalReferences.Count)|excluded_legacy_refs=0|native_ios_plugin_framework=0"
    Write-Output "Icon PASS|width=1024|height=1024|alpha_nonopaque=0"
    Write-Output "Git handoff PASS|head_present=1|working_tree_clean=1|tracked_files=$($sourceInventory.Count)|logical_bytes=$logicalBytes|source_set_sha256=$sourceSetSha256|head_alone_sufficient=1|local_manifest_required=0"
    Write-Output "Version partition PASS|project=1.0.2|ios_marketing=1.0.4|ios_build=10|android_name=1.0.2|android_code=19|android_package=com.sanmapapa"
    if ($blankPurposeKeys.Count -gt 0) {
        Write-Output "PASS_WITH_MAC_ACTION_REQUIRED|blank_purpose_strings=$($blankPurposeKeys.Count)|action=delete_unused_Camera_Microphone_Photo_keys_before_Xcode_Archive"
    } else {
        Write-Output "PASS|mac_action_required=0"
    }
} catch {
    Write-Output ("FAIL|" + $_.Exception.Message)
    exit 1
}
