import 'dart:io';

import '../models/download_progress.dart';
import '../models/download_settings.dart';
import '../models/runtime_tools.dart';
import 'command_builder.dart';
import 'download_process_manager.dart';
import 'runtime_tools_resolver.dart';
import 'url_classifier.dart';

class DownloadService {
  final RuntimeToolsResolver _resolver;
  final DownloadProcessManager _processManager;

  RuntimeTools? _tools;
  bool _cancelRequested = false;

  DownloadService({
    RuntimeToolsResolver? resolver,
    DownloadProcessManager? processManager,
  }) : _resolver = resolver ?? RuntimeToolsResolver(),
       _processManager = processManager ?? DownloadProcessManager();

  bool get isRunning => _processManager.isRunning;

  String get defaultOutputDirectory {
    final home = _homeDirectory();
    final music = _join([home, 'Music']);

    return Directory(music).existsSync() ? music : home;
  }

  Future<DownloadProcessResult> download({
    required String url,
    required DownloadFormat format,
    required void Function(DownloadProgress progress) onProgress,
    int maxItems = 30,
  }) async {
    _cancelRequested = false;

    final classified = classifyUrl(url);

    final settings = await _createSettings(format: format, maxItems: maxItems);

    if (_cancelRequested) {
      return const DownloadProcessResult(exitCode: -1, cancelled: true);
    }

    final tools = await _resolveTools();

    if (_cancelRequested) {
      return const DownloadProcessResult(exitCode: -1, cancelled: true);
    }

    final ffmpegDirectory = File(tools.ffmpeg.executablePath).parent.path;

    final command = DownloadCommandBuilder.build(
      classified,
      settings,
      ffmpegLocation: ffmpegDirectory,
    );

    if (_cancelRequested) {
      return const DownloadProcessResult(exitCode: -1, cancelled: true);
    }

    return _processManager.run(
      executablePath: tools.ytDlp.executablePath,
      command: command,
      onProgress: onProgress,
    );
  }

  void cancel() {
    _cancelRequested = true;
    _processManager.cancel();
  }

  Future<RuntimeTools> _resolveTools() async {
    if (_tools != null) return _tools!;

    final tools = await _resolver.resolve();
    _tools = tools;
    return tools;
  }

  Future<DownloadSettings> _createSettings({
    required DownloadFormat format,
    required int maxItems,
  }) async {
    final outputDirectory = defaultOutputDirectory;

    final appDataDirectory = _appDataDirectory();
    final tempDirectory = _join([Directory.systemTemp.path, 'ytgrab']);

    await Directory(outputDirectory).create(recursive: true);
    await Directory(appDataDirectory).create(recursive: true);
    await Directory(tempDirectory).create(recursive: true);

    return DownloadSettings(
      outputDirectory: outputDirectory,
      archivePath: _join([appDataDirectory, 'download-archive.txt']),
      tempDirectory: tempDirectory,
      format: format,
      maxItems: maxItems,
      embedMetadata: true,
      embedThumbnail: false,
      useArchive: true,
      usePacing: true,
    );
  }

  String _homeDirectory() {
    final environment = Platform.environment;

    return environment['USERPROFILE'] ??
        environment['HOME'] ??
        Directory.current.path;
  }

  String _appDataDirectory() {
    final environment = Platform.environment;
    final home = _homeDirectory();

    if (Platform.isWindows) {
      return environment['APPDATA'] ??
          _join([home, 'AppData', 'Roaming', 'ytgrab']);
    }

    if (Platform.isMacOS) {
      return _join([home, 'Library', 'Application Support', 'ytgrab']);
    }

    final xdgDataHome = environment['XDG_DATA_HOME'];

    if (xdgDataHome != null && xdgDataHome.isNotEmpty) {
      return _join([xdgDataHome, 'ytgrab']);
    }

    return _join([home, '.local', 'share', 'ytgrab']);
  }

  String _join(List<String> parts) {
    return parts.join(Platform.pathSeparator);
  }
}
