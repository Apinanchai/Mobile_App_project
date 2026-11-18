import 'recipe_content.dart';
import 'user_profile_store.dart';
import 'user_avatar.dart';
import 'edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'add_recipe_screen.dart';
import 'home_feed_screen.dart';
import 'recipe_detail_screen.dart';
import 'published_recipe_store.dart';
import 'saved_favorite_screen.dart';
import 'recipe_social_actions.dart'; 
import 'favorite_store.dart';
import 'report_problem_screen.dart';
import 'notification_store.dart';
import '../services/api.dart';       

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);

  String userName = UserProfileStore.name;
  String userBio = UserProfileStore.bio;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/profile + GET /api/profile/recipes
  Future<void> _load() async {
    try {
      await Future.wait([ProfileApi.get(), PublishedRecipeStore.load()]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is ApiException ? e.message : 'โหลดข้อมูลไม่สำเร็จ')),
        );
      }
    }
    if (mounted) {
      setState(() {
        _loading = false;
        userName = UserProfileStore.name;
        userBio = UserProfileStore.bio;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // สูตรของฉันจาก backend
    final myRecipes = PublishedRecipeStore.recipes;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 20),
                    _buildProfileInfo(),
                    const SizedBox(height: 16),
                    _buildUserBio(),
                    const SizedBox(height: 18),
                    _buildActionButtons(),
                    const SizedBox(height: 10),
                    _buildReportButton(),
                    const SizedBox(height: 20),
                    _buildTabs(),
                    const SizedBox(height: 16),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator(color: primary)),
                      )
                    else
                      _buildRecipeList(myRecipes),
                  ],
                ),
              ),
            ),
            _buildBottomNavigation(context, 3),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Text(
            'ครัวของ ${UserProfileStore.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),
        // ปุ่ม Log out (แทนปุ่ม Setting เดิม)
        TextButton.icon(
          onPressed: _confirmLogout,
          icon: const Icon(Icons.logout, size: 18, color: primary),
          label: const Text(
            'Log out',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
        ),
      ],
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: background,
        title: const Text('ออกจากระบบ'),
        content: const Text('คุณต้องการออกจากระบบใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('ยกเลิก', style: TextStyle(color: secondary)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              // POST /api/auth/logout แล้วล้างข้อมูลของบัญชีนี้ในเครื่อง
              await Session.logout();
              FavoriteStore.clear();
              RecipeSocialStore.instance.clear();
              NotificationStore.clear();
              if (!mounted) return;
              // กลับไปหน้าแรก (Welcome) และล้างหน้าเก่าทั้งหมด
              Navigator.of(context).pushNamedAndRemoveUntil(
                '/',
                (route) => false,
              );
            },
            child: const Text(
              'Log out',
              style: TextStyle(color: primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileInfo() {
    return Row(
      children: [
        UserAvatar.me(
          size: 60,
          fontSize: 24,
          letter: UserProfileStore.name.isNotEmpty
              ? UserProfileStore.name[0]
              : 'W',
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    UserProfileStore.name, // ดึงจาก Store กลาง
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBE9DD),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'USER สมาชิก',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                UserProfileStore.email, // ดึงจาก Store กลาง
                style: TextStyle(fontSize: 12, color: secondary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUserBio() {
    return Text(
      UserProfileStore.bio, // ดึงจาก Store กลาง
      style: const TextStyle(fontSize: 12, color: secondary, height: 1.5),
    );
  }

  Widget _buildActionButtons() {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EditProfileScreen(
                currentName: UserProfileStore.name,
                currentBio: UserProfileStore.bio,
              ),
            ),
          );

          // หน้าแก้ไขส่ง true กลับมาเมื่อบันทึก -> รีเฟรชชื่อ/bio/รูป
          if (result == true) {
            setState(() {
              userName = UserProfileStore.name;
              userBio = UserProfileStore.bio;
            });
          }
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: const Text(
          'แก้ไขโปรไฟล์',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildReportButton() {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ReportProblemScreen()),
        ),
        icon: const Icon(Icons.flag_outlined, size: 16, color: primary),
        label: const Text(
          'แจ้งปัญหาถึง Admin',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          side: const BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Row(
      children: [
        Text(
          'สูตรของฉัน - ${PublishedRecipeStore.recipes.length}',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }

  Widget _buildRecipeList(List<Map<String, String>> recipes) {
    if (recipes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            'ยังไม่มีสูตรอาหารของคุณ\nกดปุ่ม "+ เพิ่มสูตรใหม่" เพื่อสร้างได้เลย!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: secondary, height: 1.5),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: recipes.length,
      itemBuilder: (context, index) {
        final recipe = recipes[index];
        final recipeName = recipe['name'] ?? '';
        final isSaved = FavoriteStore.isSaved(recipe);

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
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => RecipeDetailScreen(recipe: recipe),
                  ),
                ).then((_) {
                  // อาจแก้ไข/ลบสูตร → โหลดใหม่
                  if (mounted) _load();
                });
              },
              borderRadius: BorderRadius.circular(25),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 105,
                      height: 105,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: beige,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: RecipeContent.hasImage(recipe)
                          ? RecipeContent.image(recipe)
                          : const Center(
                              child: Icon(
                                Icons.restaurant,
                                color: primary,
                                size: 40,
                              ),
                            ),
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
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${UserProfileStore.name} · คุณ',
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
                                onPressed: () {
                                  FavoriteStore.toggle(recipe).catchError((_) {
                                    if (mounted) setState(() {});
                                  });
                                  setState(() {});
                                },
                                icon: Icon(
                                  isSaved ? Icons.bookmark : Icons.bookmark_border,
                                  color: isSaved ? primary : secondary,
                                  size: 21,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 12, color: border),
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
      },
    );
  }

  Widget _buildBottomNavigation(BuildContext context, int currentIndex) {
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
      height: 60, // กำหนดความสูงให้ฟิกซ์เท่ากันเป๊ะๆ ทั้งสองหน้า
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE5DDD3))),
      ),
      child: Row(
        children: List.generate(items.length, (index) {
          final isActive = currentIndex == index;
          return Expanded(
            child: InkWell(
              onTap: () {
                if (currentIndex == index)
                  return; // ถ้าอยู่หน้าเดิม ไม่ต้องทำอะไร

                if (index == 0) {
                  Navigator.pushReplacement(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (context, a1, a2) => const HomeFeedScreen(),
                      transitionDuration: Duration.zero,
                      reverseTransitionDuration: Duration.zero,
                    ),
                  );
                } else if (index == 1) {
                  Navigator.pushReplacement(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (context, a1, a2) => const FavoritesScreen(),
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
                    isActive
                        ? items[index]['activeIcon']
                        : items[index]['icon'],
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
    );
  }
}
