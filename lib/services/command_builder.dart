import '../models/download_settings.dart';
import 'url_classifier.dart';

class DownloadCommand {
  final List<String> arguments;
  final String targetUrl;

  const DownloadCommand({
    required this.arguments,
    required this.targetUrl,
  });
}

class DownloadCommandBuilder {
  static DownloadCommand build(
    ClassifiedUrl classified,
    DownloadSettings settings, {
    String? ffmpegLocation,
  }) {
    if (settings.outputDirectory.trim().isEmpty) {
      throw ArgumentError('Output directory cannot be empty.');
    }

    if (settings.tempDirectory.trim().isEmpty) {
      throw ArgumentError('Temporary directory cannot be empty.');
    }

    if (settings.useArchive && settings.archivePath.trim().isEmpty) {
      throw ArgumentError('Archive path cannot be empty when archive is enabled.');
    }

    if (settings.maxItems < 0) {
      throw ArgumentError.value(
        settings.maxItems,
        'maxItems',
        'Cannot be negative.',
      );
    }

    // Do not use --ignore-errors here. It can make yt-dlp exit
    // successfully even when FFmpeg post-processing fails, causing the UI
    // to mark an incomplete MP3/MP4 conversion as completed.
    final arguments = <String>[
      '--newline',
      '--progress',
    ];

    final mode = _resolveMode(classified, settings.mode);
    final isBatch = mode == DownloadMode.playlist ||
        mode == DownloadMode.autoMix;

    if (mode == DownloadMode.single) {
      arguments.add('--no-playlist');
    } else if (isBatch) {
      arguments.add('--yes-playlist');

      if (settings.maxItems > 0) {
        arguments.addAll([
          '--playlist-end',
          settings.maxItems.toString(),
        ]);
      }
    }

    if (mode == DownloadMode.autoMix &&
        classified.platform == 'youtube' &&
        classified.playlistId != null) {
      // The classifier already canonicalizes known Auto-Mix URLs.
      // Use that URL rather than the original pasted URL.
    }

    if (ffmpegLocation != null) {
      if (ffmpegLocation.trim().isEmpty) {
        throw ArgumentError('FFmpeg location cannot be empty.');
      }

      arguments.addAll([
        '--ffmpeg-location',
        ffmpegLocation.trim(),
      ]);
    }

    arguments.addAll(_formatArguments(settings.format));

    if (settings.embedMetadata) {
      arguments.add('--add-metadata');
    }

    if (settings.embedThumbnail) {
      arguments.addAll([
        '--embed-thumbnail',
        '--convert-thumbnails',
        'jpg',
      ]);
    }

    if (settings.useArchive) {
      arguments.addAll([
        '--download-archive',
        settings.archivePath,
      ]);
    }

    if (settings.usePacing &&
        (isBatch || classified.platform == 'instagram')) {
      arguments.addAll([
        '--sleep-requests',
        '0.5',
        '--sleep-interval',
        '1',
        '--max-sleep-interval',
        '2',
      ]);
    }

    if (settings.cookiesFromBrowser != null) {
      arguments.addAll([
        '--cookies-from-browser',
        settings.cookiesFromBrowser!.name,
      ]);
    }

    arguments.addAll([
      '-N',
      '4',
      '-P',
      'home:${settings.outputDirectory}',
      '-P',
      'temp:${settings.tempDirectory}',
      '-o',
      '%(title).100s [%(id)s].%(ext)s',
    ]);

    return DownloadCommand(
      arguments: List.unmodifiable(arguments),
      targetUrl: classified.normalizedUrl,
    );
  }

  static DownloadMode _resolveMode(
    ClassifiedUrl classified,
    DownloadMode requested,
  ) {
    if (requested != DownloadMode.automatic) {
      return requested;
    }

    switch (classified.kind) {
      case DownloadKind.single:
        return DownloadMode.single;
      case DownloadKind.playlist:
        return DownloadMode.playlist;
      case DownloadKind.autoMix:
        return DownloadMode.autoMix;
    }
  }

  static List<String> _formatArguments(DownloadFormat format) {
    switch (format) {
      case DownloadFormat.mp3:
        return [
          '-x',
          '--audio-format',
          'mp3',
          '--audio-quality',
          '0',
        ];

      case DownloadFormat.m4a:
        return [
          '-x',
          '--audio-format',
          'm4a',
          '--audio-quality',
          '0',
        ];

      case DownloadFormat.flac:
        return [
          '-x',
          '--audio-format',
          'flac',
        ];

      case DownloadFormat.mp4:
        return [
          '-f',
          'bestvideo[height<=1080][ext=mp4]+bestaudio[ext=m4a]/best[height<=1080][ext=mp4]/best',
        ];

      case DownloadFormat.mkv:
        return [
          '-f',
          'bestvideo+bestaudio/best',
          '--merge-output-format',
          'mkv',
        ];
    }
  }
}
