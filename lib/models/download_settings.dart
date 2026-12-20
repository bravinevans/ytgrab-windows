enum DownloadFormat {
  mp3,
  m4a,
  flac,
  mp4,
  mkv,
}

enum DownloadMode {
  automatic,
  single,
  playlist,
  autoMix,
}

enum BrowserSource {
  brave,
  firefox,
  chromium,
  chrome,
  vivaldi,
  edge,
}

class DownloadSettings {
  final String outputDirectory;
  final String archivePath;
  final String tempDirectory;

  final DownloadFormat format;
  final DownloadMode mode;

  final int maxItems;

  final bool embedMetadata;
  final bool embedThumbnail;
  final bool useArchive;
  final bool usePacing;

  final BrowserSource? cookiesFromBrowser;

  const DownloadSettings({
    required this.outputDirectory,
    required this.archivePath,
    required this.tempDirectory,
    this.format = DownloadFormat.mp3,
    this.mode = DownloadMode.automatic,
    this.maxItems = 30,
    this.embedMetadata = true,
    this.embedThumbnail = false,
    this.useArchive = true,
    this.usePacing = true,
    this.cookiesFromBrowser,
  });
}
