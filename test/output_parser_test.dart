import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/models/download_progress.dart';
import 'package:ytgrab/services/output_parser.dart';

void main() {
  late YtDlpOutputParser parser;

  setUp(() {
    parser = YtDlpOutputParser();
  });

  group('YtDlpOutputParser', () {
    test('parses download percentage', () {
      final result = parser.parse('[download] 42.5% of 10.00MiB');

      expect(result.status, DownloadStatus.downloading);
      expect(result.percentage, 42.5);
    });

    test('parses 100 percent completion', () {
      final result = parser.parse('[download] 100% of 10.00MiB');

      expect(result.status, DownloadStatus.finished);
      expect(result.percentage, 100);
    });

    test('includes transfer speed and ETA in progress message', () {
      final result = parser.parse(
        '[download] 42.5% of 10.00MiB at 1.23MiB/s ETA 00:04',
      );

      expect(result.status, DownloadStatus.downloading);
      expect(result.percentage, 42.5);
      expect(result.message, contains('1.23MiB/s'));
      expect(result.message, contains('ETA 00:04'));
    });

    test('parses 100 percent with final transfer details', () {
      final result = parser.parse(
        '[download] 100% of 10.00MiB at 2.00MiB/s',
      );

      expect(result.status, DownloadStatus.finished);
      expect(result.percentage, 100);
      expect(result.message, contains('2.00MiB/s'));
    });

    test('parses playlist item count', () {
      final result = parser.parse('Downloading item 3 of 12');

      expect(result.status, DownloadStatus.downloading);
      expect(result.currentItem, 3);
      expect(result.totalItems, 12);
    });

    test('recognizes waiting messages', () {
      final result = parser.parse('Sleeping 2.0 seconds ...');

      expect(result.status, DownloadStatus.waiting);
    });

    test('recognizes audio extraction', () {
      final result = parser.parse('[ExtractAudio] Destination: song.mp3');

      expect(result.status, DownloadStatus.extracting);
    });

    test('recognizes merging', () {
      final result = parser.parse('[Merger] Merging formats into output.mkv');

      expect(result.status, DownloadStatus.extracting);
    });

    test('recognizes already downloaded items', () {
      final result = parser.parse(
        'video has already been downloaded',
      );

      expect(result.status, DownloadStatus.finished);
    });

    test('recognizes warnings', () {
      final result = parser.parse('WARNING: Some metadata is unavailable');

      expect(result.status, DownloadStatus.warning);
    });

    test('recognizes errors', () {
      final result = parser.parse('ERROR: Unsupported URL');

      expect(result.status, DownloadStatus.error);
    });

    test('preserves unrecognized output', () {
      const line = '[youtube] Extracting URL: https://youtube.com/watch?v=abc';
      final result = parser.parse(line);

      expect(result.status, DownloadStatus.preparing);
      expect(result.message, line);
    });

    test('handles empty lines', () {
      final result = parser.parse('   ');

      expect(result.status, DownloadStatus.preparing);
    });
  });
}
