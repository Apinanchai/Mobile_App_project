import 'package:flutter/material.dart';
import 'home_feed_screen.dart';
import 'saved_favorite_screen.dart';
import 'add_recipe_screen.dart';
import 'user_profile_screen.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex; // 0 หน้าหลัก, 1 บันทึก, 2 เพิ่มสูตร, 3 โปรไฟล์

  const AppBottomNav({super.key, required this.currentIndex});

  static const Color primary = Color(0xFFC65A2B);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);

  static const List<Map<String, dynamic>> _items = [
    {'icon': Icons.home_outlined, 'active': Icons.home, 'label': 'หน้าหลัก'},
    {'icon': Icons.bookmark_border, 'active': Icons.bookmark, 'label': 'บันทึก'},
    {'icon': Icons.add_circle_outline, 'active': Icons.add_circle, 'label': 'เพิ่มสูตร'},
    {'icon': Icons.person_outline, 'active': Icons.person, 'label': 'โปรไฟล์'},
  ];

  /// ชื่อ route ของแต่ละแท็บ (ใช้เป็น URL บนเว็บ)
  static const List<String> _routeNames = ['/home', '/favorites', '/add-recipe', '/profile'];

  Widget _pageFor(int index) {
    switch (index) {
      case 0:
        return const HomeFeedScreen(); 
      case 1:
        return const FavoritesScreen();
      case 2:
        return const AddRecipeScreen();
      default:
        return const UserProfileScreen();
    }
  }

  void _go(BuildContext context, int index) {
    // อยู่แท็บนี้อยู่แล้วและเป็นหน้าแรกสุด ไม่ต้องทำอะไร
    if (index == currentIndex && !Navigator.of(context).canPop()) return;

    // ล้างหน้าเก่าทั้งหมดแล้วไปหน้าปลายทางทันที (แบบสลับแท็บ ไม่มีแอนิเมชัน)
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        settings: RouteSettings(name: _routeNames[index]),
        pageBuilder: (_, __, ___) => _pageFor(index),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(_items.length, (index) {
            final selected = index == currentIndex;
            final item = _items[index];

            return Expanded(
              child: InkWell(
                onTap: () => _go(context, index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        (selected ? item['active'] : item['icon']) as IconData,
                        size: 26,
                        color: selected ? primary : secondary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item['label'] as String,
                        style: TextStyle(
                          fontSize: 12,
                          color: selected ? primary : secondary,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}