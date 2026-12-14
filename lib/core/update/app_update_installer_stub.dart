import 'package:dio/dio.dart';

Future<String> downloadAndInstall({
  required Dio dio,
  required String downloadUrl,
  required String fileName,
  required void Function(double progress) onProgress,
}) async {
  return 'web_unsupported';
}
