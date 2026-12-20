import '../models/download_progress.dart';

class YtDlpOutputParser {
  static final _percentagePattern =
      RegExp(r'\[download\]\s+(\d+(?:\.\d+)?)%');

  static final _speedPattern =
      RegExp(r'\bat\s+([0-9]+(?:\.[0-9]+)?\s*[A-Za-z]+/s)\b');

  static final _etaPattern =
      RegExp(r'\bETA\s+(\d{1,2}:\d{2}(?::\d{2})?)', caseSensitive: false);

  static final _itemPattern = RegExp(
    r'Downloading item (\d+) of (\d+)',
    caseSensitive: false,
  );

  DownloadProgress parse(String line) {
    final trimmed = line.trim();

    if (trimmed.isEmpty) {
      return const DownloadProgress(
        status: DownloadStatus.preparing,
        message: 'Preparing download...',
      );
    }

    final itemMatch = _itemPattern.firstMatch(trimmed);
    if (itemMatch != null) {
      return DownloadProgress(
        status: DownloadStatus.downloading,
        message: 'Downloading item ${itemMatch.group(1)} of ${itemMatch.group(2)}',
        currentItem: int.parse(itemMatch.group(1)!),
        totalItems: int.parse(itemMatch.group(2)!),
      );
    }

    final percentageMatch = _percentagePattern.firstMatch(trimmed);
    if (percentageMatch != null) {
      final percentage = double.parse(percentageMatch.group(1)!);
      final details = <String>[];

      final speedMatch = _speedPattern.firstMatch(trimmed);
      if (speedMatch != null) {
        details.add(speedMatch.group(1)!.replaceAll(RegExp(r'\s+'), ''));
      }

      final etaMatch = _etaPattern.firstMatch(trimmed);
      if (etaMatch != null) {
        details.add('ETA ${etaMatch.group(1)}');
      }

      final isComplete = percentage >= 100;
      final label = isComplete
          ? 'Downloaded'
          : 'Downloading ${percentage.toStringAsFixed(1)}%';

      return DownloadProgress(
        status: isComplete
            ? DownloadStatus.finished
            : DownloadStatus.downloading,
        percentage: percentage.clamp(0, 100).toDouble(),
        message: [label, ...details].join(' · '),
      );
    }

    if (trimmed.contains('Sleeping') ||
        trimmed.contains('sleeping')) {
      return DownloadProgress(
        status: DownloadStatus.waiting,
        message: trimmed,
      );
    }

    if (trimmed.contains('[ExtractAudio]') ||
        trimmed.contains('[Merger]') ||
        trimmed.contains('[VideoRemuxer]') ||
        trimmed.contains('[Metadata]')) {
      return DownloadProgress(
        status: DownloadStatus.extracting,
        message: trimmed,
      );
    }

    if (trimmed.contains('has already been downloaded') ||
        trimmed.contains('is in the archive')) {
      return DownloadProgress(
        status: DownloadStatus.finished,
        message: 'Already downloaded',
      );
    }

    if (trimmed.startsWith('WARNING:')) {
      return DownloadProgress(
        status: DownloadStatus.warning,
        message: trimmed,
      );
    }

    if (trimmed.startsWith('ERROR:')) {
      return DownloadProgress(
        status: DownloadStatus.error,
        message: trimmed,
      );
    }

    return DownloadProgress(
      status: DownloadStatus.preparing,
      message: trimmed,
    );
  }
}
