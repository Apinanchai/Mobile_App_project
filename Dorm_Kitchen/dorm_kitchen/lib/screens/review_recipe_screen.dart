import 'dart:typed_data';
import 'saved_favorite_screen.dart';
import 'package:flutter/material.dart';
import 'page_width.dart';
import 'home_feed_screen.dart';
import 'user_profile_screen.dart';
import '../services/api.dart';
import 'user_avatar.dart';
import 'user_profile_store.dart';

class ReviewRecipeScreen extends StatelessWidget {
  final Map<String, dynamic> recipeData;
  final List<Map<String, String>> ingredients;
  final List<Map<String, String>> steps;

  const ReviewRecipeScreen({
    super.key,
    required this.recipeData,
    required this.ingredients,
    required this.steps,
  });

  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  String get recipeName => (recipeData['name'] ?? 'สูตรอาหารของฉัน').toString();

  String get description => (recipeData['description'] ?? '').toString();

  String get time => (recipeData['time'] ?? '0').toString();

  String get price => (recipeData['price'] ?? '0').toString();

  String get servings => (recipeData['servings'] ?? '1').toString();

  String get category => (recipeData['category'] ?? 'จานข้าว').toString();

  /// รูปอาหารที่ผู้ใช้เลือกไว้ในหน้าเพิ่มสูตร (null ถ้าไม่ได้ใส่รูป)
  Uint8List? get foodImage {
    final img = recipeData['image'];
    return img is Uint8List ? img : null;
  }

