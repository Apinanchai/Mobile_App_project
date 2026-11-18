import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// ที่อยู่ของ backend
///
/// - Android emulator: http://10.0.2.2:3000/api (ค่าเริ่มต้น)
/// - Chrome / Windows: http://localhost:3000/api (ค่าเริ่มต้น)
/// - มือถือจริง: รันด้วย
///   `flutter run --dart-define=API_URL=http://192.168.1.10:3000/api`
///   (ใช้ IP ของคอมที่รัน backend ในวง Wi-Fi เดียวกัน)
class ApiConfig {
  ApiConfig._();

  static const String _fromDefine = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_fromDefine.isNotEmpty) return _fromDefine;
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return android ? 'http://10.0.2.2:3000/api' : 'http://localhost:3000/api';
  }

  static const Duration timeout = Duration(seconds: 15);
}

/// error ที่ backend ส่งกลับมา: { error: { code, message, details } }
/// `message` เป็นภาษาไทย แสดงให้ผู้ใช้ดูได้เลย
class ApiException implements Exception {
  final int status; // 0 = ต่อ server ไม่ได้
  final String code;
  final String message;
  final Map<String, String> details;

  const ApiException(
    this.status,
    this.code,
    this.message, [
    this.details = const {},
  ]);

  const ApiException.network(String message)
      : this(0, 'NETWORK_ERROR', message);

  bool get isNetwork => status == 0;

  /// ข้อความแรกของ field ที่ผิด (ถ้ามี) ไม่งั้นใช้ message รวม
  String get firstDetail => details.isEmpty ? message : details.values.first;

  @override
  String toString() => message;
}

/// ตัวกลางเรียก REST API — แนบ token ให้อัตโนมัติ และแปลง error เป็น [ApiException]
class ApiClient {
  ApiClient._();

  static String? token;

  /// เรียกเมื่อ token ใช้ไม่ได้แล้ว (401) — main.dart ตั้งให้พากลับหน้า Welcome
  static void Function()? onUnauthorized;

  static http.Client _client = http.Client();

  /// ใช้ใน test เพื่อแทน server จริงด้วย MockClient
  static set client(http.Client c) => _client = c;

  static Uri uri(String path, [Map<String, Object?>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v == null) return;
      final s = v is Iterable ? v.join(',') : v.toString();
      if (s.isNotEmpty) q[k] = s;
    });
    return Uri.parse('${ApiConfig.baseUrl}$path')
        .replace(queryParameters: q.isEmpty ? null : q);
  }

  static Map<String, String> _headers({bool json = true}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json; charset=utf-8',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<dynamic> get(String path, {Map<String, Object?>? query}) =>
      _send('GET', path, query: query);

  static Future<dynamic> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  static Future<dynamic> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  static Future<dynamic> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  static Future<dynamic> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
  }) async {
    final request = http.Request(method, uri(path, query))
      ..headers.addAll(_headers());
    if (body != null) request.body = jsonEncode(body);
    return _run(request);
  }

  /// อัปโหลดรูป (multipart) — backend รับเฉพาะ JPG/PNG ไม่เกิน 5 MB ในฟิลด์ "image"
  static Future<dynamic> upload(
    String path,
    Uint8List bytes, {
    String field = 'image',
    String filename = 'image.jpg',
  }) {
    final request = http.MultipartRequest('POST', uri(path))
      ..headers.addAll(_headers(json: false))
      ..files.add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
    return _run(request);
  }

  static Future<dynamic> _run(http.BaseRequest request) async {
    final http.Response res;
    try {
      final streamed = await _client.send(request).timeout(ApiConfig.timeout);
      res = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException.network(
        'เซิร์ฟเวอร์ตอบช้าเกินไป กรุณาลองใหม่อีกครั้ง',
      );
    } catch (_) {
      throw const ApiException.network(
        'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ ตรวจสอบว่าเปิด backend (npm run dev) แล้ว',
      );
    }
    return _decode(res);
  }

  static dynamic _decode(http.Response res) {
    if (res.statusCode == 204 || res.bodyBytes.isEmpty) {
      if (res.statusCode < 300) return null;
    }
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      body = null;
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    final err = body is Map ? body['error'] : null;
    final details = <String, String>{};
    if (err is Map && err['details'] is Map) {
      (err['details'] as Map).forEach((k, v) => details['$k'] = '$v');
    }
    final e = ApiException(
      res.statusCode,
      err is Map ? '${err['code']}' : 'HTTP_${res.statusCode}',
      err is Map ? '${err['message']}' : 'เกิดข้อผิดพลาด (${res.statusCode})',
      details,
    );
    // token หมดอายุ / ถูกออกจากระบบ → ให้แอปพาไปหน้าแรก
    // (ยกเว้นตอน login ผิด ซึ่งก็เป็น 401 เหมือนกันแต่ยังไม่มี token)
    if (res.statusCode == 401 && token != null) {
      token = null;
      onUnauthorized?.call();
    }
    throw e;
  }
}
