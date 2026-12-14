import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<Dio> dioProvider = Provider<Dio>((Ref ref) {
  final Dio dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      sendTimeout: kIsWeb ? null : const Duration(seconds: 10),
      headers: <String, Object?>{
        'Accept': 'application/json',
        if (!kIsWeb) 'User-Agent': 'DajovPlayer/1.0 (Flutter; CrossPlatform)',
      },
    ),
  );
  ref.onDispose(dio.close);
  return dio;
});
