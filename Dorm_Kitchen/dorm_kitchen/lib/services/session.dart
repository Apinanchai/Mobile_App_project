import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'lookups.dart';

/// ผู้ใช้จาก backend (`user` ใน /auth/login, /auth/me, /profile)
class AppUser {
  final int id;
  final String username;
  final String email;
  final String displayName;
  final String bio;
  final String? avatarUrl;
  final String role; // 'user' | 'admin'

  const AppUser({
    required this.id,
    required this.username,
    required this.email,
    required this.displayName,
    this.bio = '',
    this.avatarUrl,
    this.role = 'user',
  });

  bool get isAdmin => role == 'admin';

  /// ตัวอักษรแรกของชื่อ ใช้ในวงกลมอวาตาร์
  String get letter => displayName.isNotEmpty ? displayName[0] : '?';

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: (j['id'] as num).toInt(),
        username: (j['username'] ?? '').toString(),
        email: (j['email'] ?? '').toString(),
        displayName: (j['displayName'] ?? j['username'] ?? '').toString(),
        bio: (j['bio'] ?? '').toString(),
        avatarUrl: j['avatarUrl'] as String?,
        role: (j['role'] ?? 'user').toString(),
      );
}

/// ผู้ใช้ที่ล็อกอินอยู่ + token (เก็บในหน่วยความจำ ปิดแอปแล้วต้องล็อกอินใหม่)
class Session {
  Session._();

  /// หน้าจอที่ต้องอัปเดตตามชื่อ/รูปของเรา ฟังค่านี้ได้
  static final ValueNotifier<AppUser?> current = ValueNotifier<AppUser?>(null);

  static AppUser? get user => current.value;
  static bool get isLoggedIn => user != null && ApiClient.token != null;
  static bool get isAdmin => user?.isAdmin ?? false;
  static int? get userId => user?.id;

  static void _start(Map<String, dynamic> data) {
    ApiClient.token = data['token'] as String;
    current.value = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    // โหลดประเภท/อุปกรณ์ไว้ก่อน (ไม่ต้องรอ)
    Lookups.load().catchError((_) {});
  }

  /// POST /api/auth/login — ใช้อีเมลหรือ username ก็ได้
  static Future<AppUser> login(String identifier, String password) async {
    final res = await ApiClient.post(
      '/auth/login',
      body: {'identifier': identifier.trim(), 'password': password},
    );
    _start(res['data'] as Map<String, dynamic>);
    return user!;
  }

  /// POST /api/auth/register — ไม่ส่ง username ระบบจะสร้างจากอีเมลให้
  /// สมัครแล้ว**ยังไม่เข้าสู่ระบบ** ผู้ใช้ต้องไป login เองที่หน้า Login
  static Future<AppUser> register({
    required String displayName,
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final res = await ApiClient.post('/auth/register', body: {
      'displayName': displayName.trim(),
      'email': email.trim(),
      'password': password,
      'confirmPassword': confirmPassword,
    });
    final data = res['data'] as Map<String, dynamic>;
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  /// อัปเดตข้อมูลเราหลังแก้โปรไฟล์ / เปลี่ยนรูป
  static void updateUser(Map<String, dynamic> userJson) {
    current.value = AppUser.fromJson(userJson);
  }

  /// POST /api/auth/logout — token เดิมใช้ไม่ได้อีก
  static Future<void> logout() async {
    try {
      if (ApiClient.token != null) await ApiClient.post('/auth/logout');
    } catch (_) {
      // ออกจากระบบฝั่งแอปต่อได้เลย แม้ต่อ server ไม่ได้
    }
    clear();
  }

  static void clear() {
    ApiClient.token = null;
    current.value = null;
  }
}
