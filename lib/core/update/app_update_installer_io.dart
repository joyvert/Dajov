import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const MethodChannel _updaterChannel = MethodChannel('com.dajov/updater');

Future<String> downloadAndInstall({
  required Dio dio,
  required String downloadUrl,
  required String fileName,
  required void Function(double progress) onProgress,
}) async {
  final Directory tempDir = await getTemporaryDirectory();

  if (Platform.isAndroid) {
    final String targetPath =
        '${tempDir.path}${Platform.pathSeparator}$fileName';
    await _downloadFile(
      dio: dio,
      downloadUrl: downloadUrl,
      savePath: targetPath,
      onProgress: onProgress,
    );
    final String? status = await _updaterChannel.invokeMethod<String>(
      'installApk',
      <String, Object?>{'path': targetPath},
    );
    return status ?? 'started';
  }

  if (Platform.isWindows) {
    final Directory workDir = Directory(
      '${tempDir.path}${Platform.pathSeparator}dajov_update',
    );
    if (!workDir.existsSync()) {
      workDir.createSync(recursive: true);
    }

    final String zipPath = '${workDir.path}${Platform.pathSeparator}$fileName';
    await _downloadFile(
      dio: dio,
      downloadUrl: downloadUrl,
      savePath: zipPath,
      onProgress: onProgress,
    );

    final String exePath = Platform.resolvedExecutable;
    final String installDir = File(exePath).parent.path;
    final String scriptPath =
        '${workDir.path}${Platform.pathSeparator}apply_update.ps1';

    String psEscape(String input) => input.replaceAll("'", "''");

    final String script = '''
\$ErrorActionPreference = 'Stop'
\$targetPid = $pid
while (Get-Process -Id \$targetPid -ErrorAction SilentlyContinue) {
  Start-Sleep -Milliseconds 300
}
Expand-Archive -Path '${psEscape(zipPath)}' -DestinationPath '${psEscape(installDir)}' -Force
Start-Process -FilePath '${psEscape(exePath)}'
''';

    await File(scriptPath).writeAsString(script);

    await Process.start(
      'powershell',
      <String>[
        '-NoProfile',
        '-ExecutionPolicy',
        'Bypass',
        '-WindowStyle',
        'Hidden',
        '-File',
        scriptPath,
      ],
      mode: ProcessStartMode.detached,
    );

    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        exit(0);
      }),
    );
    return 'restarting';
  }

  return 'unsupported';
}

Future<void> _downloadFile({
  required Dio dio,
  required String downloadUrl,
  required String savePath,
  required void Function(double progress) onProgress,
}) async {
  final File file = File(savePath);
  if (file.existsSync()) {
    await file.delete();
  }

  await dio.download(
    downloadUrl,
    savePath,
    options: Options(
      followRedirects: true,
      receiveTimeout: const Duration(minutes: 6),
    ),
    onReceiveProgress: (int received, int total) {
      if (total > 0) {
        onProgress((received / total).clamp(0.0, 1.0));
      }
    },
  );
  onProgress(1.0);
}
