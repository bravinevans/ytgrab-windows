$ErrorActionPreference = 'Stop'

$releaseDirectory = [System.IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot '..\build\windows\x64\runner\Release')
)

if (-not (Test-Path -LiteralPath (Join-Path $releaseDirectory 'ytgrab.exe'))) {
    throw "Windows release executable was not found in '$releaseDirectory'."
}

$toolsDirectory = Join-Path $releaseDirectory 'tools'
$licensesDirectory = Join-Path $releaseDirectory 'licenses'
$tempDirectory = Join-Path $env:RUNNER_TEMP 'ytgrab-runtime-bundle'
$ffmpegExtractDirectory = Join-Path $tempDirectory 'ffmpeg'

New-Item -ItemType Directory -Path $toolsDirectory -Force | Out-Null
New-Item -ItemType Directory -Path $licensesDirectory -Force | Out-Null

if (Test-Path -LiteralPath $tempDirectory) {
    Remove-Item -LiteralPath $tempDirectory -Recurse -Force
}

New-Item -ItemType Directory -Path $ffmpegExtractDirectory -Force | Out-Null

function Get-VerifiedDownload {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [Parameter(Mandatory = $true)][string]$Destination,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256
    )

    Write-Host "Downloading $Uri"
    Invoke-WebRequest -Uri $Uri -OutFile $Destination

    $actualSha256 = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualSha256 -ne $ExpectedSha256.ToLowerInvariant()) {
        throw "SHA-256 verification failed for '$Destination'. Expected $ExpectedSha256, got $actualSha256."
    }
}

function Get-PinnedTextFile {
    param(
        [Parameter(Mandatory = $true)][string]$Uri,
        [Parameter(Mandatory = $true)][string]$Destination
    )

    Invoke-WebRequest -Uri $Uri -OutFile $Destination
    if (-not (Test-Path -LiteralPath $Destination) -or (Get-Item -LiteralPath $Destination).Length -eq 0) {
        throw "Expected a non-empty license/source notice at '$Uri'."
    }
}

