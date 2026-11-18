import 'recipe_content.dart';
import 'recipe_social_actions.dart';
import 'user_profile_screen.dart';
import 'user_profile_store.dart';
import 'user_avatar.dart';
import 'package:flutter/material.dart';
import 'add_recipe_screen.dart';
import 'search_results_screen.dart';
import 'recipe_detail_screen.dart';
import 'saved_favorite_screen.dart';
import 'favorite_store.dart';
import 'notification_store.dart';
import 'notifications_screen.dart';
import '../services/api.dart';

class HomeFeedScreen extends StatefulWidget {
  const HomeFeedScreen({super.key});

  @override
  State<HomeFeedScreen> createState() => _HomeFeedScreenState();
}

class _HomeFeedScreenState extends State<HomeFeedScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  final TextEditingController _searchController = TextEditingController();

  int selectedNavigation = 0;
  final Set<String> savedRecipes = {};

  // สูตรทั้งหมดจาก backend (GET /api/recipes) ใหม่สุดก่อน
  List<Map<String, String>> recipes = [];
  bool _loading = true;
  String? _error;

  List<Map<String, String>> get filteredRecipes {
    return recipes;
  }

  @override
  void initState() {
    super.initState();
    _loadRecipes();
    // โหลดรายการบันทึก + ตัวเลขบนกระดิ่ง (ไม่ต้องรอ)
    FavoriteStore.load().then((_) {
      if (mounted) setState(() {});
    }).catchError((_) {});
    NotificationStore.refreshCount().catchError((_) {});
  }

  Future<void> _loadRecipes() async {
    try {
      final list = await RecipeApi.listAll(sort: 'latest');
      if (!mounted) return;
      setState(() {
        recipes = list;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'โหลดสูตรอาหารไม่สำเร็จ';
        _loading = false;
      });
    }
  }

  Future<void> _toggleSave(Map<String, String> recipe) async {
    final f = FavoriteStore.toggle(recipe);
    setState(() {});
    try {
      await f;
    } catch (e) {
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e is ApiException ? e.message : 'บันทึกไม่สำเร็จ')),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    setState(() {}); // สั่งให้รีเฟรชชื่อใหม่ทุกครั้งที่หน้า Home ถูกแสดงขึ้นมา
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // เปิดหน้ารายละเอียดเมนู
  void _openRecipe(Map<String, String> recipe) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecipeDetailScreen(recipe: recipe),
      ),
    ).then((_) {
      // กลับมาจากหน้ารายละเอียด (อาจลบ/แก้สูตร) ให้โหลดรายการใหม่
      if (mounted) _loadRecipes();
    });
  }

  Widget _buildChip(
    String label,
    String selected,
    Function(String) onSelected,
  ) {
    final isSelected = selected == label;

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        showCheckmark: isSelected,
        checkmarkColor: primary,
        labelStyle: TextStyle(
          fontSize: 15,
          color: isSelected ? primary : secondary,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        selectedColor: const Color(0xFFF9E9DD),
        backgroundColor: Colors.white,
        side: BorderSide(color: isSelected ? primary : border, width: 1.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        onSelected: (_) => onSelected(label),
      ),
    );
  }

  Widget _buildRecipeIllustration({bool large = false, Map? recipe}) {
    if (RecipeContent.hasImage(recipe)) {
      return Container(
        height: large ? 250 : 130,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: beige,
          borderRadius: BorderRadius.circular(20),
        ),
        child: RecipeContent.image(recipe),
      );
    }
    return Container(
      height: large ? 250 : 130,
      width: double.infinity,
      decoration: BoxDecoration(
        color: beige,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Center(
        child: SizedBox(
          width: large ? 240 : 120,
          height: large ? 180 : 95,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: large ? 230 : 120,
                height: large ? 130 : 75,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFDF8),
                  borderRadius: BorderRadius.circular(100),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xFFD9D0C3),
                      offset: Offset(0, 7),
                      blurRadius: 1,
                    ),
                  ],
                ),
              ),
              Container(
                width: large ? 190 : 100,
                height: large ? 100 : 55,
                decoration: BoxDecoration(
                  color: const Color(0xFFF7EBD2),
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              Positioned(
                left: large ? 65 : 33,
                top: large ? 48 : 23,
                child: Container(
                  width: large ? 55 : 28,
                  height: large ? 55 : 28,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEAB447),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Positioned(
                right: large ? 55 : 25,
                top: large ? 55 : 30,
                child: Transform.rotate(
                  angle: 0.25,
                  child: Container(
                    width: large ? 58 : 30,
                    height: large ? 60 : 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD9AD7D),
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: large ? 25 : 12,
                right: large ? 95 : 48,
                child: const Icon(
                  Icons.eco,
                  color: Color(0xFF6E8B5C),
                  size: 25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // การ์ดเมนูขนาดเล็ก พร้อมระบบถูกใจและความคิดเห็น
  Widget _buildSmallRecipeCard(Map<String, String> recipe) {
    // ใช้ FavoriteStore เช็คว่าบันทึกหรือยัง
    final isSaved = FavoriteStore.isSaved(recipe);
    final recipeName = recipe['name']!;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: border, width: 1.3),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          onTap: () => _openRecipe(recipe),
          borderRadius: BorderRadius.circular(25),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 105,
                  height: 105,
                  child: _buildRecipeIllustration(recipe: recipe),
                ),

                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipeName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),

                      const SizedBox(height: 7),

                      Text(
                        '${recipe['time']}  ·  ${recipe['price']}',
                        style: const TextStyle(fontSize: 14, color: secondary),
                      ),

                      const SizedBox(height: 5),

                      // ชื่อผู้สร้างและปุ่มบันทึก
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              recipe['author']!,
                              style: const TextStyle(
                                fontSize: 13,
                                color: secondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            onPressed: () => _toggleSave(recipe),
                            icon: Icon(
                              isSaved ? Icons.bookmark : Icons.bookmark_border,
                              color: isSaved ? primary : secondary,
                              size: 21,
                            ),
                          ),
                        ],
                      ),

                      const Divider(height: 12, color: border),

                      // ปุ่มถูกใจและความคิดเห็น
                      RecipeSocialActions(
                        key: ValueKey('social-${recipe['id']}'),
                        recipeName: recipeName,
                        recipe: recipe,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavigation(BuildContext context, int currentIndex) {
    final List<Map<String, Object>> items = [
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
        border: Border(top: BorderSide(color: Color(0xFFE5DDD3))),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: List.generate(items.length, (index) {
            final isActive = currentIndex == index;
            return Expanded(
              child: InkWell(
                onTap: () {
                  if (currentIndex == index) return;

                  if (index == 0) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const HomeFeedScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 1) {
                    Navigator.pushReplacement(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, a1, a2) =>
                            const FavoritesScreen(),
                        transitionDuration: Duration.zero,
                        reverseTransitionDuration: Duration.zero,
                      ),
                    );
                  } else if (index == 2) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AddRecipeScreen(),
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
                      (isActive
                              ? items[index]['activeIcon']
                              : items[index]['icon'])
                          as IconData?,
                      size: 23,
                      color: isActive
                          ? const Color(0xFFC65A2B)
                          : const Color(0xFF81776D),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      items[index]['label'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        color: isActive
                            ? const Color(0xFFC65A2B)
                            : const Color(0xFF81776D),
                        fontWeight: isActive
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

  @override
  Widget build(BuildContext context) {
    final filtered = filteredRecipes;

    return Scaffold(
      backgroundColor: background,
      bottomNavigationBar: _buildBottomNavigation(context, 0),
      body: SafeArea(
        child: RefreshIndicator(
          color: primary,
          onRefresh: _loadRecipes,
          child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // App name
                  const Text(
                    'ครัวเด็กหอ',
                    style: TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'ครัวเล็ก ๆ ก็อร่อยได้ทุกวัน',
                    style: TextStyle(fontSize: 17, color: secondary),
                  ),

                  const SizedBox(height: 34),

                  // Greeting
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'สวัสดี ${UserProfileStore.name} 👋',
                              style: const TextStyle(
                                fontSize: 17,
                                color: secondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'วันนี้ทำอะไรกินดี?',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 🔔 กระดิ่งแจ้งเตือน (ตัวเลข = ยังไม่อ่าน)
                      ValueListenableBuilder<int>(
                        valueListenable: NotificationStore.unread,
                        builder: (context, count, _) => InkWell(
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const NotificationsScreen(),
                              ),
                            );
                            if (mounted) setState(() {});
                          },
                          borderRadius: BorderRadius.circular(24),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 30,
                                  color: textColor,
                                ),
                                if (count > 0)
                                  Positioned(
                                    top: 6,
                                    right: 6,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                                      decoration: BoxDecoration(
                                        color: primary,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(color: background, width: 1.5),
                                      ),
                                      child: Text(
                                        count > 99 ? '99+' : '$count',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      InkWell(
                        onTap: () {
                          Navigator.pushReplacement(
                            context,
                            PageRouteBuilder(
                              pageBuilder: (context, a1, a2) =>
                                  const UserProfileScreen(),
                              transitionDuration: Duration.zero,
                              reverseTransitionDuration: Duration.zero,
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(29),
                        child: UserAvatar.me(
                          size: 58,
                          fontSize: 22,
                          letter: UserProfileStore.name.isNotEmpty
                              ? UserProfileStore.name[0]
                              : 'พ',
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 34),

                  // Search
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {},
                    onSubmitted: (value) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              SearchResultsScreen(initialQuery: value.trim()),
                        ),
                      );
                    },
                    decoration: InputDecoration(
                      hintText: 'ค้นหาเมนูหรือวัตถุดิบ',
                      hintStyle: const TextStyle(
                        color: secondary,
                        fontSize: 17,
                      ),
                      suffixIcon: IconButton(
                        onPressed: () {
                          // ให้กดไอคอนแล้วพุ่งไปหน้าค้นหาได้ทันที แม้ไม่ได้พิมพ์ข้อความ
                          final query = _searchController.text.trim();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  SearchResultsScreen(initialQuery: query),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.search,
                          color: primary,
                          size: 28,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(color: border, width: 1.4),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: const BorderSide(
                          color: primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Budget banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 24,
                    ),
                    decoration: BoxDecoration(
                      color: beige,
                      borderRadius: BorderRadius.circular(27),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.account_balance_wallet_outlined,
                          color: primary,
                          size: 43,
                        ),
                        SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'อิ่มดี ในงบเด็กหอ',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'เมนูง่าย ๆ เริ่มต้น 25 บาท / จาน',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Recipe heading
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'เมนูง่าย ๆ สำหรับวันนี้',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ),
                      Text(
                        '${filtered.length} สูตร',
                        style: const TextStyle(fontSize: 16, color: secondary),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Recipes
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 45),
                      child: Center(child: CircularProgressIndicator(color: primary)),
                    )
                  else if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 45),
                      child: Column(
                        children: [
                          const Icon(Icons.wifi_off, size: 55, color: secondary),
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 16, color: secondary),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() => _loading = true);
                              _loadRecipes();
                            },
                            child: const Text('ลองใหม่'),
                          ),
                        ],
                      ),
                    )
                  else if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 45),
                      child: Column(
                        children: [
                          Icon(Icons.search_off, size: 55, color: secondary),
                          SizedBox(height: 12),
                          Text(
                            'ไม่พบเมนูที่ค้นหา',
                            style: TextStyle(fontSize: 18, color: secondary),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ...filtered.map((recipe) => _buildSmallRecipeCard(recipe)),
                  ],
                ]),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
