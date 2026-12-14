import 'dart:async';
import 'dart:convert';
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
    final String stagingDir =
        '${workDir.path}${Platform.pathSeparator}staging';
    final String logPath =
        '${workDir.path}${Platform.pathSeparator}update.log';
    final String scriptPath =
        '${workDir.path}${Platform.pathSeparator}apply_update.ps1';

    String psEscape(String input) => input.replaceAll("'", "''");

    final String script = '''
\$ErrorActionPreference = 'Stop'
\$targetPid = $pid
\$zipPath = '${psEscape(zipPath)}'
\$stagingDir = '${psEscape(stagingDir)}'
\$installDir = '${psEscape(installDir)}'
\$exePath = '${psEscape(exePath)}'
\$logPath = '${psEscape(logPath)}'

try {
  for (\$w = 0; \$w -lt 25; \$w++) {
    if (-not (Get-Process -Id \$targetPid -ErrorAction SilentlyContinue)) { break }
    Start-Sleep -Milliseconds 250
  }
  if (Get-Process -Id \$targetPid -ErrorAction SilentlyContinue) {
    Stop-Process -Id \$targetPid -Force -ErrorAction SilentlyContinue
  }
  Start-Sleep -Milliseconds 900

  if (Test-Path \$stagingDir) {
    Remove-Item -Path \$stagingDir -Recurse -Force -ErrorAction SilentlyContinue
  }
  Expand-Archive -Path \$zipPath -DestinationPath \$stagingDir -Force

  \$sourceRoot = \$stagingDir
  \$innerExe = Get-ChildItem -Path \$stagingDir -Filter '*.exe' -File -Recurse | Select-Object -First 1
  if (\$innerExe) {
    \$sourceRoot = \$innerExe.DirectoryName
  }

  \$copied = \$false
  for (\$attempt = 1; \$attempt -le 12; \$attempt++) {
    try {
      Copy-Item -Path (Join-Path \$sourceRoot '*') -Destination \$installDir -Recurse -Force
      \$copied = \$true
      break
    } catch {
      "Attempt \${attempt} failed: \$_" | Out-File -FilePath \$logPath -Append -Encoding utf8
      Start-Sleep -Milliseconds 600
    }
  }

  if (-not \$copied) {
    throw 'No se pudieron copiar los archivos de actualización.'
  }
} catch {
  "Update error: \$_" | Out-File -FilePath \$logPath -Append -Encoding utf8
} finally {
  if (Test-Path \$exePath) {
    Start-Process -FilePath \$exePath -WorkingDirectory \$installDir
  }
}
''';

    // Escribir con BOM UTF-8 para que Windows PowerShell 5.1 soporte tildes/espacios en rutas.
    final List<int> bomUtf8 = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(script)];
    await File(scriptPath).writeAsBytes(bomUtf8, flush: true);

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
