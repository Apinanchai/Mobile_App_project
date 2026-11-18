import '../screens/recipe_content.dart';
import 'lookups.dart';

/// แปลงสูตรอาหารระหว่าง JSON ของ backend กับ Map ที่หน้าจอในแอปใช้อยู่เดิม
///
/// หน้าจอเดิมใช้ `Map<String, String>` คีย์แบบนี้: name, time ("10 นาที"),
/// price ("฿35"), equipment, author, category ... เลยแปลงตรงนี้ที่เดียว
/// ไม่ต้องไล่แก้ทุกหน้า และเพิ่มคีย์ใหม่ เช่น id, isOwner, imageUrl
class RecipeMapper {
  RecipeMapper._();

  static const _months = [
    'ม.ค.', 'ก.พ.', 'มี.ค.', 'เม.ย.', 'พ.ค.', 'มิ.ย.',
    'ก.ค.', 'ส.ค.', 'ก.ย.', 'ต.ค.', 'พ.ย.', 'ธ.ค.',
  ];

  /// "2026-10-28T05:00:00.000Z" → "28 ต.ค. 2569"
  static String thaiDate(String? iso) {
    final d = iso == null ? null : DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '-';
    return '${d.day} ${_months[d.month - 1]} ${d.year + 543}';
  }

  static String _num(dynamic v) {
    if (v == null) return '0';
    final n = v is num ? v : num.tryParse('$v') ?? 0;
    return n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  }

  /// JSON สูตร 1 รายการจาก API → Map ที่หน้าจอใช้
  static Map<String, String> toMap(Map<String, dynamic> j) {
    final author = (j['author'] as Map?) ?? const {};
    final category = (j['category'] as Map?) ?? const {};
    final equipment = [
      for (final e in (j['equipment'] as List? ?? const [])) '${(e as Map)['name']}',
    ];
    final other = (j['otherEquipment'] ?? '').toString().trim();

    final m = <String, String>{
      'id': '${j['id']}',
      'name': '${j['title'] ?? ''}',
      'description': '${j['description'] ?? ''}',
      'time': '${_num(j['cookTimeMin'])} นาที',
      'price': '฿${_num(j['costBaht'])}',
      'servings': _num(j['servings'] ?? 1),
      'category': '${category['name'] ?? ''}',
      'categoryId': '${category['id'] ?? ''}',
      'equipment': equipment.isEmpty ? '-' : equipment.join(' · '),
      'otherEquipment': other,
      'author': '${author['displayName'] ?? author['username'] ?? ''}',
      'authorId': '${author['id'] ?? ''}',
      'authorUsername': '${author['username'] ?? ''}',
      'authorAvatarUrl': '${author['avatarUrl'] ?? ''}',
      'authorEmail': '${author['email'] ?? ''}', // มีเฉพาะ API ของ admin
      'authorRole': '${author['role'] ?? 'user'}'.toUpperCase(),
      'isOwner': '${j['isOwner'] == true}',
      'isFavorite': '${j['isFavorite'] == true}',
      'isLiked': '${j['isLiked'] == true}',
      'likeCount': '${j['likeCount'] ?? 0}',
      'commentCount': '${j['commentCount'] ?? 0}',
      'isEasy': '${j['isEasy'] == true}',
      'imageUrl': '${j['imageUrl'] ?? ''}',
      'addedDate': thaiDate(j['createdAt'] as String?),
      'createdAt': '${j['createdAt'] ?? ''}',
      'tip': '${j['tip'] ?? ''}',
      // อุปกรณ์ทั้งหมด (รวมอุปกรณ์อื่น ๆ) ใช้แสดงแท็กในหน้ารายละเอียด
      RecipeContent.equipmentKey: RecipeContent.encode([
        ...equipment,
        if (other.isNotEmpty) other,
      ]),
    };

    // วัตถุดิบ/ขั้นตอน มีเฉพาะตอนดึงสูตรเดียว (GET /recipes/:id)
    if (j['ingredients'] is List) {
      m[RecipeContent.ingredientsKey] = RecipeContent.encode([
        for (final i in j['ingredients'] as List)
          {'name': '${i['name']}', 'amount': '${i['amount']}'},
      ]);
    }
    if (j['steps'] is List) {
      m[RecipeContent.stepsKey] = RecipeContent.encode([
        for (final s in j['steps'] as List)
          {'title': '${s['title']}', 'description': '${s['instruction']}'},
      ]);
    }
    return m;
  }

  static List<Map<String, String>> toMaps(dynamic list) => [
        for (final j in (list as List? ?? const []))
          toMap(j as Map<String, dynamic>),
      ];

  static int? idOf(Map? r) => int.tryParse('${r?['id'] ?? ''}');

  static bool isTrue(Map? r, String key) => '${r?[key]}' == 'true';

  static int intOf(Map? r, String key) =>
      int.tryParse('${r?[key] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  /// ข้อมูลจากฟอร์มเพิ่ม/แก้ไขสูตร → body ของ POST/PUT /api/recipes
  ///
  /// - time / price รับได้ทั้ง "10" และ "10 นาที" / "฿35"
  /// - อุปกรณ์ที่ตรงกับรายการของระบบ → equipmentIds
  ///   ที่เหลือ (เช่น "ชาม, ส้อม") → otherEquipment
  /// - ขั้นตอนในแอปใช้คีย์ description แต่ API ใช้ instruction
  static Map<String, dynamic> toPayload({
    required String name,
    String description = '',
    required String time,
    required String price,
    String servings = '1',
    required String category,
    required List<String> equipment,
    String otherEquipment = '',
    required List<Map<String, String>> ingredients,
    required List<Map<String, String>> steps,
  }) {
    final ids = <int>{};
    final others = <String>[];
    void addEquipment(String raw) {
      for (final part in raw.split(RegExp(r'\s*[,·]\s*'))) {
        final p = part.trim();
        if (p.isEmpty) continue;
        final id = Lookups.equipmentId(p);
        if (id != null) {
          ids.add(id);
        } else if (!others.contains(p)) {
          others.add(p);
        }
      }
    }

    equipment.forEach(addEquipment);
    addEquipment(otherEquipment);

    int digits(String s, int fallback) =>
        int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? fallback;

    return {
      'title': name.trim(),
      'description': description.trim(),
      'cookTimeMin': digits(time, 0),
      'costBaht': num.tryParse(price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0,
      'servings': digits(servings, 1),
      'categoryId': Lookups.categoryId(category) ?? 1,
      'equipmentIds': ids.toList(),
      'otherEquipment': others.join(', '),
      'ingredients': [
        for (final i in ingredients)
          {'name': (i['name'] ?? '').trim(), 'amount': (i['amount'] ?? '').trim()},
      ],
      'steps': [
        for (final s in steps)
          {
            'title': (s['title'] ?? '').trim(),
            'instruction': (s['description'] ?? s['instruction'] ?? '').trim(),
          },
      ],
    };
  }
}
