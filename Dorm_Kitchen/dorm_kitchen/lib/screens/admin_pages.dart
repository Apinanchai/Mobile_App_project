import 'package:flutter/material.dart';
import 'admin_store.dart';
import 'recipe_content.dart';
import 'user_avatar.dart';
import '../services/api.dart';
import 'admin_dashboard_screen.dart';
import 'admin_reports_screen.dart';
import 'report_store.dart';
import 'recipe_social_actions.dart';

// สี/สไตล์ชุดเดียวกับทั้งแอป
const Color _primary = Color(0xFFC65A2B);
const Color _background = Color(0xFFFAF6F0);
const Color _textColor = Color(0xFF302B27);
const Color _secondary = Color(0xFF81776D);
const Color _border = Color(0xFFE5DDD3);
const Color _beige = Color(0xFFF0EAE1);
const Color _tint = Color(0xFFFBE9DD);

PreferredSizeWidget _appBar(String title) => AppBar(
  backgroundColor: _background,
  title: Text(
    title,
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
  ),
);

Widget _roleBadge(String role) {
  final isAdmin = role == 'ADMIN';
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: isAdmin ? _primary : _tint,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(
      role,
      style: TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.bold,
        color: isAdmin ? Colors.white : _primary,
      ),
    ),
  );
}

