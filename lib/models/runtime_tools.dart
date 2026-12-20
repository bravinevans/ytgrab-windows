class RuntimeTool {
  final String executablePath;
  final String version;
  final bool bundled;

  const RuntimeTool({
    required this.executablePath,
    required this.version,
    required this.bundled,
  });
}

class RuntimeTools {
  final RuntimeTool ytDlp;
  final RuntimeTool ffmpeg;
  final RuntimeTool ffprobe;

  const RuntimeTools({
    required this.ytDlp,
    required this.ffmpeg,
    required this.ffprobe,
  });
}

class RuntimeToolException implements Exception {
  final String message;

  const RuntimeToolException(this.message);

  @override
  String toString() => 'RuntimeToolException: $message';
}
