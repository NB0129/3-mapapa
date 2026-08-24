[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ArtifactPath,

    [string]$ExpectedPackage = "com.sanmapapa",

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 2147483647)]
    [int]$ExpectedVersionCode,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ExpectedVersionName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ExpectedSignerSha256
)

$ErrorActionPreference = "Stop"

function Assert-ManifestMatch {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Manifest,

        [Parameter(Mandatory = $true)]
        [string]$Pattern,

        [Parameter(Mandatory = $true)]
        [string]$FailureMessage
    )

    if ($Manifest -notmatch $Pattern) {
        throw $FailureMessage
    }
}

function Assert-ManifestMissing {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Manifest,

        [Parameter(Mandatory = $true)]
        [string]$Pattern,

        [Parameter(Mandatory = $true)]
        [string]$FailureMessage
    )

    if ($Manifest -match $Pattern) {
        throw $FailureMessage
    }
}

function Normalize-CertificateDigest {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Digest
    )

    return [Regex]::Replace($Digest, "[^0-9A-Fa-f]", "").ToUpperInvariant()
}

$resolvedArtifact = (Resolve-Path -LiteralPath $ArtifactPath).Path
$extension = [IO.Path]::GetExtension($resolvedArtifact).ToLowerInvariant()
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$presetPath = Join-Path $projectRoot "export_presets.cfg"
$preset = Get-Content -LiteralPath $presetPath -Raw -Encoding UTF8

if ($preset -notmatch '(?m)^package/show_as_launcher_app=false$') {
    throw "Android export preset must keep package/show_as_launcher_app=false."
}
if ($preset -notmatch '(?m)^package/signed=false$') {
    throw "Android source preset must remain unsigned; signing is an external locator-controlled step."
}
foreach ($emptySigningField in @("keystore/release", "keystore/release_user", "keystore/release_password")) {
    $fieldPattern = '(?m)^{0}=""$' -f [Regex]::Escape($emptySigningField)
    if ($preset -notmatch $fieldPattern) {
        throw "Android source preset must not contain release signing material: $emptySigningField"
    }
}

$presetPackageMatch = [Regex]::Match($preset, '(?m)^package/unique_name="([^"]+)"$')
$presetVersionMatch = [Regex]::Match($preset, '(?m)^version/code=(\d+)$')
$presetVersionNameMatch = [Regex]::Match($preset, '(?m)^version/name="([^"]+)"$')
$presetMinSdkMatch = [Regex]::Match($preset, '(?m)^gradle_build/min_sdk="(\d+)"$')
$presetTargetSdkMatch = [Regex]::Match($preset, '(?m)^gradle_build/target_sdk="(\d+)"$')
if (-not $presetPackageMatch.Success -or -not $presetVersionMatch.Success -or -not $presetVersionNameMatch.Success -or
        -not $presetMinSdkMatch.Success -or -not $presetTargetSdkMatch.Success) {
    throw "Android package, versionCode, versionName, minSdk, or targetSdk is missing from export_presets.cfg."
}

$presetPackage = $presetPackageMatch.Groups[1].Value
$presetVersionCode = [int]$presetVersionMatch.Groups[1].Value
$presetVersionName = $presetVersionNameMatch.Groups[1].Value
$presetMinSdk = [int]$presetMinSdkMatch.Groups[1].Value
$presetTargetSdk = [int]$presetTargetSdkMatch.Groups[1].Value
if ($ExpectedPackage -ne $presetPackage) {
    throw "Expected package does not match export_presets.cfg."
}
if ($ExpectedVersionCode -ne $presetVersionCode) {
    throw "Expected versionCode does not match export_presets.cfg."
}
if ($ExpectedVersionName -ne $presetVersionName) {
    throw "Expected versionName does not match export_presets.cfg."
}

$normalizedExpectedSigner = Normalize-CertificateDigest $ExpectedSignerSha256
if ($normalizedExpectedSigner.Length -ne 64) {
    throw "ExpectedSignerSha256 must be a 32-byte SHA-256 certificate digest."
}

