import 'dart:async';
import 'dart:io';

Future<void> main(List<String> args) async {
  final mode = args.isEmpty ? 'success' : args.first;

  if (mode == 'malformed') {
    // Simulate a Windows console/code-page byte that is not valid UTF-8.
    stdout.add([0xFF, 0x0A]);
    stderr.add([0xFE, 0x0A]);
  }

  stdout.writeln('[download] 42.5% of 10.00MiB');
  stderr.writeln('WARNING: fixture warning');

  if (mode == 'wait') {
    stdout.writeln('READY');
    await Future.delayed(const Duration(seconds: 30));
    return;
  }

  if (mode == 'fail') {
    exitCode = 7;
  }
}
