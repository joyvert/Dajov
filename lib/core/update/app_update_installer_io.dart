import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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
      onProgress: (double p) => onProgress((p * 0.88).clamp(0.0, 0.88)),
    );

    final String exePath = Platform.resolvedExecutable;
    final String installDir =
        File(exePath).parent.path.replaceAll(RegExp(r'[\\/]+$'), '');
    final String stagingDir =
        '${workDir.path}${Platform.pathSeparator}staging';

    // 1. Extraer y verificar el ZIP en caliente ANTES de cerrar Dajov.
    final Directory staging = Directory(stagingDir);
    if (staging.existsSync()) {
      await staging.delete(recursive: true);
    }
    await staging.create(recursive: true);

    await _extractZipOnWindows(zipPath: zipPath, destinationDir: stagingDir);
    final String sourceRoot = _resolveExtractedRoot(staging)
        .replaceAll(RegExp(r'[\\/]+$'), '');
    onProgress(1.0);

    // 2. Lanzar `wscript.exe` (subsistema GUI nativo de Windows: no requiere consola,
    //    no falla con ProcessStartMode.detached, no muestra ventana negra, copia con
    //    reintentos nativos de robocopy y reabre dajov.exe en primer plano).
    final String vbsPath =
        '${workDir.path}${Platform.pathSeparator}apply_update.vbs';
    final String logPath =
        '${workDir.path}${Platform.pathSeparator}update.log';

    String vbsEscape(String input) => input.replaceAll('"', '""');

    final String vbsScript = '''
Option Explicit
On Error Resume Next

Dim shell, fso, wmi, procs, i, roboCmd, rc, logFile
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set wmi = GetObject("winmgmts:\\\\.\\root\\cimv2")

For i = 1 To 20
  Set procs = wmi.ExecQuery("Select ProcessId From Win32_Process Where ProcessId = $pid")
  If procs.Count = 0 Then Exit For
  WScript.Sleep 200
Next

shell.Run "taskkill.exe /F /PID $pid", 0, True
WScript.Sleep 600

roboCmd = "robocopy.exe ""${vbsEscape(sourceRoot)}"" ""${vbsEscape(installDir)}"" /E /IS /IT /R:15 /W:1 /NFL /NDL /NJH /NJS"
rc = shell.Run(roboCmd, 0, True)

Set logFile = fso.OpenTextFile("${vbsEscape(logPath)}", 2, True, -1)
If Not (logFile Is Nothing) Then
  logFile.WriteLine "robocopy_exit=" & rc & " source=${vbsEscape(sourceRoot)} dest=${vbsEscape(installDir)}"
  logFile.Close
End If

WScript.Sleep 250
shell.CurrentDirectory = "${vbsEscape(installDir)}"
shell.Run """${vbsEscape(exePath)}""", 1, False
''';

    await File(vbsPath).writeAsBytes(
      _encodeUtf16LeWithBom(vbsScript),
      flush: true,
    );

    final String sysRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    final String wscriptCandidate = '$sysRoot\\System32\\wscript.exe';
    final String wscriptExe =
        File(wscriptCandidate).existsSync() ? wscriptCandidate : 'wscript.exe';

    await Process.start(
      wscriptExe,
      <String>['//B', '//Nologo', vbsPath],
      mode: ProcessStartMode.detached,
    );

    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        exit(0);
      }),
    );
    return 'restarting';
  }

  return 'unsupported';
}

Future<void> _extractZipOnWindows({
  required String zipPath,
  required String destinationDir,
}) async {
  final String sysRoot = Platform.environment['SystemRoot'] ?? r'C:\Windows';
  final String tarCandidate = '$sysRoot\\System32\\tar.exe';
  final String tarExe =
      File(tarCandidate).existsSync() ? tarCandidate : 'tar.exe';

  try {
    final ProcessResult tarRes = await Process.run(
      tarExe,
      <String>['-xf', zipPath, '-C', destinationDir],
    );
    if (tarRes.exitCode == 0 &&
        Directory(destinationDir).listSync().isNotEmpty) {
      return;
    }
  } catch (_) {
    // Fallback a PowerShell con consola adjunta (Process.run normal).
  }

  String psEscape(String input) => input.replaceAll("'", "''");
  final ProcessResult psRes = await Process.run(
    'powershell.exe',
    <String>[
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      "\$ProgressPreference = 'SilentlyContinue'; "
          "Expand-Archive -LiteralPath '${psEscape(zipPath)}' "
          "-DestinationPath '${psEscape(destinationDir)}' -Force",
    ],
  );
  if (psRes.exitCode != 0 || Directory(destinationDir).listSync().isEmpty) {
    throw StateError('No se pudo descomprimir el paquete de actualización.');
  }
}

String _resolveExtractedRoot(Directory staging) {
  for (final FileSystemEntity entity
      in staging.listSync(recursive: true, followLinks: false)) {
    if (entity is File && entity.path.toLowerCase().endsWith('.exe')) {
      return entity.parent.path;
    }
  }
  return staging.path;
}

Uint8List _encodeUtf16LeWithBom(String text) {
  final List<int> units = text.codeUnits;
  final BytesBuilder builder = BytesBuilder(copy: false);
  builder.addByte(0xFF);
  builder.addByte(0xFE);
  for (final int unit in units) {
    builder.addByte(unit & 0xFF);
    builder.addByte((unit >> 8) & 0xFF);
  }
  return builder.takeBytes();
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