$manifest = ""
$allManifestText = ""
$actualSignerSha256 = ""
switch ($extension) {
    ".aab" {
        $gradleCache = Join-Path $env:USERPROFILE ".gradle\caches\modules-2\files-2.1"
        if (-not (Test-Path -LiteralPath $gradleCache)) {
            throw "Gradle dependency cache was not found: $gradleCache"
        }

        $bundletoolJar = Get-ChildItem -LiteralPath $gradleCache -Recurse -File -Filter "bundletool-*.jar" |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1
        if ($null -eq $bundletoolJar) {
            throw "bundletool was not found in the Gradle dependency cache."
        }

        $javaCommand = $null
        if (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
            $javaCandidate = Join-Path $env:JAVA_HOME "bin\java.exe"
            if (Test-Path -LiteralPath $javaCandidate) {
                $javaCommand = $javaCandidate
            }
        }
        if ($null -eq $javaCommand) {
            $javaCommand = (Get-Command java.exe -ErrorAction Stop).Source
        }

        # Gradle stores bundletool and its dependencies in separate hashed directories.
        # Put the selected bundletool first and exclude other bundletool versions.
        $dependencyJars = Get-ChildItem -LiteralPath $gradleCache -Recurse -File -Filter "*.jar" |
            Where-Object { $_.FullName -ne $bundletoolJar.FullName -and $_.Name -notlike "bundletool-*.jar" }
        $classPath = (@($bundletoolJar.FullName) + @($dependencyJars.FullName)) -join [IO.Path]::PathSeparator
        $bundleArgument = "--bundle=$resolvedArtifact"

        & $javaCommand -cp $classPath com.android.tools.build.bundletool.BundleToolMain validate $bundleArgument | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "bundletool validate failed with exit code $LASTEXITCODE."
        }

        $manifest = (& $javaCommand -cp $classPath com.android.tools.build.bundletool.BundleToolMain dump manifest $bundleArgument --module=base | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "bundletool manifest dump failed with exit code $LASTEXITCODE."
        }
        $allManifestText = $manifest

        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($resolvedArtifact)
        try {
            $moduleNames = @($archive.Entries |
                Where-Object { $_.FullName -match '^([^/]+)/manifest/AndroidManifest\.xml$' } |
                ForEach-Object { [Regex]::Match($_.FullName, '^([^/]+)/').Groups[1].Value } |
                Sort-Object -Unique)
        } finally {
            $archive.Dispose()
        }
        foreach ($moduleName in $moduleNames) {
            if ($moduleName -eq "base") {
                continue
            }
            $moduleManifest = (& $javaCommand -cp $classPath com.android.tools.build.bundletool.BundleToolMain dump manifest $bundleArgument "--module=$moduleName" | Out-String)
            if ($LASTEXITCODE -ne 0) {
                throw "bundletool manifest dump failed for module $moduleName."
            }
            $allManifestText += "`n" + $moduleManifest
        }

        $javaBin = Split-Path -Parent $javaCommand
        $jarSigner = Join-Path $javaBin "jarsigner.exe"
        $keyTool = Join-Path $javaBin "keytool.exe"
        if (-not (Test-Path -LiteralPath $jarSigner) -or -not (Test-Path -LiteralPath $keyTool)) {
            throw "jarsigner or keytool was not found next to java.exe."
        }

        & $jarSigner -verify $resolvedArtifact *> $null
        if ($LASTEXITCODE -ne 0) {
            throw "AAB signature verification failed with exit code $LASTEXITCODE."
        }
        $certificateOutput = (& $keyTool -printcert -jarfile $resolvedArtifact 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "AAB signer certificate could not be read."
        }
        $certificateMatch = [Regex]::Match($certificateOutput, '(?im)^\s*SHA256:\s*([0-9A-Fa-f:]+)\s*$')
        if (-not $certificateMatch.Success) {
            throw "AAB signer SHA-256 digest could not be read."
        }
        $actualSignerSha256 = Normalize-CertificateDigest $certificateMatch.Groups[1].Value
    }
    ".apk" {
        $androidSdk = $env:ANDROID_HOME
        if ([string]::IsNullOrWhiteSpace($androidSdk)) {
            $androidSdk = $env:ANDROID_SDK_ROOT
        }
        if ([string]::IsNullOrWhiteSpace($androidSdk)) {
            throw "ANDROID_HOME or ANDROID_SDK_ROOT must point to the Android SDK."
        }

        $apkAnalyzer = Join-Path $androidSdk "cmdline-tools\latest\bin\apkanalyzer.bat"
        if (-not (Test-Path -LiteralPath $apkAnalyzer)) {
            throw "apkanalyzer was not found: $apkAnalyzer"
        }

        $manifest = (& $apkAnalyzer manifest print $resolvedArtifact | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "apkanalyzer manifest print failed with exit code $LASTEXITCODE."
        }
        $allManifestText = $manifest

        $apkSigner = Get-ChildItem -LiteralPath (Join-Path $androidSdk "build-tools") -Recurse -File -Filter "apksigner.bat" |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1
        if ($null -eq $apkSigner) {
            throw "apksigner was not found in the Android SDK build-tools."
        }
        $signatureOutput = (& $apkSigner.FullName verify --print-certs $resolvedArtifact 2>&1 | Out-String)
        if ($LASTEXITCODE -ne 0) {
            throw "APK signature verification failed with exit code $LASTEXITCODE."
        }
        $certificateMatch = [Regex]::Match($signatureOutput, '(?im)certificate SHA-256 digest:\s*([0-9A-Fa-f:]+)')
        if (-not $certificateMatch.Success) {
            throw "APK signer SHA-256 digest could not be read."
        }
        $actualSignerSha256 = Normalize-CertificateDigest $certificateMatch.Groups[1].Value
    }
    default {
        throw "Only .aab and .apk artifacts are supported."
    }
}

