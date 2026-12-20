import 'dart:async';

import 'package:dajov/core/network/dio_provider.dart';
import 'package:dajov/core/update/app_update_installer.dart' as installer;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const String kDajovAppVersion = '1.0.26';
const String kDajovReleasesApiUrl =
    'https://api.github.com/repos/joyvert/Dajov/releases/latest';
const String kDajovReleasesPageUrl =
    'https://github.com/joyvert/Dajov/releases/latest';

@immutable
class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.title,
    required this.notes,
    required this.htmlUrl,
    this.androidApkUrl,
    this.windowsZipUrl,
  });

  final String version;
  final String tagName;
  final String title;
  final String notes;
  final String htmlUrl;
  final String? androidApkUrl;
  final String? windowsZipUrl;

  String? get downloadUrlForCurrentPlatform {
    if (kIsWeb) return null;
    if (defaultTargetPlatform == TargetPlatform.android) return androidApkUrl;
    if (defaultTargetPlatform == TargetPlatform.windows) return windowsZipUrl;
    return null;
  }

  String get assetFileNameForCurrentPlatform {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return 'Dajov-Windows-x64.zip';
    }
    return 'Dajov-Android.apk';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppReleaseInfo &&
        other.version == version &&
        other.tagName == tagName &&
        other.title == title &&
        other.notes == notes &&
        other.htmlUrl == htmlUrl &&
        other.androidApkUrl == androidApkUrl &&
        other.windowsZipUrl == windowsZipUrl;
  }

  @override
  int get hashCode => Object.hash(
        version,
        tagName,
        title,
        notes,
        htmlUrl,
        androidApkUrl,
        windowsZipUrl,
      );
}

@immutable
class AppUpdateState {
  const AppUpdateState({
    this.isChecking = false,
    this.isDownloading = false,
    this.downloadProgress = 0.0,
    this.hasUpdate = false,
    this.latestRelease,
    this.statusMessage,
    this.errorMessage,
  });

  final bool isChecking;
  final bool isDownloading;
  final double downloadProgress;
  final bool hasUpdate;
  final AppReleaseInfo? latestRelease;
  final String? statusMessage;
  final String? errorMessage;

  AppUpdateState copyWith({
    bool? isChecking,
    bool? isDownloading,
    double? downloadProgress,
    bool? hasUpdate,
    AppReleaseInfo? latestRelease,
    String? statusMessage,
    String? errorMessage,
    bool clearMessages = false,
  }) {
    return AppUpdateState(
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      hasUpdate: hasUpdate ?? this.hasUpdate,
      latestRelease: latestRelease ?? this.latestRelease,
      statusMessage:
          clearMessages ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearMessages ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUpdateState &&
        other.isChecking == isChecking &&
        other.isDownloading == isDownloading &&
        other.downloadProgress == downloadProgress &&
        other.hasUpdate == hasUpdate &&
        other.latestRelease == latestRelease &&
        other.statusMessage == statusMessage &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
        isChecking,
        isDownloading,
        downloadProgress,
        hasUpdate,
        latestRelease,
        statusMessage,
        errorMessage,
      );
}

class AppUpdateNotifier extends Notifier<AppUpdateState> {
  @override
  AppUpdateState build() {
    if (!kIsWeb) {
      Future<void>.microtask(() => checkForUpdates(silent: true));
    }
    return const AppUpdateState();
  }

