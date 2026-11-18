import 'dart:typed_data';

import '../services/session.dart';

/// ข้อมูลของบัญชีที่ล็อกอินอยู่ (ดึงจาก [Session] ซึ่งได้มาจาก backend)
///
/// หน้าจอเดิมยังเรียก `UserProfileStore.name / email / bio` ได้เหมือนเดิม
/// การแก้ไขชื่อ/bio/รูป ให้เรียกผ่าน `ProfileApi` ใน services/api.dart
class UserProfileStore {
  UserProfileStore._();

  static String get name => Session.user?.displayName ?? '';
  static String get email => Session.user?.email ?? '';
  static String get username => Session.user?.username ?? '';
  static String get bio => Session.user?.bio ?? '';
  static String? get avatarUrl => Session.user?.avatarUrl;
  static int? get id => Session.user?.id;
  static bool get isAdmin => Session.isAdmin;

  /// รูปที่เพิ่งเลือกในเครื่อง (ใช้แสดงทันทีระหว่างรออัปโหลด) — ปกติเป็น null
  static Uint8List? avatarBytes;
}
