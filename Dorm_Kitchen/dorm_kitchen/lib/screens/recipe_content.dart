import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// ตัวช่วยเก็บ/อ่านวัตถุดิบ ขั้นตอน และอุปกรณ์ของสูตร
/// เก็บเป็นข้อความ JSON ใน Map ของสูตร จึงไม่ต้องแก้ชนิดข้อมูลของ
/// PublishedRecipeStore / FavoriteStore ที่คนอื่นเขียนไว้
class RecipeContent {
  RecipeContent._();

  static const String ingredientsKey = 'ingredientsJson';
  static const String stepsKey = 'stepsJson';
  static const String equipmentKey = 'equipmentJson';

  /// รูปอาหาร เก็บเป็นข้อความ base64 ใน Map ของสูตร (ไม่ต้องแก้ชนิดข้อมูลของ store)
  static const String imageKey = 'imageBase64';

  // แคชผลถอดรหัส กันไม่ให้ decode base64 ซ้ำทุกครั้งที่ widget rebuild
  static final Map<String, Uint8List> _imageCache = {};

  /// ดึงรูปอาหารของสูตร (null ถ้าไม่มีรูป)
  static Uint8List? imageBytes(Map? r) {
    final raw = r?[imageKey];
    if (raw is! String || raw.isEmpty) return null;
    final cached = _imageCache[raw];
    if (cached != null) return cached;
    try {
      final bytes = base64Decode(raw);
      _imageCache[raw] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static String encodeImage(Uint8List bytes) => base64Encode(bytes);

  /// URL รูปจาก backend (คีย์ imageUrl) — null ถ้าไม่มี
  static String? imageUrl(Map? r) {
    final u = r?['imageUrl'];
    return (u is String && u.isNotEmpty) ? u : null;
  }

  /// สูตรนี้มีรูปไหม (รูปจาก backend หรือรูปที่เพิ่งเลือกในเครื่อง)
  static bool hasImage(Map? r) => imageUrl(r) != null || imageBytes(r) != null;

  /// วิดเจ็ตรูปอาหาร ใช้แทน Image.memory(RecipeContent.imageBytes(r)!)
  static Widget image(Map? r, {BoxFit fit = BoxFit.cover, double? width, double? height}) {
    final bytes = imageBytes(r);
    if (bytes != null) {
      return Image.memory(bytes, fit: fit, width: width, height: height, gaplessPlayback: true);
    }
    return Image.network(
      imageUrl(r) ?? '',
      fit: fit,
      width: width,
      height: height,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const ColoredBox(
        color: Color(0xFFF0EAE1),
        child: Center(child: Icon(Icons.restaurant, color: Color(0xFF81776D))),
      ),
    );
  }

  /// สูตรนี้มีเนื้อหาที่ผู้ใช้เขียนเองหรือไม่ (ไม่ใช่เมนูตัวอย่าง)
  static bool hasCustom(Map? r) =>
      r != null && (r[ingredientsKey] != null || r[stepsKey] != null);

  static dynamic _decode(Map? r, String key) {
    final raw = r?[key];
    if (raw is! String || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static List<Map<String, String>> _maps(Map? r, String key) {
    final decoded = _decode(r, key);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map<Map<String, String>>(
          (e) => {for (final en in e.entries) '${en.key}': '${en.value}'},
        )
        .toList();
  }

  static List<Map<String, String>> ingredients(Map? r) =>
      _maps(r, ingredientsKey);

  static List<Map<String, String>> steps(Map? r) => _maps(r, stepsKey);

  static List<String> equipmentList(Map? r) {
    final decoded = _decode(r, equipmentKey);
    if (decoded is! List) return [];
    return decoded.map((e) => e.toString()).toList();
  }

  static String encode(Object? value) => jsonEncode(value);

  /// วันที่ปัจจุบันแบบไทย เช่น 30 ต.ค. 2569
  static String today() {
    const months = [
      'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
      'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
    ];
    final d = DateTime.now();
    return '${d.day} ${months[d.month - 1]} ${d.year + 543}';
  }
}