try {
    # Official yt-dlp Windows x64 release. Its own license and bundled
    # third-party license texts are copied into the portable package.
    $ytDlpVersion = '2026.12.12'
    $ytDlpUri = "https://github.com/yt-dlp/yt-dlp/releases/download/$ytDlpVersion/yt-dlp.exe"
    $ytDlpSha256 = '4ecf269cf8d492df9a1e5c8b52658a2b531bb18cb7739045229707fa3d8c76b6'
    $ytDlpPath = Join-Path $toolsDirectory 'yt-dlp.exe'

    Get-VerifiedDownload -Uri $ytDlpUri -Destination $ytDlpPath -ExpectedSha256 $ytDlpSha256

    # BtbN's pinned Windows x64 LGPL shared FFmpeg 9.1 build.
    # The build recipe uses --enable-version3 and omits GPL-only libraries.
    $ffmpegArchiveName = 'ffmpeg-n9.1-55-g7b14643730-win64-lgpl-shared-9.1.zip'
    $ffmpegReleaseTag = 'autobuild-2026-12-18-12-47'
    $ffmpegUri = "https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/$ffmpegReleaseTag/$ffmpegArchiveName"
    $ffmpegSha256 = 'df8dc661e5fcfe83ded255c2bd48114db3491e12c10553f54761ea18eebcbc6f'
    $ffmpegArchivePath = Join-Path $tempDirectory $ffmpegArchiveName

    Get-VerifiedDownload -Uri $ffmpegUri -Destination $ffmpegArchivePath -ExpectedSha256 $ffmpegSha256
    Expand-Archive -LiteralPath $ffmpegArchivePath -DestinationPath $ffmpegExtractDirectory -Force

    $ffmpegExecutable = Get-ChildItem -LiteralPath $ffmpegExtractDirectory -Filter 'ffmpeg.exe' -File -Recurse |
        Select-Object -First 1
    if ($null -eq $ffmpegExecutable) {
        throw 'The pinned FFmpeg archive did not contain ffmpeg.exe.'
    }

    $ffmpegBinDirectory = $ffmpegExecutable.Directory.FullName
    $ffprobePath = Join-Path $ffmpegBinDirectory 'ffprobe.exe'
    if (-not (Test-Path -LiteralPath $ffprobePath)) {
        throw 'The pinned FFmpeg archive did not contain ffprobe.exe beside ffmpeg.exe.'
    }

    $ffmpegDlls = @(Get-ChildItem -LiteralPath $ffmpegBinDirectory -Filter '*.dll' -File)
    if ($ffmpegDlls.Count -eq 0) {
        throw 'The selected LGPL shared FFmpeg build contained no DLLs.'
    }

    Copy-Item -LiteralPath $ffmpegExecutable.FullName -Destination $toolsDirectory -Force
    Copy-Item -LiteralPath $ffprobePath -Destination $toolsDirectory -Force
    foreach ($dll in $ffmpegDlls) {
        Copy-Item -LiteralPath $dll.FullName -Destination $toolsDirectory -Force
    }

    # The BtbN archive carries the exact LGPL license file used by its
    # build recipe. Preserve it and include the license/build-script notices.
    $ffmpegRootDirectory = $ffmpegExecutable.Directory.Parent.FullName
    $ffmpegPackageLicense = Join-Path $ffmpegRootDirectory 'LICENSE.txt'
    if (-not (Test-Path -LiteralPath $ffmpegPackageLicense)) {
        throw 'The FFmpeg package did not contain its LICENSE.txt file.'
    }

    Copy-Item -LiteralPath $ffmpegPackageLicense -Destination (Join-Path $licensesDirectory 'FFmpeg-LGPLv3.txt') -Force

    $ytDlpLicenseBase = "https://raw.githubusercontent.com/yt-dlp/yt-dlp/$ytDlpVersion"
    Get-PinnedTextFile -Uri "$ytDlpLicenseBase/LICENSE" -Destination (Join-Path $licensesDirectory 'yt-dlp-LICENSE.txt')
    Get-PinnedTextFile -Uri "$ytDlpLicenseBase/THIRD_PARTY_LICENSES.txt" -Destination (Join-Path $licensesDirectory 'yt-dlp-THIRD_PARTY_LICENSES.txt')

    $ffmpegSourceBase = 'https://raw.githubusercontent.com/FFmpeg/FFmpeg/n9.1'
    Get-PinnedTextFile -Uri "$ffmpegSourceBase/COPYING.GPLv3" -Destination (Join-Path $licensesDirectory 'FFmpeg-GPLv3.txt')

    $ffmpegBuildCommit = '0b392d468c422feddf541738819e53fcc5a857c4'
    Get-PinnedTextFile -Uri "https://raw.githubusercontent.com/FFmpeg-Builds/FFmpeg-Builds/$ffmpegBuildCommit/LICENSE" -Destination (Join-Path $licensesDirectory 'FFmpeg-Builds-MIT.txt')

    $ytDlpVersionOutput = (& $ytDlpPath --version 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $ytDlpVersionOutput -ne $ytDlpVersion) {
        throw "Bundled yt-dlp self-test failed. Expected $ytDlpVersion, got '$ytDlpVersionOutput'."
    }

    $ffmpegVersionOutput = (& (Join-Path $toolsDirectory 'ffmpeg.exe') -version 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw 'Bundled ffmpeg.exe failed its version self-test.'
    }

    $ffprobeVersionOutput = (& (Join-Path $toolsDirectory 'ffprobe.exe') -version 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw 'Bundled ffprobe.exe failed its version self-test.'
    }

    $ffmpegBuildConfig = (& (Join-Path $toolsDirectory 'ffmpeg.exe') -hide_banner -buildconf 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0 -or $ffmpegBuildConfig -notmatch '--enable-version3') {
        throw 'The FFmpeg build did not report the expected LGPLv3 build configuration.'
    }

    $ffmpegEncoders = (& (Join-Path $toolsDirectory 'ffmpeg.exe') -hide_banner -encoders 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0 -or $ffmpegEncoders -notmatch '\blibmp3lame\b') {
        throw 'The bundled FFmpeg build does not expose the libmp3lame encoder required for MP3 conversion.'
    }

    Set-Content -LiteralPath (Join-Path $licensesDirectory 'FFmpeg-buildconf.txt') -Value $ffmpegBuildConfig -Encoding utf8

    $notices = @"
YtGrab - bundled third-party runtime components
================================================

yt-dlp
------
Version: $ytDlpVersion
Official Windows x64 executable: $ytDlpUri
SHA-256: $ytDlpSha256
yt-dlp itself is released under the Unlicense. The standalone executable
also includes third-party components with their own licenses. Their license
texts are included in licenses/yt-dlp-THIRD_PARTY_LICENSES.txt. The yt-dlp
license is in licenses/yt-dlp-LICENSE.txt.

FFmpeg
------
Version: n9.1-55-g7b14643730
Build: BtbN FFmpeg-Builds, win64-lgpl-shared-9.1
Release archive: $ffmpegUri
SHA-256: $ffmpegSha256
This is the LGPL shared variant, not the GPL variant. The pinned build recipe
uses --enable-version3 and sets COPYING.LGPLv3 as its package license.
The FFmpeg LGPL license is included in licenses/FFmpeg-LGPLv3.txt.
The corresponding GPLv3 license text is included in licenses/FFmpeg-GPLv3.txt.
The BtbN build scripts' MIT license is in licenses/FFmpeg-Builds-MIT.txt.
The exact FFmpeg build configuration is in licenses/FFmpeg-buildconf.txt.

Corresponding source and build recipes
--------------------------------------
FFmpeg source commit:
https://github.com/FFmpeg/FFmpeg/tree/7b146437302f8fa39c94e26a088cc1b9ca0483fc

FFmpeg build scripts and dependency recipes:
https://github.com/FFmpeg-Builds/FFmpeg-Builds/tree/$ffmpegBuildCommit

yt-dlp source:
https://github.com/yt-dlp/yt-dlp/tree/$ytDlpVersion

Each bundled component remains subject to its own license. The accompanying
license files and source links are provided for those components; consult
them before redistributing or modifying this package.
"@

    Set-Content -LiteralPath (Join-Path $releaseDirectory 'THIRD_PARTY_NOTICES.txt') -Value $notices -Encoding utf8

    Write-Host "Bundled yt-dlp $ytDlpVersion"
    Write-Host "Bundled FFmpeg n9.1-55-g7b14643730 (LGPL shared)"
    Write-Host "Copied $($ffmpegDlls.Count) FFmpeg DLL dependencies"
    Write-Host "Runtime smoke tests passed."
}
finally {
    if (Test-Path -LiteralPath $tempDirectory) {
        Remove-Item -LiteralPath $tempDirectory -Recurse -Force -ErrorAction SilentlyContinue
    }
}