/// ยืนยันการลบสูตร — Admin ต้องกรอกเหตุผล (ส่งไปแจ้งเตือนเจ้าของสูตร)
/// คืนค่าเหตุผลที่กรอก หรือ null ถ้ากดยกเลิก
Future<String?> _confirmDelete(BuildContext context, String name) async {
  final reasonController = TextEditingController();
  String? error;
  final reason = await showDialog<String>(
    context: context,
    builder: (d) => StatefulBuilder(
      builder: (d, setDialog) => AlertDialog(
        backgroundColor: _background,
        title: const Text('ลบสูตรอาหาร'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('ต้องการลบ "$name" ออกจากระบบใช่หรือไม่?\nลบแล้วกู้คืนไม่ได้'),
            const SizedBox(height: 14),
            const Text(
              'เหตุผลที่ลบ *',
              style: TextStyle(fontWeight: FontWeight.bold, color: _textColor),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: reasonController,
              maxLines: 3,
              maxLength: 255,
              autofocus: true,
              onChanged: (_) {
                if (error != null) setDialog(() => error = null);
              },
              decoration: InputDecoration(
                hintText: 'เช่น สูตรซ้ำกับที่มีอยู่แล้ว / เนื้อหาไม่เหมาะสม',
                hintStyle: const TextStyle(fontSize: 13, color: _secondary),
                errorText: error,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const Text(
              'เจ้าของสูตรจะได้รับการแจ้งเตือนพร้อมเหตุผลนี้',
              style: TextStyle(fontSize: 11, color: _secondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('ยกเลิก', style: TextStyle(color: _secondary)),
          ),
          TextButton(
            onPressed: () {
              final text = reasonController.text.trim();
              if (text.isEmpty) {
                setDialog(() => error = 'กรุณากรอกเหตุผลที่ลบ');
                return;
              }
              Navigator.pop(d, text);
            },
            child: const Text(
              'ลบสูตร',
              style: TextStyle(color: _primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
  );
  reasonController.dispose();
  return reason;
}

void _snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

// ───────────────────────── หน้า 27 จัดการสูตรอาหาร ─────────────────────────

class AdminManageRecipesScreen extends StatefulWidget {
  const AdminManageRecipesScreen({super.key});

  @override
  State<AdminManageRecipesScreen> createState() =>
      _AdminManageRecipesScreenState();
}

class _AdminManageRecipesScreenState extends State<AdminManageRecipesScreen> {
  String _query = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/admin/recipes
  Future<void> _load() async {
    try {
      await Future.wait([AdminStore.loadRecipes(), AdminStore.loadUsers()]);
      for (final r in AdminStore.allRecipes) {
        RecipeSocialStore.instance.seed(r);
      }
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'โหลดสูตรไม่สำเร็จ';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(Map<String, String> r) async {
    final name = r['name'] ?? '';
    final reason = await _confirmDelete(context, name);
    if (reason == null || !mounted) return;
    try {
      await AdminStore.deleteRecipe(r, reason: reason);
    } catch (e) {
      if (mounted)
        _snack(context, e is ApiException ? e.firstDetail : 'ลบไม่สำเร็จ');
      return;
    }
    if (!mounted) return;
    setState(() {});
    _snack(context, 'ลบสูตร "$name" แล้ว และแจ้งเตือนเจ้าของสูตรแล้ว');
  }

  Future<void> _openDetail(Map<String, String> r) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AdminRecipeReviewScreen(recipe: r)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final all = AdminStore.allRecipes;
    final items = q.isEmpty
        ? all
        : all.where((r) {
            return (r['name'] ?? '').toLowerCase().contains(q) ||
                AdminStore.ownerName(r).toLowerCase().contains(q);
          }).toList();

    Widget _buildBottomNavigation(BuildContext context, int currentIndex) {
      final List<Map<String, dynamic>> items = [
        {
          'icon': Icons.home_outlined,
          'activeIcon': Icons.home,
          'label': 'Home',
        },
        {
          'icon': Icons.menu_book_outlined,
          'activeIcon': Icons.menu_book,
          'label': 'จัดการสูตร',
        },
        {
          'icon': Icons.flag_outlined,
          'activeIcon': Icons.flag,
          'label': 'เรื่องที่แจ้ง',
        },
      ];

      return Container(
        height: 60,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _border)),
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
                          pageBuilder: (_, _, _) =>
                              const AdminDashboardScreen(),
                          transitionDuration: Duration.zero,
                          reverseTransitionDuration: Duration.zero,
                        ),
                      );
                    } else if (index == 1) {
                      Navigator.pushReplacement(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (_, _, _) =>
                              const AdminManageRecipesScreen(),
                          transitionDuration: Duration.zero,
                          reverseTransitionDuration: Duration.zero,
                        ),
                      );
                    } else if (index == 2) {
                      ReportStore.markReportsAsSeen(); // เรียกเมื่อเข้าหน้าเรื่องที่แจ้ง เพื่อให้จุด/ตัวเลขหายไป
                      Navigator.pushReplacement(
                        context,
                        PageRouteBuilder(
                          pageBuilder: (_, _, _) => const AdminReportsScreen(),
                          transitionDuration: Duration.zero,
                          reverseTransitionDuration: Duration.zero,
                        ),
                      );
                    }
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            (isActive
                                    ? items[index]['activeIcon']
                                    : items[index]['icon'])
                                as IconData,
                            size: 23,
                            color: isActive ? _primary : _secondary,
                          ),
                          if (index == 2 && ReportStore.unseenOpenCount > 0)
                            Positioned(
                              right: -4,
                              top: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 0.5,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 15,
                                  minHeight: 15,
                                ),
                                decoration: BoxDecoration(
                                  color: _primary,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  ReportStore.unseenOpenCount > 99
                                      ? '99+'
                                      : '${ReportStore.unseenOpenCount}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[index]['label'] as String,
                        style: TextStyle(
                          fontSize: 10,
                          color: isActive ? _primary : _secondary,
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

    return Scaffold(
      backgroundColor: _background,
      appBar: _appBar('จัดการสูตรอาหาร'),
      bottomNavigationBar: _buildBottomNavigation(context, 1),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ค้นหาชื่อสูตรหรือเจ้าของ',
                hintStyle: const TextStyle(color: _secondary, fontSize: 14),
                prefixIcon: const Icon(Icons.search, color: _secondary),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _primary, width: 1.5),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'ทั้งหมด ${items.length} สูตร',
                style: const TextStyle(fontSize: 12, color: _secondary),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _primary),
                  )
                : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(fontSize: 13, color: _secondary),
                    ),
                  )
                : items.isEmpty
                ? const Center(
                    child: Text(
                      'ไม่พบสูตร',
                      style: TextStyle(fontSize: 13, color: _secondary),
                    ),
                  )
                : AnimatedBuilder(
                    // อัปเดตตัวเลขไลค์/คอมเมนต์เมื่อข้อมูลใน store เปลี่ยน
                    animation: RecipeSocialStore.instance,
                    builder: (context, _) => ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => _row(items[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _row(Map<String, String> r) {
    final recipeName = r['name'] ?? '-';
    final key = '${r['id'] ?? recipeName}';
    final store = RecipeSocialStore.instance;
    final likes = store.likeCount(key);
    final commentsCount = store.commentCount(key);
    final timeText = (r['time'] ?? '').isNotEmpty ? r['time']! : '-';
    final priceText = (r['price'] ?? '').isNotEmpty ? r['price']! : '-';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _border, width: 1.3),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          borderRadius: BorderRadius.circular(25),
          onTap: () => _openDetail(r),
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
                    color: _beige,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: RecipeContent.hasImage(r)
                      ? RecipeContent.image(r)
                      : const Icon(
                          Icons.ramen_dining,
                          size: 40,
                          color: _primary,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              recipeName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: _textColor,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'ลบสูตร',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 34,
                            ),
                            onPressed: () => _delete(r),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: _primary,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$timeText  ·  $priceText',
                        style: const TextStyle(fontSize: 14, color: _secondary),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${AdminStore.ownerName(r)} · ${r['addedDate'] ?? '-'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: _secondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _roleBadge(AdminStore.ownerRole(r)),
                        ],
                      ),
                      const Divider(height: 12, color: _border),
                      RecipeSocialActions( 
                        key: ValueKey('admin-social-${r['id'] ?? recipeName}'),
                        recipeName: recipeName,
                        recipe: r,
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
}

// ───────────────────────── หน้า 28 รายละเอียดสูตร (Admin) ─────────────────────────

class AdminRecipeReviewScreen extends StatefulWidget {
  final Map<String, String> recipe;

  const AdminRecipeReviewScreen({super.key, required this.recipe});

  @override
  State<AdminRecipeReviewScreen> createState() =>
      _AdminRecipeReviewScreenState();
}

class _AdminRecipeReviewScreenState extends State<AdminRecipeReviewScreen> {
  // เริ่มจากข้อมูลในรายการ แล้วโหลดฉบับเต็ม (วัตถุดิบ/ขั้นตอน) จาก GET /api/admin/recipes/:id
  late Map<String, String> recipe = widget.recipe;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = RecipeMapper.idOf(recipe);
    if (id != null) {
      try {
        final full = await AdminApi.recipe(id);
        if (mounted) setState(() => recipe = full);
      } catch (e) {
        if (mounted)
          _snack(context, e is ApiException ? e.message : 'โหลดสูตรไม่สำเร็จ');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete(BuildContext context) async {
    final name = recipe['name'] ?? '';
    final reason = await _confirmDelete(context, name);
    if (reason == null || !context.mounted) return;
    try {
      await AdminStore.deleteRecipe(recipe, reason: reason);
    } catch (e) {
      if (context.mounted)
        _snack(context, e is ApiException ? e.firstDetail : 'ลบไม่สำเร็จ');
      return;
    }
    if (!context.mounted) return;
    Navigator.pop(context);
    _snack(context, 'ลบสูตร "$name" แล้ว และแจ้งเตือนเจ้าของสูตรแล้ว');
  }

  @override
  Widget build(BuildContext context) {
    final ingredients = RecipeContent.ingredients(recipe);
    final steps = RecipeContent.steps(recipe);
    final desc = recipe['description'] ?? '';
    final role = AdminStore.ownerRole(recipe);

    return Scaffold(
      backgroundColor: _background,
      appBar: _appBar('ตรวจสอบสูตร'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_loading) ...[
              const LinearProgressIndicator(color: _primary, minHeight: 2),
              const SizedBox(height: 8),
            ],
            Container(
              height: RecipeContent.hasImage(recipe) ? 220 : 160,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _beige,
                borderRadius: BorderRadius.circular(18),
              ),
              child: RecipeContent.hasImage(recipe)
                  ? RecipeContent.image(recipe)
                  : const Icon(Icons.ramen_dining, size: 64, color: _primary),
            ),
            const SizedBox(height: 16),
            Text(
              recipe['name'] ?? '-',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: _textColor,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: Text(
                    'โดย ${AdminStore.ownerName(recipe)}',
                    style: const TextStyle(fontSize: 13, color: _secondary),
                  ),
                ),
                const SizedBox(width: 6),
                _roleBadge(role),
                const SizedBox(width: 8),
                Text(
                  recipe['addedDate'] ?? '-',
                  style: const TextStyle(fontSize: 12, color: _secondary),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if ((recipe['category'] ?? '').isNotEmpty)
                  _chip(Icons.category_outlined, recipe['category']!),
                if ((recipe['time'] ?? '').isNotEmpty)
                  _chip(Icons.schedule, recipe['time']!),
                if ((recipe['price'] ?? '').isNotEmpty)
                  _chip(Icons.payments_outlined, recipe['price']!),
                if ((recipe['equipment'] ?? '').isNotEmpty)
                  _chip(Icons.kitchen_outlined, recipe['equipment']!),
              ],
            ),
            if (desc.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 13,
                  color: _textColor,
                  height: 1.5,
                ),
              ),
            ],
            if (ingredients.isNotEmpty) ...[
              const SizedBox(height: 20),
              _title('วัตถุดิบ'),
              const SizedBox(height: 8),
              for (final ing in ingredients)
                _card(
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ing['name'] ?? '-',
                          style: const TextStyle(
                            fontSize: 13,
                            color: _textColor,
                          ),
                        ),
                      ),
                      Text(
                        ing['amount'] ?? '',
                        style: const TextStyle(fontSize: 12, color: _secondary),
                      ),
                    ],
                  ),
                ),
            ],
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 20),
              _title('ขั้นตอน'),
              const SizedBox(height: 8),
              for (var i = 0; i < steps.length; i++)
                _card(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: _tint,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((steps[i]['title'] ?? '').isNotEmpty)
                              Text(
                                steps[i]['title']!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: _textColor,
                                ),
                              ),
                            if ((steps[i]['description'] ?? '').isNotEmpty)
                              Text(
                                steps[i]['description']!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _textColor,
                                  height: 1.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (ingredients.isEmpty && steps.isEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'เมนูตัวอย่างของระบบ (ไม่มีวัตถุดิบ/ขั้นตอนบันทึกไว้)',
                style: TextStyle(fontSize: 12, color: _secondary),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: () => _delete(context),
                icon: const Icon(Icons.delete_outline, size: 20),
                label: const Text(
                  'ลบสูตรนี้ (ไม่เหมาะสม)',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(String t) => Text(
    t,
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.bold,
      color: _textColor,
    ),
  );

  Widget _chip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _primary),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 12, color: _textColor)),
      ],
    ),
  );

  Widget _card(Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _border),
    ),
    child: child,
  );
}