  List<String> get equipment {
    final selected = recipeData['equipment'];
    final result = <String>[];

    if (selected is List) {
      result.addAll(selected.map((e) => e.toString()));
    }

    final other = (recipeData['otherEquipment'] ?? '').toString().trim();

    if (other.isNotEmpty) {
      result.add(other);
    }

    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kFormPageMaxWidth),
          child: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(context),
                        const SizedBox(height: 25),
                        _buildProgress(),
                        const SizedBox(height: 22),
                        _buildNotice(),
                        const SizedBox(height: 20),
                        _buildFoodImage(),
                        const SizedBox(height: 18),
                        _buildTags(),
                        const SizedBox(height: 20),
                        Text(
                          recipeName,
                          style: const TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          description.isEmpty
                              ? 'สูตรอาหารแสนอร่อยของคุณ'
                              : description,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: secondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildInfo(),
                        const SizedBox(height: 20),
                        _buildAuthor(),
                        const SizedBox(height: 20),
                        const Divider(color: border),
                        const SizedBox(height: 18),
                        _buildIngredients(),
                        const SizedBox(height: 24),
                        _buildEquipment(),
                        const SizedBox(height: 25),
                        _buildSteps(),
                        const SizedBox(height: 22),
                        _buildTip(),
                        const SizedBox(height: 20),
                        _buildPublishButton(context),
                        const SizedBox(height: 12),
                        _buildBackButton(context),
                      ],
                    ),
                  ),
                ),
                _buildBottomNavigation(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        InkWell(
          onTap: () => Navigator.pop(context),
          child: const Icon(Icons.arrow_back, size: 25, color: textColor),
        ),
        const SizedBox(width: 15),
        // Expanded: จอแคบ/ฟอนต์ใหญ่ ให้ข้อความขึ้นบรรทัดใหม่แทนการล้นจอ
        const Expanded(
          child: Text(
            'พร้อมแชร์ความอร่อย?',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgress() {
    final labels = ['ข้อมูลเมนู', 'วัตถุดิบ / วิธีทำ', 'ตรวจสอบ'];

    return Row(
      children: List.generate(3, (index) {
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == 2 ? 0 : 7),
            child: Column(
              children: [
                Text(
                  labels[index],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: index == 2
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: index == 2 ? primary : secondary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE9DD),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primary, size: 22),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ตัวอย่างก่อนเผยแพร่',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'ตรวจชื่อ วัตถุดิบ และวิธีทำให้ครบ '
                  'สูตรจะเป็นสาธารณะและแสดงชื่อของคุณเป็นผู้เขียน',
                  style: TextStyle(fontSize: 12, height: 1.5, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodImage() {
    final photo = foodImage;
    if (photo != null) {
      return Container(
        width: double.infinity,
        height: 220,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: beige,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
      );
    }
    return Container(
      width: double.infinity,
      height: 220,
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: SizedBox(
          width: 270,
          height: 155,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // เงาใต้จาน
              Container(
                width: 265,
                height: 145,
                decoration: BoxDecoration(
                  color: const Color(0xFFDED5C4),
                  borderRadius: BorderRadius.circular(1000),
                ),
              ),

              // จานสีขาว
              Container(
                width: 265,
                height: 137,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(1000),
                ),
              ),

              // ขอบจานด้านใน
              Container(
                width: 205,
                height: 108,
                decoration: BoxDecoration(
                  color: const Color(0xFFF5E8CB),
                  borderRadius: BorderRadius.circular(1000),
                ),
              ),

              // พื้นที่อาหาร
              Container(
                width: 150,
                height: 85,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(1000),
                ),
              ),

              // ไข่
              Positioned(
                left: 80,
                top: 53,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF0B342),
                    shape: BoxShape.circle,
                  ),
                ),
              ),

              // เนื้อสัตว์
              Positioned(
                right: 60,
                top: 48,
                child: Transform.rotate(
                  angle: 0.25,
                  child: Container(
                    width: 47,
                    height: 60,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6AD7C),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              // ใบผัก
              const Positioned(
                right: 105,
                top: 25,
                child: Icon(Icons.eco, color: Color(0xFF6F8D63), size: 28),
              ),
              const Positioned(
                right: 90,
                top: 49,
                child: Icon(Icons.eco, color: Color(0xFF6F8D63), size: 25),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTags() {
    final tags = [...equipment, category];

    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: tags.map((tag) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: beige,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            tag,
            style: const TextStyle(
              fontSize: 11,
              color: secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 10),
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          _infoItem('เวลา', '$time นาที'),
          _infoItem('งบต่อที่', '฿$price'),
          _infoItem('สำหรับ', '$servings คน'),
        ],
      ),
    );
  }

  Widget _infoItem(String title, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(title, style: const TextStyle(fontSize: 11, color: secondary)),
          const SizedBox(height: 7),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthor() {
    final name = UserProfileStore.name;
    return Row(
      children: [
        // รูปโปรไฟล์จริงของผู้ใช้ที่ล็อกอิน (ถ้าไม่มีรูปจะแสดงตัวอักษรแรกของชื่อ)
        UserAvatar.me(
          size: 42,
          letter: name.isNotEmpty ? name[0] : '?',
          backgroundColor: beige,
          fontSize: 16,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$name • คุณ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'เพิ่งสมัครได้สักพัก · สูตรอาหารของฉัน',
                style: TextStyle(fontSize: 10, color: secondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildIngredients() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'วัตถุดิบ',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ),
            Text(
              'สำหรับ $servings ที่',
              style: const TextStyle(fontSize: 11, color: secondary),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(19),
          ),
          child: ingredients.isEmpty
              ? const Text('ยังไม่มีรายการวัตถุดิบ')
              : Column(
                  children: ingredients.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item['name'] ?? '',
                              style: const TextStyle(
                                fontSize: 13,
                                color: textColor,
                              ),
                            ),
                          ),
                          Text(
                            item['amount'] ?? '',
                            style: const TextStyle(
                              fontSize: 13,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildEquipment() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'อุปกรณ์ที่ใช้',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          equipment.isEmpty ? 'ไม่ได้ระบุอุปกรณ์' : equipment.join(' · '),
          style: const TextStyle(fontSize: 13, color: textColor),
        ),
      ],
    );
  }

  Widget _buildSteps() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ลงมือทำกัน',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(steps.length, (index) {
          final step = steps[index];

          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: beige,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        color: primary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step['title'] ?? '',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        step['description'] ?? '',
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.6,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTip() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE9DD),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: primary, size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ทิปเล็ก ๆ จากครัวเด็กหอ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'ไม่ใส่ทั้งเปลือกไข่ในไมโครเวฟ ใช้ชามที่ระบุว่าเข้าไมโครเวฟได้ และใช้ผ้าแห้งจับชามร้อน',
                  style: TextStyle(fontSize: 11, height: 1.5, color: textColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// POST /api/recipes แล้วอัปโหลดรูป (ถ้ามี) → กลับหน้าหลัก
  Future<void> _publish(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    // หน้าต่างรอระหว่างส่งข้อมูล
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: primary)),
    );

    final payload = RecipeMapper.toPayload(
      name: recipeName,
      description: description,
      time: time,
      price: price,
      servings: servings,
      category: category,
      equipment: [
        for (final e in (recipeData['equipment'] as List? ?? const [])) '$e',
      ],
      otherEquipment: (recipeData['otherEquipment'] ?? '').toString(),
      ingredients: ingredients,
      steps: steps,
    );

    String? imageError;
    try {
      final created = await RecipeApi.create(payload);
      final img = foodImage;
      final id = RecipeMapper.idOf(created);
      if (img != null && id != null) {
        try {
          await RecipeApi.uploadImage(id, img);
        } catch (e) {
          // สูตรถูกสร้างแล้ว แค่รูปไม่ผ่าน (เช่น ไม่ใช่ JPG/PNG)
          imageError = e is ApiException ? e.firstDetail : 'อัปโหลดรูปไม่สำเร็จ';
        }
      }
    } catch (e) {
      navigator.pop(); // ปิดหน้าต่างรอ
      messenger.showSnackBar(SnackBar(
        content: Text(e is ApiException ? e.firstDetail : 'เผยแพร่ไม่สำเร็จ กรุณาลองใหม่'),
      ));
      return;
    }

    navigator.pop(); // ปิดหน้าต่างรอ
    // กลับไปหน้าหลัก (จะโหลดรายการใหม่ เห็นสูตรนี้อยู่บนสุด)
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        settings: const RouteSettings(name: '/home'),
        builder: (context) => const HomeFeedScreen(),
      ),
      (route) => false,
    );
    messenger.showSnackBar(SnackBar(
      content: Text(imageError == null
          ? 'เผยแพร่สูตรอาหารแล้ว'
          : 'เผยแพร่สูตรแล้ว แต่$imageError'),
    ));
  }

  Widget _buildPublishButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 53,
      child: ElevatedButton.icon(
        onPressed: () {
          showDialog(
            context: context,
            builder: (dialogContext) {
              return AlertDialog(
                backgroundColor: const Color(
                  0xFFFAF6F0,
                ), // ปรับสีพื้นหลัง Dialog (ตัวอย่างใช้สีครีมโทนเดียวกับแอป)
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    20,
                  ), // ปรับความโค้งของขอบ Dialog
                ),
                title: const Text('เผยแพร่สูตรอาหาร'),
                content: const Text('ยืนยันการเผยแพร่สูตรอาหารนี้หรือไม่?'),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    child: const Text('ยกเลิก'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      // ปิดหน้าต่างยืนยัน แล้วส่งสูตรไปที่ backend
                      Navigator.pop(dialogContext);
                      _publish(context);
                    },

                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary, // ใช้สีหลักให้ปุ่มทึบเด่นชัด
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),

                    child: const Text('ยืนยัน'),
                  ),
                ],
              );
            },
          );
        },
        icon: const Icon(Icons.send_outlined, color: Colors.white),
        label: const Text(
          'เผยแพร่สูตรอาหาร',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: () => Navigator.pop(context),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: const Text(
          'กลับไปแก้ไข',
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context) {
    final List<Map<String, dynamic>> items = [
      {
        'icon': Icons.home_outlined,
        'activeIcon': Icons.home,
        'label': 'หน้าหลัก',
      },
      {
        'icon': Icons.bookmark_border,
        'activeIcon': Icons.bookmark,
        'label': 'บันทึก',
      },
      {
        'icon': Icons.add_circle_outline,
        'activeIcon': Icons.add_circle,
        'label': 'เพิ่มสูตร',
      },
      {
        'icon': Icons.person_outline,
        'activeIcon': Icons.person,
        'label': 'โปรไฟล์',
      },
    ];

    return Container(
      height: 60,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (index) {
            final bool active = index == 2; // แท็บเพิ่มสูตรเป็น active
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (active) return;

                  if (index == 0) {
                    Navigator.of(context).pushAndRemoveUntil(
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const HomeFeedScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                      (route) => false,
                    );
                  } else if (index == 1) {
                    // เชื่อมไปหน้าบันทึก
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const FavoritesScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 3) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const UserProfileScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 1),
                        content: Text(
                          'หน้า ${items[index]['label']} จะพัฒนาในขั้นตอนถัดไป',
                        ),
                      ),
                    );
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      active
                          ? items[index]['activeIcon']
                          : items[index]['icon'],
                      size: 23,
                      color: active ? primary : secondary,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index]['label'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        color: active ? primary : secondary,
                        fontWeight: active
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