  Future<void> checkForUpdates({bool silent = false}) async {
    if (state.isChecking || state.isDownloading) return;

    if (!silent) {
      state = state.copyWith(
        isChecking: true,
        clearMessages: true,
      );
    }

    try {
      final Response<dynamic> response = await ref.read(dioProvider).get<dynamic>(
        kDajovReleasesApiUrl,
        options: Options(
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      if (!ref.mounted) return;

      if (response.data is! Map<String, dynamic>) {
        if (!silent) {
          state = state.copyWith(
            isChecking: false,
            errorMessage: 'No se pudo leer la información de la última versión.',
          );
        }
        return;
      }

      final Map<String, dynamic> map = response.data as Map<String, dynamic>;
      final String rawTag = (map['tag_name'] as String?)?.trim() ?? '';
      final String cleanVersion = rawTag.replaceFirst(RegExp(r'^v'), '');
      final String title =
          (map['name'] as String?)?.trim() ?? 'Dajov $rawTag';
      final String notes = (map['body'] as String?)?.trim() ?? '';
      final String htmlUrl =
          (map['html_url'] as String?)?.trim() ?? kDajovReleasesPageUrl;

      String? apkUrl;
      String? windowsUrl;
      final Object? rawAssets = map['assets'];
      if (rawAssets is List<dynamic>) {
        for (final dynamic asset in rawAssets) {
          if (asset is! Map<String, dynamic>) continue;
          final String name =
              ((asset['name'] as String?) ?? '').toLowerCase();
          final String? url = asset['browser_download_url'] as String?;
          if (url == null || url.isEmpty) continue;
          if (name.endsWith('.apk')) {
            apkUrl = url;
          } else if (name.endsWith('.zip') && name.contains('windows')) {
            windowsUrl = url;
          }
        }
      }

      final AppReleaseInfo release = AppReleaseInfo(
        version: cleanVersion.isEmpty ? kDajovAppVersion : cleanVersion,
        tagName: rawTag.isEmpty ? 'v$kDajovAppVersion' : rawTag,
        title: title,
        notes: notes,
        htmlUrl: htmlUrl,
        androidApkUrl: apkUrl,
        windowsZipUrl: windowsUrl,
      );

      final bool isNewer = _isNewerVersion(release.version, kDajovAppVersion);
      state = state.copyWith(
        isChecking: false,
        hasUpdate: isNewer,
        latestRelease: release,
        statusMessage: silent
            ? null
            : (isNewer
                ? 'Nueva versión ${release.tagName} disponible.'
                : 'Ya tienes la última versión (v$kDajovAppVersion).'),
      );
    } on DioException catch (e) {
      if (!ref.mounted || silent) return;
      final int? statusCode = e.response?.statusCode;
      state = state.copyWith(
        isChecking: false,
        statusMessage: statusCode == 404
            ? 'Ya tienes la versión más reciente (v$kDajovAppVersion).'
            : null,
        errorMessage: statusCode == 404
            ? null
            : 'No se pudo conectar para buscar actualizaciones.',
      );
    } catch (_) {
      if (!ref.mounted || silent) return;
      state = state.copyWith(
        isChecking: false,
        errorMessage: 'No se pudo comprobar si hay actualizaciones.',
      );
    }
  }

  Future<void> downloadAndInstallUpdate() async {
    final AppReleaseInfo? release = state.latestRelease;
    final String? url = release?.downloadUrlForCurrentPlatform;

    if (kIsWeb) {
      state = state.copyWith(
        statusMessage:
            'En Web no necesitas descargar nada: recarga la página con Ctrl + Shift + R.',
      );
      return;
    }

    if (release == null || url == null || url.isEmpty) {
      state = state.copyWith(
        errorMessage:
            'El paquete de actualización para este dispositivo aún se está publicando. Intenta en unos minutos.',
      );
      return;
    }

    state = state.copyWith(
      isDownloading: true,
      downloadProgress: 0.0,
      clearMessages: true,
    );

    try {
      final String result = await installer.downloadAndInstall(
        dio: ref.read(dioProvider),
        downloadUrl: url,
        fileName: release.assetFileNameForCurrentPlatform,
        onProgress: (double progress) {
          if (!ref.mounted) return;
          if ((progress - state.downloadProgress).abs() >= 0.02 ||
              progress >= 1.0) {
            state = state.copyWith(downloadProgress: progress);
          }
        },
      );

      if (!ref.mounted) return;

      if (result == 'permission_required') {
        state = state.copyWith(
          isDownloading: false,
          downloadProgress: 1.0,
          statusMessage:
              'Activa el permiso "Instalar apps desconocidas" para Dajov y vuelve a tocar "Descargar e instalar".',
        );
      } else if (result == 'restarting') {
        state = state.copyWith(
          isDownloading: false,
          downloadProgress: 1.0,
          statusMessage: 'Aplicando actualización y reiniciando Dajov...',
        );
      } else if (result == 'started') {
        state = state.copyWith(
          isDownloading: false,
          downloadProgress: 1.0,
          statusMessage:
              'Instalador abierto. Confirma "Actualizar" en pantalla para finalizar.',
        );
      } else {
        state = state.copyWith(
          isDownloading: false,
          errorMessage: 'Este dispositivo no soporta auto-instalación.',
        );
      }
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isDownloading: false,
        errorMessage:
            'No se pudo descargar la actualización. Verifica tu conexión e inténtalo de nuevo.',
      );
    }
  }

  static bool _isNewerVersion(String remote, String local) {
    final List<int> r = _parseSemver(remote);
    final List<int> l = _parseSemver(local);
    for (int i = 0; i < 3; i++) {
      if (r[i] > l[i]) return true;
      if (r[i] < l[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemver(String raw) {
    final String core = raw.split('+').first.split('-').first.trim();
    final List<String> parts = core.split('.');
    return List<int>.generate(3, (int i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i].trim()) ?? 0;
    });
  }
}

final NotifierProvider<AppUpdateNotifier, AppUpdateState> appUpdateProvider =
    NotifierProvider<AppUpdateNotifier, AppUpdateState>(
  AppUpdateNotifier.new,
);