// ───────────────────────── หน้า 29 จัดการผู้ใช้และบทบาท ─────────────────────────

class AdminManageUsersScreen extends StatefulWidget {
  const AdminManageUsersScreen({super.key});

  @override
  State<AdminManageUsersScreen> createState() => _AdminManageUsersScreenState();
}

class _AdminManageUsersScreenState extends State<AdminManageUsersScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// GET /api/admin/users
  Future<void> _load() async {
    try {
      await AdminStore.loadUsers();
    } catch (e) {
      if (mounted)
        _snack(context, e is ApiException ? e.message : 'โหลดผู้ใช้ไม่สำเร็จ');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _changeRole(AdminUser u) async {
    final isSelf = u.isCurrentUser;
    if (isSelf) {
      _snack(context, 'ไม่สามารถเปลี่ยนบทบาทของตัวเองได้');
      return;
    }

    final target = u.isAdmin ? 'USER' : 'ADMIN';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: _background,
        title: const Text('เปลี่ยนบทบาท'),
        content: Text(
          'เปลี่ยน ${u.name} จาก ${u.role} เป็น $target ใช่หรือไม่?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('ยกเลิก', style: TextStyle(color: _secondary)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text(
              'ยืนยัน',
              style: TextStyle(color: _primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await AdminStore.changeRole(u, target); // PATCH /api/admin/users/:id/role
    } catch (e) {
      if (mounted)
        _snack(
          context,
          e is ApiException ? e.message : 'เปลี่ยนบทบาทไม่สำเร็จ',
        );
      return;
    }
    if (!mounted) return;
    setState(() {});
    _snack(context, 'เปลี่ยน ${u.name} เป็น $target แล้ว');
  }

  @override
  Widget build(BuildContext context) {
    final users = AdminStore.users;

    return Scaffold(
      backgroundColor: _background,
      appBar: _appBar('จัดการผู้ใช้และบทบาท'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Row(
            children: [
              Expanded(child: _summary('สมาชิก', AdminStore.memberCount)),
              const SizedBox(width: 12),
              Expanded(child: _summary('Admin', AdminStore.adminCount)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'บัญชีทั้งหมด ${users.length} บัญชี · แตะเพื่อเปลี่ยนบทบาท',
            style: const TextStyle(fontSize: 12, color: _secondary),
          ),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: CircularProgressIndicator(color: _primary)),
            ),
          for (final u in users) ...[_userTile(u), const SizedBox(height: 8)],
        ],
      ),
    );
  }

  Widget _summary(String label, int n) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$n',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _textColor,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: _secondary)),
      ],
    ),
  );

  Widget _userTile(AdminUser u) {
    final isSelf = u.isCurrentUser;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _changeRole(u),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              // รูปโปรไฟล์จริงของผู้ใช้ (ถ้ามี) ไม่เช่นนั้นแสดงตัวอักษรแรกของชื่อ
              UserAvatar(
                size: 42,
                letter: u.name.isNotEmpty ? u.name[0] : '?',
                url: u.avatarUrl,
                backgroundColor: _beige,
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
                            u.name + (isSelf ? ' (คุณ)' : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _textColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _roleBadge(u.role),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      u.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: _secondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.swap_horiz, color: _secondary),
            ],
          ),
        ),
      ),
    );
  }
}
