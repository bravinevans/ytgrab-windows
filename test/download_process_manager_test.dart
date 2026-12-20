import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ytgrab/services/command_builder.dart';
import 'package:ytgrab/services/download_process_manager.dart';

void main() {
  late DownloadProcessManager manager;
  late String dartExecutable;
  late String fixturePath;

  setUp(() {
    manager = DownloadProcessManager();

    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot == null || flutterRoot.isEmpty) {
      throw StateError('FLUTTER_ROOT is not available in the test environment.');
    }

    dartExecutable = [
      flutterRoot,
      'bin',
      'cache',
      'dart-sdk',
      'bin',
      Platform.isWindows ? 'dart.exe' : 'dart',
    ].join(Platform.pathSeparator);

    fixturePath = File('test/fixtures/fake_ytdlp.dart').absolute.path;

    if (!File(dartExecutable).existsSync()) {
      throw StateError('Dart executable not found: $dartExecutable');
    }

    if (!File(fixturePath).existsSync()) {
      throw StateError('Fake yt-dlp fixture not found: $fixturePath');
    }
  });

  DownloadCommand command(String mode) {
    return DownloadCommand(
      arguments: [fixturePath, mode],
      targetUrl: 'https://example.invalid/test',
    );
  }

  group('DownloadProcessManager', () {
    test('captures stdout and stderr and reports successful exit', () async {
      final events = <String>[];

      final result = await manager.run(
        executablePath: dartExecutable,
        command: command('success'),
        onProgress: (progress) => events.add(progress.message),
      );

      expect(result.exitCode, 0);
      expect(result.cancelled, isFalse);
      expect(result.succeeded, isTrue);

      expect(
        events.any((message) => message.contains('42.5%')),
        isTrue,
      );
      expect(
        events.any((message) => message.contains('fixture warning')),
        isTrue,
      );

      expect(manager.isRunning, isFalse);
    });

    test('tolerates malformed UTF-8 from the child process', () async {
      final events = <String>[];

      final result = await manager.run(
        executablePath: dartExecutable,
        command: command('malformed'),
        onProgress: (progress) => events.add(progress.message),
      );

      expect(result.succeeded, isTrue);
      expect(
        events.any((message) => message.contains('42.5%')),
        isTrue,
      );
      expect(
        events.any((message) => message.contains('fixture warning')),
        isTrue,
      );
    });

    test('reports a non-zero process exit', () async {
      final result = await manager.run(
        executablePath: dartExecutable,
        command: command('fail'),
        onProgress: (_) {},
      );

      expect(result.exitCode, 7);
      expect(result.cancelled, isFalse);
      expect(result.succeeded, isFalse);
    });

    test('cancels a running process', () async {
      final ready = Completer<void>();

      final future = manager.run(
        executablePath: dartExecutable,
        command: command('wait'),
        onProgress: (progress) {
          if (progress.message == 'READY' && !ready.isCompleted) {
            ready.complete();
          }
        },
      );

      await ready.future.timeout(const Duration(seconds: 10));

      expect(manager.isRunning, isTrue);

      manager.cancel();

      final result = await future.timeout(const Duration(seconds: 10));

      expect(result.cancelled, isTrue);
      expect(result.succeeded, isFalse);
      expect(manager.isRunning, isFalse);
    });

    test('rejects a second process while the first is running', () async {
      final ready = Completer<void>();

      final firstFuture = manager.run(
        executablePath: dartExecutable,
        command: command('wait'),
        onProgress: (progress) {
          if (progress.message == 'READY' && !ready.isCompleted) {
            ready.complete();
          }
        },
      );

      await ready.future.timeout(const Duration(seconds: 10));

      await expectLater(
        manager.run(
          executablePath: dartExecutable,
          command: command('success'),
          onProgress: (_) {},
        ),
        throwsStateError,
      );

      manager.cancel();
      await firstFuture.timeout(const Duration(seconds: 10));

      expect(manager.isRunning, isFalse);
    });
  });
}
