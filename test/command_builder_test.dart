import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/models/download_settings.dart';
import 'package:ytgrab/services/command_builder.dart';
import 'package:ytgrab/services/url_classifier.dart';

void main() {
  const settings = DownloadSettings(
    outputDirectory: '/home/test/Music',
    archivePath: '/home/test/.ytgrab/archive.txt',
    tempDirectory: '/tmp/ytgrab',
  );

  group('DownloadCommandBuilder', () {
    test('builds a single-video MP3 command', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');
      final command = DownloadCommandBuilder.build(url, settings);

      expect(command.targetUrl, url.normalizedUrl);
      expect(command.arguments, contains('--no-playlist'));
      expect(command.arguments, contains('--audio-format'));
      expect(command.arguments, contains('mp3'));
      expect(command.arguments, contains('--audio-quality'));
      expect(command.arguments, contains('0'));
      expect(command.arguments, contains('--add-metadata'));
      expect(command.arguments, contains('--download-archive'));
      expect(command.arguments, isNot(contains('--ignore-errors')));
    });

    test('builds a playlist command with the configured limit', () {
      final url = classifyUrl(
        'https://www.youtube.com/playlist?list=PL123456',
      );

      final command = DownloadCommandBuilder.build(url, settings);

      expect(command.arguments, contains('--yes-playlist'));
      expect(command.arguments, contains('--playlist-end'));
      expect(command.arguments, contains('30'));
      expect(command.arguments, isNot(contains('--no-playlist')));
      expect(command.arguments, isNot(contains('--ignore-errors')));
    });

    test('zero means unlimited playlist items', () {
      final url = classifyUrl(
        'https://www.youtube.com/playlist?list=PL123456',
      );

      final command = DownloadCommandBuilder.build(
        url,
        const DownloadSettings(
          outputDirectory: '/music',
          archivePath: '/archive.txt',
          tempDirectory: '/tmp/ytgrab',
          maxItems: 0,
        ),
      );

      expect(command.arguments, contains('--yes-playlist'));
      expect(command.arguments, isNot(contains('--playlist-end')));
    });

    test('supports FLAC conversion', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');

      final command = DownloadCommandBuilder.build(
        url,
        const DownloadSettings(
          outputDirectory: '/music',
          archivePath: '/archive.txt',
          tempDirectory: '/tmp/ytgrab',
          format: DownloadFormat.flac,
        ),
      );

      expect(command.arguments, contains('flac'));
      expect(command.arguments, isNot(contains('--audio-quality')));
    });

    test('supports MP4 video format', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');

      final command = DownloadCommandBuilder.build(
        url,
        const DownloadSettings(
          outputDirectory: '/videos',
          archivePath: '/archive.txt',
          tempDirectory: '/tmp/ytgrab',
          format: DownloadFormat.mp4,
        ),
      );

      expect(command.arguments, contains('-f'));
      expect(
        command.arguments,
        contains(
          'bestvideo[height<=1080][ext=mp4]+bestaudio[ext=m4a]/best[height<=1080][ext=mp4]/best',
        ),
      );
    });

    test('adds browser cookies only when explicitly selected', () {
      final url = classifyUrl('https://www.instagram.com/example/');

      final withoutCookies = DownloadCommandBuilder.build(url, settings);
      expect(withoutCookies.arguments, isNot(contains('--cookies-from-browser')));

      final withCookies = DownloadCommandBuilder.build(
        url,
        const DownloadSettings(
          outputDirectory: '/music',
          archivePath: '/archive.txt',
          tempDirectory: '/tmp/ytgrab',
          cookiesFromBrowser: BrowserSource.brave,
        ),
      );

      expect(withCookies.arguments, contains('--cookies-from-browser'));
      expect(withCookies.arguments, contains('brave'));
    });

    test('adds pacing for Instagram downloads', () {
      final url = classifyUrl('https://www.instagram.com/example/');
      final command = DownloadCommandBuilder.build(url, settings);

      expect(command.arguments, contains('--sleep-requests'));
      expect(command.arguments, contains('0.5'));
    });

    test('adds pacing for playlist downloads', () {
      final url = classifyUrl(
        'https://www.youtube.com/playlist?list=PL123456',
      );

      final command = DownloadCommandBuilder.build(url, settings);

      expect(command.arguments, contains('--sleep-interval'));
    });

    test('allows explicitly forcing a single video from a playlist URL', () {
      final url = classifyUrl(
        'https://www.youtube.com/playlist?list=PL123456',
      );

      final command = DownloadCommandBuilder.build(
        url,
        const DownloadSettings(
          outputDirectory: '/music',
          archivePath: '/archive.txt',
          tempDirectory: '/tmp/ytgrab',
          mode: DownloadMode.single,
        ),
      );

      expect(command.arguments, contains('--no-playlist'));
      expect(command.arguments, isNot(contains('--yes-playlist')));
    });

    test('rejects an empty output directory', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');

      expect(
        () => DownloadCommandBuilder.build(
          url,
          const DownloadSettings(
            outputDirectory: '',
            archivePath: '/archive.txt',
            tempDirectory: '/tmp/ytgrab',
          ),
        ),
        throwsArgumentError,
      );
    });

    test('rejects an empty archive path when archive is enabled', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');

      expect(
        () => DownloadCommandBuilder.build(
          url,
          const DownloadSettings(
            outputDirectory: '/music',
            archivePath: '',
            tempDirectory: '/tmp/ytgrab',
          ),
        ),
        throwsArgumentError,
      );
    });
    test('passes the FFmpeg directory to yt-dlp', () {
      final url = classifyUrl('https://youtu.be/abcdefghijk');

      final command = DownloadCommandBuilder.build(
        url,
        settings,
        ffmpegLocation: '/usr/bin',
      );

      final index = command.arguments.indexOf('--ffmpeg-location');

      expect(index, isNot(-1));
      expect(command.arguments[index + 1], '/usr/bin');
    });

  });
}