if ($actualSignerSha256 -ne $normalizedExpectedSigner) {
    throw "Artifact signer does not match the expected Google Play upload certificate."
}

$escapedPackage = [Regex]::Escape($ExpectedPackage)
$packagePattern = 'package="{0}"' -f $escapedPackage
$versionPattern = 'android:versionCode="{0}"' -f $ExpectedVersionCode
$versionNamePattern = 'android:versionName="{0}"' -f [Regex]::Escape($ExpectedVersionName)
$minSdkPattern = 'android:minSdkVersion="{0}"' -f $presetMinSdk
$targetSdkPattern = 'android:targetSdkVersion="{0}"' -f $presetTargetSdk
Assert-ManifestMatch -Manifest $manifest -Pattern $packagePattern -FailureMessage "Unexpected Android package name."
Assert-ManifestMatch -Manifest $manifest -Pattern $versionPattern -FailureMessage "Unexpected Android versionCode."
Assert-ManifestMatch -Manifest $manifest -Pattern $versionNamePattern -FailureMessage "Unexpected Android versionName."
Assert-ManifestMatch -Manifest $manifest -Pattern $minSdkPattern -FailureMessage "Unexpected Android minSdkVersion."
Assert-ManifestMatch -Manifest $manifest -Pattern $targetSdkPattern -FailureMessage "Unexpected Android targetSdkVersion."
Assert-ManifestMatch -Manifest $manifest -Pattern 'android:allowBackup="false"' -FailureMessage "Android backups must remain disabled."

Assert-ManifestMissing -Manifest $allManifestText -Pattern "android\.intent\.category\.HOME" -FailureMessage "Dangerous HOME category is present."
Assert-ManifestMissing -Manifest $allManifestText -Pattern "(?:LOCKED_)?BOOT_COMPLETED" -FailureMessage "Unexpected boot-completed trigger is present."
Assert-ManifestMissing -Manifest $allManifestText -Pattern "android\.permission\.RECEIVE_BOOT_COMPLETED" -FailureMessage "Unexpected boot permission is present."
Assert-ManifestMissing -Manifest $allManifestText -Pattern "<uses-permission" -FailureMessage "Unexpected Android permission is present; this app is expected to declare none."
Assert-ManifestMissing -Manifest $allManifestText -Pattern "android\.permission\.(?:REBOOT|BIND_DEVICE_ADMIN|SYSTEM_ALERT_WINDOW|WRITE_SETTINGS|REQUEST_INSTALL_PACKAGES)" -FailureMessage "Unexpected privileged Android permission is present."
Assert-ManifestMissing -Manifest $allManifestText -Pattern 'android:debuggable="true"' -FailureMessage "Debuggable Android artifact must not be released."
Assert-ManifestMissing -Manifest $allManifestText -Pattern 'android:directBootAware="true"' -FailureMessage "Direct Boot components must not be enabled."

try {
    [xml]$manifestXml = $manifest
} catch {
    throw "Android manifest is not valid XML."
}
$launcherComponents = @($manifestXml.SelectNodes("//*[local-name()='activity' or local-name()='activity-alias']") |
    Where-Object {
        $_.OuterXml -match "android\.intent\.action\.MAIN" -and
        $_.OuterXml -match "android\.intent\.category\.LAUNCHER"
    })
if ($launcherComponents.Count -ne 1) {
    throw "Exactly one Android component must own both MAIN and LAUNCHER."
}
$androidNamespace = "http://schemas.android.com/apk/res/android"
if ($launcherComponents[0].GetAttribute("exported", $androidNamespace) -ne "true") {
    throw "The MAIN/LAUNCHER component must be exported."
}

Write-Output "Android release safety verification passed."
Write-Output "Artifact: $resolvedArtifact"
Write-Output "Package: $ExpectedPackage"
Write-Output "Version code: $ExpectedVersionCode"
Write-Output "Version name: $ExpectedVersionName"
Write-Output "Signer SHA-256: $actualSignerSha256"
