import 'package:flutter/foundation.dart';

import '../services/api.dart';

/// สูตรที่บันทึกไว้ (บุ๊กมาร์ก) — เก็บที่ backend: GET/PUT/DELETE /api/favorites
///
/// หน้าจอยังเรียก isSaved / toggle / remove ได้เหมือนเดิม
/// ตัวรายการใน [items] อัปเดตทันที (optimistic) แล้วค่อยส่งไป server
class FavoriteStore {
  FavoriteStore._();

  static final ValueNotifier<List<Map<String, dynamic>>> items =
      ValueNotifier([]);

  /// โหลดจาก server แล้วหรือยัง (ยังไม่โหลด → ใช้ค่า isFavorite ที่มากับสูตร)
  static bool _loaded = false;

  // คงชื่อเดิมไว้ เผื่อมีไฟล์อื่นเรียกใช้
  static List<Map<String, dynamic>> get favoriteRecipes => items.value;

  static String _id(Map r) => (r['id'] ?? r['name']).toString();

  /// GET /api/favorites
  static Future<void> load() async {
    final list = await FavoriteApi.list();
    items.value = [for (final r in list) Map<String, dynamic>.from(r)];
    _loaded = true;
  }

  static void clear() {
    items.value = [];
    _loaded = false;
  }

  static bool isSaved(Map r) {
    if (_loaded) return items.value.any((e) => _id(e) == _id(r));
    return '${r['isFavorite']}' == 'true';
  }

  /// กดครั้งแรก = บันทึก กดซ้ำ = นำออก
  static Future<void> toggle(Map<String, dynamic> r) async {
    final saved = isSaved(r);
    final before = items.value;
    final list = List<Map<String, dynamic>>.from(before);
    if (saved) {
      list.removeWhere((e) => _id(e) == _id(r));
    } else {
      list.insert(0, Map<String, dynamic>.from(r)..['isFavorite'] = 'true');
    }
    items.value = list;
    r['isFavorite'] = '${!saved}';
    _loaded = true;

    final id = RecipeMapper.idOf(r);
    if (id == null) return;
    try {
      if (saved) {
        await FavoriteApi.remove(id);
      } else {
        await FavoriteApi.add(id);
      }
    } catch (e) {
      items.value = before; // ส่งไม่สำเร็จ → คืนค่าเดิม
      r['isFavorite'] = '$saved';
      rethrow;
    }
  }

  static Future<void> remove(Map r) async {
    final before = items.value;
    items.value = items.value.where((e) => _id(e) != _id(r)).toList();
    final id = RecipeMapper.idOf(r);
    if (id == null) return;
    try {
      await FavoriteApi.remove(id);
    } catch (e) {
      items.value = before;
      rethrow;
    }
  }

  /// เอาออกจากรายการในเครื่องอย่างเดียว (เช่น สูตรถูกลบไปแล้ว)
  static void forget(Map r) {
    items.value = items.value.where((e) => _id(e) != _id(r)).toList();
  }

  // ใช้ตอนแก้ไขสูตร เพื่อให้ฉบับที่บันทึกไว้อัปเดตตาม
  static void updateIfSaved(Map<String, dynamic> r) {
    items.value = [
      for (final e in items.value)
        if (_id(e) == _id(r)) Map<String, dynamic>.from(r) else e,
    ];
  }
}
