# YtGrab

YtGrab is a Flutter desktop interface for downloading media through [yt-dlp](https://github.com/yt-dlp/yt-dlp), with FFmpeg handling audio conversion and video merging.

## Current functionality

- Queue multiple links; downloads currently run sequentially.
- Recognizes links for YouTube, Instagram, TikTok, X/Twitter, Facebook, Reddit, SoundCloud, Bandcamp, Twitch, Vimeo, and generic HTTP(S) URLs.
- Audio output: MP3, M4A, and FLAC.
- Video output: MP4 (up to 1080p preference) and MKV.
- Playlist handling with a configurable item limit. The default is 30; zero means unlimited.
- Progress percentage, transfer speed, and ETA when yt-dlp reports them.
- Download archive to avoid downloading the same items again.
- Saves to the user's Music folder when it exists; otherwise saves to the home directory.

URL recognition does not guarantee that every item on a platform is downloadable. Actual availability depends on yt-dlp's extractors, the source website, and any access restrictions.

## Runtime tools

YtGrab requires three tools:

- `yt-dlp` — media extraction and download.
- `ffmpeg` — audio conversion and media merging.
- `ffprobe` — media inspection used by the download toolchain.

The resolver checks a `tools/` directory beside the running application first, then searches the system `PATH`.

### Windows portable build

The Windows CI workflow downloads and checksum-verifies these pinned runtime builds, then places them beside the app:

- yt-dlp 2026.12.12 — official Windows x64 executable.
- FFmpeg 9.1, BtbN `win64-lgpl-shared` build from December 18, 2026. The bundle contains `ffmpeg.exe`, `ffprobe.exe`, and the required FFmpeg DLLs.

The resulting portable folder has this layout:

```text
YtGrab/
  ytgrab.exe
  tools/
    yt-dlp.exe
    ffmpeg.exe
    ffprobe.exe
    *.dll
  licenses/
    yt-dlp-LICENSE.txt
    yt-dlp-THIRD_PARTY_LICENSES.txt
    FFmpeg-LGPLv3.txt
    FFmpeg-GPLv3.txt
    FFmpeg-Builds-MIT.txt
    FFmpeg-buildconf.txt
  THIRD_PARTY_NOTICES.txt
```

Download the `ytgrab-windows-x64-release` artifact from the latest successful [Windows CI run](https://github.com/bravinevans/ytgrab-windows/actions/workflows/windows-ci.yml). Extract the artifact and launch `ytgrab.exe`. This is a portable folder, not an installer; it does not create Start Menu shortcuts or an uninstaller.

The bundled FFmpeg build targets Windows 10 22H2 or later and requires the Windows Universal C Runtime. The official yt-dlp Windows executable also requires Windows 10 or later.

### Linux

On Linux, place executable files named `yt-dlp`, `ffmpeg`, and `ffprobe` in a `tools/` directory beside the app, or make them available on `PATH`.

## Third-party licensing and sources

The bundled yt-dlp executable is from the official yt-dlp release. yt-dlp itself is released under the Unlicense; the executable also contains third-party components with their own licenses. Their license texts are included in the package.

The bundled FFmpeg is the `lgpl-shared` variant, not the GPL variant. Its build recipe enables LGPL version 3 and excludes GPL-only dependencies. The package includes the FFmpeg LGPLv3 license, the build-script MIT license, the exact FFmpeg build configuration, and source links for the corresponding FFmpeg and build-recipe revisions. Review `THIRD_PARTY_NOTICES.txt` and the files in `licenses/` before redistributing the bundle.

Upstream references:

- [yt-dlp releases and licensing](https://github.com/yt-dlp/yt-dlp/releases)
- [yt-dlp third-party license notices](https://github.com/yt-dlp/yt-dlp/blob/master/THIRD_PARTY_LICENSES.txt)
- [FFmpeg legal considerations](https://www.ffmpeg.org/legal.html)
- [BtbN FFmpeg build variants and source scripts](https://github.com/FFmpeg-Builds/FFmpeg-Builds)

## Development

Requirements:

- Flutter stable with Windows desktop support enabled for Windows builds.
- The runtime tools above, either beside the executable or available on `PATH`, for real download tests.

Get dependencies:

```bash
flutter pub get
```

Run on Linux:

```bash
flutter run -d linux
```

Run on Windows (from a Windows development environment):

```powershell
flutter config --enable-windows-desktop
flutter run -d windows
```

Run checks:

```bash
flutter analyze
flutter test
```

Build a Windows release:

```powershell
flutter build windows --release
```

The Windows CI workflow runs analysis, tests, the native Windows release build, and the runtime bundler/smoke tests on pushes and pull requests to `main`. Successful portable builds are uploaded as workflow artifacts for 14 days.
