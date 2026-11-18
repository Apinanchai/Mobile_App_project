import 'package:flutter/material.dart';
import 'admin_pages.dart';
import 'admin_reports_screen.dart';
import 'report_store.dart';
import 'admin_store.dart';
import 'recipe_content.dart';
import 'user_profile_store.dart';
import 'user_avatar.dart';
import '../services/api.dart';

/// หน้าแรกของ Admin (หัวหน้า)
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const Color primary = Color(0xFFC65A2B);
  static const Color background = Color(0xFFFAF6F0);
  static const Color textColor = Color(0xFF302B27);
  static const Color secondary = Color(0xFF81776D);
  static const Color border = Color(0xFFE5DDD3);
  static const Color beige = Color(0xFFF0EAE1);
  static const Color tint = Color(0xFFFBE9DD);

  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/admin/overview — จำนวนสูตร/ผู้ใช้/เรื่องที่แจ้ง + สูตรล่าสุด
  Future<void> _load() async {
    try {
      await AdminStore.loadOverview();
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'โหลดข้อมูลไม่สำเร็จ';
    }
    if (mounted) setState(() => _loading = false);
  }

  // เปิดหน้าปลายทาง แล้วรีเฟรชตัวเลขเมื่อกลับมา (เผื่อมีการลบสูตร/เปลี่ยนบทบาท)
  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page))
        .then((_) {
      if (mounted) _load();
    });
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
              await Session.logout(); // POST /api/auth/logout
              if (!mounted) return;
              Navigator.of(context)
                  .pushNamedAndRemoveUntil('/', (route) => false);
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

  @override
  Widget build(BuildContext context) {
    final latest = AdminStore.latestRecipes;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              _buildPermissionBox(),
              const SizedBox(height: 16),
              _buildStats(),
              const SizedBox(height: 24),
              _sectionTitle('สูตรล่าสุดในระบบ'),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator(color: primary)),
                )
              else if (_error != null)
                Text(_error!, style: const TextStyle(fontSize: 13, color: secondary))
              else
                _buildLatestRecipes(latest),
              const SizedBox(height: 24),
              _sectionTitle('ฟังก์ชัน Admin'),
              const SizedBox(height: 10),
              _buildActionCard(
                icon: Icons.menu_book_outlined,
                title: 'จัดการสูตรอาหาร',
                subtitle: 'ตรวจสอบและลบสูตรที่ไม่เหมาะสม',
                onTap: () => _open(const AdminManageRecipesScreen()), // หน้า 27
              ),
              const SizedBox(height: 10),
              _buildActionCard(
                icon: Icons.group_outlined,
                title: 'จัดการผู้ใช้และบทบาท',
                subtitle:
                    'สมาชิก ${AdminStore.memberCount} · Admin ${AdminStore.adminCount}',
                onTap: () => _open(const AdminManageUsersScreen()), // หน้า 29
              ),
              const SizedBox(height: 10),
              _buildActionCard(
                icon: Icons.flag_outlined,
                title: 'เรื่องที่ผู้ใช้แจ้ง',
                subtitle: ReportStore.openCount > 0
                    ? 'รอดำเนินการ ${ReportStore.openCount} เรื่อง · ทั้งหมด ${ReportStore.totalCount}'
                    : 'ไม่มีเรื่องค้าง · ทั้งหมด ${ReportStore.totalCount}',
                badge: ReportStore.openCount,
                onTap: () => _open(const AdminReportsScreen()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final name = UserProfileStore.name;
    return Row(
      children: [
        UserAvatar.me(
          size: 52,
          fontSize: 22,
          letter: name.isNotEmpty ? name[0] : 'A',
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      'สวัสดี, $name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'ADMIN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                UserProfileStore.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: secondary),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _confirmLogout,
          tooltip: 'Log out',
          icon: const Icon(Icons.logout, size: 22, color: primary),
        ),
      ],
    );
  }

  Widget _buildPermissionBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: primary.withValues(alpha: 0.35)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, size: 20, color: primary),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'ตรวจสอบสูตรของทุกคน ลบสูตรที่ไม่เหมาะสม จัดการบทบาทผู้ใช้ และรับเรื่องที่ผู้ใช้แจ้งปัญหาได้',
              style: TextStyle(fontSize: 13, color: textColor, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStats() {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            Icons.restaurant_menu,
            '${AdminStore.recipeCount}',
            'สูตรทั้งหมด',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _statCard(
            Icons.people_alt_outlined,
            '${AdminStore.userCount}',
            'บัญชีผู้ใช้',
          ),
        ),
      ],
    );
  }

  Widget _statCard(IconData icon, String value, String label) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: primary),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: secondary)),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: textColor,
      ),
    );
  }

  Widget _buildLatestRecipes(List<Map<String, String>> items) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: const Text(
          'ยังไม่มีสูตรในระบบ',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: secondary),
        ),
      );
    }

    return Column(
      children: [
        for (final r in items) ...[
          _recipeTile(r),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _recipeTile(Map<String, String> r) {
    final role = AdminStore.ownerRole(r);
    final isAdmin = role == 'ADMIN';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(AdminRecipeReviewScreen(recipe: r)), // หน้า 28
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: beige,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: RecipeContent.hasImage(r)
                    ? RecipeContent.image(r)
                    : const Icon(Icons.ramen_dining, color: primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r['name'] ?? '-',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            AdminStore.ownerName(r),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: secondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: isAdmin ? primary : tint,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            role,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: isAdmin ? Colors.white : primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                r['addedDate'] ?? '-',
                style: const TextStyle(fontSize: 11, color: secondary),
              ),
              const Icon(Icons.chevron_right, size: 20, color: secondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    int badge = 0,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(fontSize: 12, color: secondary),
                    ),
                  ],
                ),
              ),
              if (badge > 0) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              const Icon(Icons.chevron_right, color: secondary),
            ],
          ),
        ),
      ),
    );
  }
}
