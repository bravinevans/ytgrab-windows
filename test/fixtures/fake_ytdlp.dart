import 'dart:async';
import 'dart:io';

Future<void> main(List<String> args) async {
  final mode = args.isEmpty ? 'success' : args.first;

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
