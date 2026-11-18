import 'api_client.dart';

class LookupItem {
  final int id;
  final String code;
  final String name;
  const LookupItem(this.id, this.code, this.name);

  factory LookupItem.fromJson(Map<String, dynamic> j) => LookupItem(
        (j['id'] as num).toInt(),
        (j['code'] ?? '').toString(),
        (j['name'] ?? '').toString(),
      );
}

/// ประเภทอาหาร + อุปกรณ์ จาก GET /api/lookups
///
/// แต่ละหน้าในแอปเรียกชื่อไม่เหมือนกัน (เช่น "เส้น" / "อาหารเส้น",
/// "ไม่ใช้อุปกรณ์ร้อน" / "ไม่ใช้ความร้อน") จึงมีตาราง alias ให้แปลงชื่อ → id
class Lookups {
  Lookups._();

  // ค่าเริ่มต้นตรงกับ seed ของ backend (ใช้ได้แม้ยังโหลดไม่เสร็จ)
  static List<LookupItem> categories = const [
    LookupItem(1, 'rice', 'จานข้าว'),
    LookupItem(2, 'noodles', 'เส้น'),
    LookupItem(3, 'snack', 'ของว่าง'),
    LookupItem(4, 'drink', 'เครื่องดื่ม'),
  ];

  static List<LookupItem> equipment = const [
    LookupItem(1, 'microwave', 'ไมโครเวฟ'),
    LookupItem(2, 'rice_cooker', 'หม้อหุงข้าว'),
    LookupItem(3, 'electric_pot', 'หม้อไฟฟ้า'),
    LookupItem(4, 'no_heat', 'ไม่ใช้ความร้อน'),
    LookupItem(5, 'pan', 'กระทะ'),
  ];

  static const Map<String, String> _categoryAlias = {
    'อาหารเส้น': 'noodles',
    'เส้น': 'noodles',
    'จานข้าว': 'rice',
    'ข้าว': 'rice',
    'ของว่าง': 'snack',
    'เครื่องดื่ม': 'drink',
  };

  static const Map<String, String> _equipmentAlias = {
    'ไมโครเวฟ': 'microwave',
    'หม้อหุงข้าว': 'rice_cooker',
    'หม้อไฟฟ้า': 'electric_pot',
    'ไม่ใช้ความร้อน': 'no_heat',
    'ไม่ใช้อุปกรณ์ร้อน': 'no_heat',
    'กระทะ': 'pan',
  };

  static Future<void> load() async {
    final res = await ApiClient.get('/lookups');
    final data = res['data'] as Map<String, dynamic>;
    categories = [
      for (final c in data['categories'] as List)
        LookupItem.fromJson(c as Map<String, dynamic>),
    ];
    equipment = [
      for (final e in data['equipment'] as List)
        LookupItem.fromJson(e as Map<String, dynamic>),
    ];
  }

  static int? categoryId(String? name) {
    if (name == null) return null;
    final n = name.trim();
    final code = _categoryAlias[n];
    for (final c in categories) {
      if (c.name == n || c.code == code) return c.id;
    }
    return null;
  }

  static int? equipmentId(String? name) {
    if (name == null) return null;
    final n = name.trim();
    final code = _equipmentAlias[n];
    for (final e in equipment) {
      if (e.name == n || e.code == code) return e.id;
    }
    return null;
  }

  static List<String> get equipmentNames => [for (final e in equipment) e.name];
  static List<String> get categoryNames => [for (final c in categories) c.name];
}
