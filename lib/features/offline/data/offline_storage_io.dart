import 'dart:convert';
import 'dart:io';

import 'package:dajov/features/offline/domain/entities/offline_track_record.dart';
import 'package:dajov/features/player/data/engine/local_stream_proxy.dart';
import 'package:dajov/features/player/domain/entities/dajov_track.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineStorage {
  static const String _storageKey = 'dajov_offline_tracks_v1';

  Future<Directory> _offlineDir() async {
    final Directory base = await getApplicationSupportDirectory();
    final Directory dir = Directory(
      '${base.path}${Platform.pathSeparator}offline_audio',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _sanitizeFileName(String trackId) {
    final String safe = trackId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return safe.isEmpty ? 'track' : safe;
  }

  Future<Map<String, OfflineTrackRecord>> loadIndex() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) {
        return const <String, OfflineTrackRecord>{};
      }

      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const <String, OfflineTrackRecord>{};
      }

      final Map<String, OfflineTrackRecord> valid =
          <String, OfflineTrackRecord>{};
      bool pruned = false;

      for (final MapEntry<String, dynamic> entry in decoded.entries) {
        if (entry.value is! Map<String, dynamic>) {
          pruned = true;
          continue;
        }
        final OfflineTrackRecord record =
            OfflineTrackRecord.fromJson(entry.value as Map<String, dynamic>);
        if (record.localAudioPath.isEmpty) {
          pruned = true;
          continue;
        }
        final File file = File(record.localAudioPath);
        if (await file.exists() && await file.length() > 0) {
          valid[entry.key] = record;
        } else {
          pruned = true;
        }
      }

      if (pruned) {
        await _saveIndex(valid);
      }

      return Map<String, OfflineTrackRecord>.unmodifiable(valid);
    } catch (_) {
      return const <String, OfflineTrackRecord>{};
    }
  }

  Future<void> _saveIndex(Map<String, OfflineTrackRecord> records) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, Object?> payload = <String, Object?>{
        for (final MapEntry<String, OfflineTrackRecord> e in records.entries)
          e.key: e.value.toJson(),
      };
      await prefs.setString(_storageKey, jsonEncode(payload));
    } catch (_) {
      // Ignorar errores de escritura aislados.
    }
  }

  Future<String?> getValidLocalAudioPath(String trackId) async {
    final Map<String, OfflineTrackRecord> index = await loadIndex();
    final OfflineTrackRecord? record = index[trackId];
    if (record == null || record.localAudioPath.isEmpty) return null;
    final File file = File(record.localAudioPath);
    if (await file.exists() && await file.length() > 0) {
      return record.localAudioPath;
    }
    return null;
  }

  Future<OfflineTrackRecord> downloadTrackAudio({
    required Dio dio,
    required DajovTrack track,
    required String audioUrl,
    Map<String, String> headers = const <String, String>{},
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final Directory dir = await _offlineDir();
    final String fileBase = _sanitizeFileName(track.id);
    final String finalPath = '${dir.path}${Platform.pathSeparator}$fileBase.m4a';
    final String tempPath = '$finalPath.part';

    final File tempFile = File(tempPath);
    if (await tempFile.exists()) {
      await tempFile.delete();
    }

    // Usa el micro-proxy local Range-chunked para evitar rechazos 403 en Android/Windows.
    final String proxiedUrl = await LocalStreamProxy.instance.registerUrl(
      audioUrl,
      headers: headers,
    );

    try {
      await dio.download(
        proxiedUrl,
        tempPath,
        cancelToken: cancelToken,
        deleteOnError: true,
        options: Options(
          receiveTimeout: const Duration(minutes: 4),
          sendTimeout: const Duration(seconds: 30),
        ),
        onReceiveProgress: (int received, int total) {
          if (total > 0 && onProgress != null) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        },
      );

      final File downloaded = File(tempPath);
      if (!await downloaded.exists() || await downloaded.length() <= 0) {
        throw StateError('El archivo descargado está vacío.');
      }

      final File targetFile = File(finalPath);
      if (await targetFile.exists()) {
        await targetFile.delete();
      }
      await downloaded.rename(finalPath);

      final int fileSize = await targetFile.length();
      final OfflineTrackRecord record = OfflineTrackRecord(
        track: track,
        localAudioPath: finalPath,
        fileSizeBytes: fileSize,
        downloadedAtMillis: DateTime.now().millisecondsSinceEpoch,
      );

      final Map<String, OfflineTrackRecord> current =
          Map<String, OfflineTrackRecord>.from(await loadIndex());
      current[track.id] = record;
      await _saveIndex(current);

      return record;
    } catch (_) {
      if (await tempFile.exists()) {
        await tempFile.delete().catchError((Object _) => tempFile);
      }
      rethrow;
    }
  }

  Future<void> deleteTrack(String trackId) async {
    final Map<String, OfflineTrackRecord> current =
        Map<String, OfflineTrackRecord>.from(await loadIndex());
    final OfflineTrackRecord? existing = current.remove(trackId);
    if (existing != null && existing.localAudioPath.isNotEmpty) {
      final File file = File(existing.localAudioPath);
      if (await file.exists()) {
        await file.delete().catchError((Object _) => file);
      }
    }
    await _saveIndex(current);
  }

  Future<void> clearAll() async {
    final Map<String, OfflineTrackRecord> current = await loadIndex();
    for (final OfflineTrackRecord record in current.values) {
      if (record.localAudioPath.isNotEmpty) {
        final File file = File(record.localAudioPath);
        if (await file.exists()) {
          await file.delete().catchError((Object _) => file);
        }
      }
    }
    await _saveIndex(const <String, OfflineTrackRecord>{});
  }
}
