import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/models/runtime_tools.dart';
import 'package:ytgrab/services/runtime_tools_resolver.dart';

void main() {
  late Directory appDirectory;

  String filename(String name) {
    return '$name${Platform.isWindows ? '.exe' : ''}';
  }

  setUp(() async {
    appDirectory = await Directory.systemTemp.createTemp(
      'ytgrab-runtime-test-',
    );
  });

  tearDown(() async {
    if (await appDirectory.exists()) {
      await appDirectory.delete(recursive: true);
    }
  });

  group('RuntimeToolsResolver', () {
    test('prefers bundled tools over PATH', () async {
      final toolsDirectory = Directory(
        '${appDirectory.path}${Platform.pathSeparator}tools',
      );

      await toolsDirectory.create();

      for (final name in ['yt-dlp', 'ffmpeg', 'ffprobe']) {
        await File(
          '${toolsDirectory.path}${Platform.pathSeparator}${filename(name)}',
        ).writeAsString('test executable');
      }

      final resolver = RuntimeToolsResolver(
        appDirectory: appDirectory.path,
        probe: (path, bundled) async {
          return RuntimeTool(
            executablePath: path,
            version: 'test-version',
            bundled: bundled,
          );
        },
        pathLookup: (_) async {
          fail('PATH should not be checked when bundled tools exist.');
        },
      );

      final tools = await resolver.resolve();

      expect(tools.ytDlp.bundled, isTrue);
      expect(tools.ffmpeg.bundled, isTrue);
      expect(tools.ffprobe.bundled, isTrue);

      expect(tools.ytDlp.executablePath, contains('yt-dlp'));
      expect(tools.ffmpeg.executablePath, contains('ffmpeg'));
      expect(tools.ffprobe.executablePath, contains('ffprobe'));
    });

    test('falls back to PATH when bundled tools are absent', () async {
      final resolver = RuntimeToolsResolver(
        appDirectory: appDirectory.path,
        pathLookup: (name) async {
          return RuntimeTool(
            executablePath: name,
            version: 'path-version',
            bundled: false,
          );
        },
      );

      final tools = await resolver.resolve();

      expect(tools.ytDlp.bundled, isFalse);
      expect(tools.ffmpeg.bundled, isFalse);
      expect(tools.ffprobe.bundled, isFalse);
    });

    test('throws when a required tool cannot be found', () async {
      final resolver = RuntimeToolsResolver(
        appDirectory: appDirectory.path,
        pathLookup: (_) async => null,
      );

      expect(
        resolver.resolve(),
        throwsA(isA<RuntimeToolException>()),
      );
    });

    test('rejects a bundled tool that cannot execute', () async {
      final toolsDirectory = Directory(
        '${appDirectory.path}${Platform.pathSeparator}tools',
      );

      await toolsDirectory.create();

      await File(
        '${toolsDirectory.path}${Platform.pathSeparator}${filename('yt-dlp')}',
      ).writeAsString('invalid executable');

      final resolver = RuntimeToolsResolver(
        appDirectory: appDirectory.path,
        probe: (_, _) async => null,
        pathLookup: (_) async => null,
      );

      expect(
        resolver.resolve(),
        throwsA(isA<RuntimeToolException>()),
      );
    });
  });
}
