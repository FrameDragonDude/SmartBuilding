import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'interceptor.dart';

class ApiClient {
  late final Dio dio;

  // Máy thật: IP Wi‑Fi của PC (không dùng 10.0.2.2 — chỉ cho emulator).
  // Đổi IP nếu Wi‑Fi đổi: flutter run --dart-define=API_HOST=192.168.x.x
  // Emulator: flutter run --dart-define=API_HOST=10.0.2.2
  static String get baseUrl {
    const host = String.fromEnvironment(
      'API_HOST',
      defaultValue: '192.168.102.22',
    );
    if (kIsWeb) {
      return 'http://localhost:5169/api';
    }
    return 'http://$host:5169/api';
  }

  ApiClient() {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.addAll([AuthorizationInterceptor(), LoggerInterceptor()]);
  }
}
