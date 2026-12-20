import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/download_progress.dart';
import 'command_builder.dart';
import 'output_parser.dart';

class DownloadProcessResult {
  final int exitCode;
  final bool cancelled;

  const DownloadProcessResult({
    required this.exitCode,
    required this.cancelled,
  });

  bool get succeeded => exitCode == 0 && !cancelled;
}

class DownloadProcessManager {
  final YtDlpOutputParser _parser = YtDlpOutputParser();

  Process? _process;
  bool _starting = false;
  bool _cancelRequested = false;

  bool get isRunning => _starting || _process != null;

  Future<DownloadProcessResult> run({
    required String executablePath,
    required DownloadCommand command,
    required void Function(DownloadProgress progress) onProgress,
  }) async {
    if (isRunning) {
      throw StateError('A download process is already running.');
    }

    _cancelRequested = false;
    _starting = true;

    try {
      final process = await Process.start(
        executablePath,
        [...command.arguments, command.targetUrl],
        runInShell: false,
      );

      _process = process;

      if (_cancelRequested) {
        process.kill();
      }

      final stdoutDone = _readStream(process.stdout, onProgress);
      final stderrDone = _readStream(process.stderr, onProgress);
      final exitCodeFuture = process.exitCode;

      try {
        await Future.wait([stdoutDone, stderrDone]);
        final exitCode = await exitCodeFuture;

        return DownloadProcessResult(
          exitCode: exitCode,
          cancelled: _cancelRequested,
        );
      } catch (_) {
        process.kill();
        await exitCodeFuture;
        rethrow;
      }
    } finally {
      _process = null;
      _starting = false;
    }
  }

  Future<void> _readStream(
    Stream<List<int>> stream,
    void Function(DownloadProgress progress) onProgress,
  ) async {
    await for (final line in stream
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())) {
      if (line.trim().isNotEmpty) {
        onProgress(_parser.parse(line));
      }
    }
  }

  void cancel() {
    _cancelRequested = true;
    _process?.kill();
  }
}
