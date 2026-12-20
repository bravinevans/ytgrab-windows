enum DownloadStatus {
  preparing,
  downloading,
  waiting,
  extracting,
  finished,
  warning,
  error,
}

class DownloadProgress {
  final DownloadStatus status;
  final double? percentage;
  final String message;
  final int? currentItem;
  final int? totalItems;

  const DownloadProgress({
    required this.status,
    required this.message,
    this.percentage,
    this.currentItem,
    this.totalItems,
  });
}
