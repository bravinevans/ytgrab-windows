import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/services/url_classifier.dart';

void main() {
  group('URL normalization', () {
    test('adds HTTPS to URLs without a scheme', () {
      final result = classifyUrl('youtube.com/watch?v=abcdefghijk');

      expect(result.normalizedUrl, startsWith('https://'));
      expect(result.platform, 'youtube');
    });

    test('rejects empty URLs', () {
      expect(
        () => classifyUrl(''),
        throwsFormatException,
      );
    });

    test('rejects unsupported schemes', () {
      expect(
        () => classifyUrl('ftp://example.com/file'),
        throwsFormatException,
      );
    });
  });

  group('Platform detection', () {
    final cases = {
      'https://www.youtube.com/watch?v=abcdefghijk': 'youtube',
      'https://youtu.be/abcdefghijk': 'youtube',
      'https://www.instagram.com/p/example/': 'instagram',
      'https://x.com/example/status/123': 'twitter',
      'https://twitter.com/example/status/123': 'twitter',
      'https://www.facebook.com/example': 'facebook',
      'https://fb.watch/example': 'facebook',
      'https://www.tiktok.com/@example/video/123': 'tiktok',
      'https://www.reddit.com/r/example': 'reddit',
      'https://redd.it/example': 'reddit',
      'https://soundcloud.com/example/track': 'soundcloud',
      'https://example.bandcamp.com/album/example': 'bandcamp',
      'https://www.twitch.tv/example': 'twitch',
      'https://vimeo.com/123456': 'vimeo',
      'https://example.com/video': 'web',
    };

    for (final entry in cases.entries) {
      test('recognizes ${entry.value}', () {
        final result = classifyUrl(entry.key);
        expect(result.platform, entry.value);
      });
    }

    test('does not mistake a deceptive hostname for YouTube', () {
      final result = classifyUrl(
        'https://youtube.com.fake-site.com/video',
      );

      expect(result.platform, 'web');
    });
  });

  group('YouTube link modes', () {
    test('recognizes a single video', () {
      final result = classifyUrl(
        'https://www.youtube.com/watch?v=abcdefghijk',
      );

      expect(result.kind, DownloadKind.single);
      expect(result.videoId, 'abcdefghijk');
    });

    test('recognizes a playlist', () {
      final result = classifyUrl(
        'https://www.youtube.com/playlist?list=PL123456789',
      );

      expect(result.kind, DownloadKind.playlist);
      expect(result.playlistId, 'PL123456789');
    });

    test('recognizes a YouTube RD Auto-Mix', () {
      final result = classifyUrl(
        'https://www.youtube.com/watch?v=abcdefghijk&list=RDabcdefghijk',
      );

      expect(result.kind, DownloadKind.autoMix);
      expect(result.videoId, 'abcdefghijk');
      expect(result.normalizedUrl, contains('list=RD'));
    });

    test('extracts a video ID from a shortened YouTube URL', () {
      final result = classifyUrl('https://youtu.be/abcdefghijk');

      expect(result.platform, 'youtube');
      expect(result.videoId, 'abcdefghijk');
    });
  });

  group('Other playlist types', () {
    test('recognizes SoundCloud sets', () {
      final result = classifyUrl(
        'https://soundcloud.com/example/sets/example',
      );

      expect(result.kind, DownloadKind.playlist);
    });

    test('recognizes Bandcamp albums', () {
      final result = classifyUrl(
        'https://example.bandcamp.com/album/example',
      );

      expect(result.kind, DownloadKind.playlist);
    });
  });

  group('Forced platform', () {
    test('allows explicit platform selection', () {
      final result = classifyUrl(
        'https://example.com/video',
        forcedPlatform: 'youtube',
      );

      expect(result.platform, 'youtube');
    });

    test('rejects unknown platform selections', () {
      expect(
        () => classifyUrl(
          'https://example.com/video',
          forcedPlatform: 'unknown',
        ),
        throwsArgumentError,
      );
    });
  });
}
