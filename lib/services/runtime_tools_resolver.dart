import 'dart:io';

import '../models/runtime_tools.dart';

typedef RuntimeToolProbe = Future<RuntimeTool?> Function(
  String executablePath,
  bool bundled,
);

typedef RuntimePathLookup = Future<RuntimeTool?> Function(
  String executableName,
);

class RuntimeToolsResolver {
  final String appDirectory;

  final RuntimeToolProbe _probe;
  final RuntimePathLookup _pathLookup;

  RuntimeToolsResolver({
    String? appDirectory,
    RuntimeToolProbe? probe,
    RuntimePathLookup? pathLookup,
  })  : appDirectory = appDirectory ??
            File(Platform.resolvedExecutable).parent.path,
        _probe = probe ?? _probeExecutable,
        _pathLookup = pathLookup ?? _probePath;

  Future<RuntimeTools> resolve() async {
    final results = await Future.wait([
      _resolveOne('yt-dlp'),
      _resolveOne('ffmpeg'),
      _resolveOne('ffprobe'),
    ]);

    return RuntimeTools(
      ytDlp: results[0],
      ffmpeg: results[1],
      ffprobe: results[2],
    );
  }

  Future<RuntimeTool> _resolveOne(String name) async {
    final filename =
        '$name${Platform.isWindows ? '.exe' : ''}';

    final bundledPath = [
      appDirectory,
      'tools',
      filename,
    ].join(Platform.pathSeparator);

    if (await File(bundledPath).exists()) {
      final tool = await _probe(bundledPath, true);

      if (tool == null) {
        throw RuntimeToolException(
          'Bundled $filename exists but could not be executed.',
        );
      }

      return tool;
    }

    final pathTool = await _pathLookup(filename);

    if (pathTool != null) {
      return pathTool;
    }

    throw RuntimeToolException(
      '$filename was not found. Expected it in '
      '$appDirectory${Platform.pathSeparator}tools '
      'or somewhere on PATH.',
    );
  }

  static Future<RuntimeTool?> _probeExecutable(
    String executablePath,
    bool bundled,
  ) async {
    try {
      final executableName = executablePath
          .split(Platform.pathSeparator)
          .last
          .toLowerCase()
          .replaceFirst(RegExp(r'\.exe$'), '');

      final versionArgument =
          executableName == 'yt-dlp' ? '--version' : '-version';

      final result = await Process.run(
        executablePath,
        [versionArgument],
        runInShell: false,
      );

      if (result.exitCode != 0) return null;

      final output = [
        result.stdout.toString().trim(),
        result.stderr.toString().trim(),
      ].where((value) => value.isNotEmpty).join('\n');

      if (output.isEmpty) return null;

      return RuntimeTool(
        executablePath: executablePath,
        version: output.split(RegExp(r'\r?\n')).first,
        bundled: bundled,
      );
    } on ProcessException {
      return null;
    }
  }

  static Future<RuntimeTool?> _probePath(
    String executableName,
  ) async {
    final pathValue = Platform.environment['PATH'] ?? '';
    final directories = pathValue.split(
      Platform.isWindows ? ';' : ':',
    );

    for (final directory in directories) {
      if (directory.trim().isEmpty) continue;

      final candidate = [
        directory,
        executableName,
      ].join(Platform.pathSeparator);

      if (!await File(candidate).exists()) continue;

      final tool = await _probeExecutable(candidate, false);
      if (tool != null) return tool;
    }

    return null;
  }
}
