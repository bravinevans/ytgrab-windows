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

## Runtime requirements

YtGrab currently expects all three tools:

- `yt-dlp` — media extraction and download.
- `ffmpeg` — audio conversion and media merging.
- `ffprobe` — media inspection used by the download toolchain.

The resolver checks a `tools/` directory beside the running application first, then searches the system `PATH`.

On Windows, the bundled layout is:

```text
YtGrab/
  ytgrab.exe
  tools/
    yt-dlp.exe
    ffmpeg.exe
    ffprobe.exe
```

On Linux, use the same layout with executable files named `yt-dlp`, `ffmpeg`, and `ffprobe` (without the `.exe` suffix).

**The current Windows CI build compiles the Flutter application but does not yet bundle these runtime tools.** A Windows build artifact is a development/test build until the runtime tools and their redistribution notices are packaged with it.

### Third-party licensing

Check the licenses and redistribution terms for the exact binaries shipped with each release. yt-dlp's license depends on the release format: its official PyInstaller executables include GPLv3+-licensed components, while other distribution formats have different contents. FFmpeg is generally LGPL 2.1+ but can become GPL-licensed when optional GPL components are enabled. See the upstream [yt-dlp licensing notes](https://github.com/yt-dlp/yt-dlp#licensing), [yt-dlp third-party licenses](https://github.com/yt-dlp/yt-dlp/blob/master/THIRD_PARTY_LICENSES.txt), and [FFmpeg legal considerations](https://www.ffmpeg.org/legal.html).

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

The Windows CI workflow runs analysis, the test suite, and a native Windows release build on pushes and pull requests to `main`. Successful builds are uploaded as workflow artifacts for 14 days.
